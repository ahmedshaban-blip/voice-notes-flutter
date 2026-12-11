package com.ahmedshaban.voicenotesflutter

import android.content.Context
import android.content.Intent
import android.media.AudioFormat
import android.media.AudioManager
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.system.Os
import android.system.OsConstants
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.util.Locale
import java.util.concurrent.Executors
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Turns a saved recording into words by handing the audio to Android's own
 * speech recogniser as a stream.
 *
 * The clip is decoded to PCM in the app's cache, resampled to 16 kHz mono 16-bit
 * with a band-limited filter when the decoder produced anything else, and then
 * written into a pipe one 100 ms slice per 100 ms. The read end of that pipe is
 * passed in `RecognizerIntent.EXTRA_AUDIO_SOURCE` (Android 13 and newer) with
 * the rate, channel count and encoding it holds. The pacing matters: handed a
 * whole file, the recogniser reads seconds of audio in a fraction of a second,
 * hears a scrap of speech and returns nothing. Fed at the speed of the
 * recording, it hears the clip the way it would hear a microphone, while the
 * microphone itself is never opened, so headphones, Bluetooth, silent mode and
 * a noisy room make no difference and nothing is played out loud.
 *
 * This build is instrumented: every failure carries the decoded PCM size, the
 * decoder's real output format, the values declared to the recogniser, the
 * language it was given, the recogniser's error name and code, how long the
 * session lasted, and whether a microphone was in use while it ran. The same
 * facts go to logcat under [TAG].
 */
class AudioFileTranscriber(private val context: Context) : MethodChannel.MethodCallHandler {

    private val mainHandler = Handler(Looper.getMainLooper())
    private val decoder = Executors.newSingleThreadExecutor()

    private var channel: MethodChannel? = null

    /** The call waiting for an answer. Null means nothing is running. */
    private var pending: MethodChannel.Result? = null

    /** Which run owns [pending]; a late callback from an ended run is ignored. */
    private var run = 0

    private var recognizer: SpeechRecognizer? = null
    private var audioSource: ParcelFileDescriptor? = null
    private var pcmFile: File? = null
    private var pcmWriter: ParcelFileDescriptor? = null
    private var feeder: Thread? = null
    private var fedBytes = 0L
    private var fedMs = 0L
    private var timeout: Runnable? = null
    private var flush: Runnable? = null
    private var micProbe: Runnable? = null

    /** Facts about the run in progress: the decoded size, when it started, and
     *  whether anything held the microphone while the recogniser was open. */
    private var pcmBytes = 0L
    private var startedAt = 0L
    private var micSample = "not sampled"

    /** The decoder's real output format, written to the file unchanged. */
    private var audioRate = 16000
    private var audioChannels = 1
    private var audioEncoding = AudioFormat.ENCODING_PCM_16BIT

    /** The language handed to the recogniser; null means it was never set. */
    private var audioLocale: String? = null

    /** What the recogniser is handed: 16 kHz mono 16-bit, resampled if needed. */
    private var outRate = 16000
    private var outChannels = 1
    private var outEncoding = AudioFormat.ENCODING_PCM_16BIT
    private var resampled = false
    private var resampler: SincResampler? = null

    /** What the recogniser reported, with the time each callback arrived. */
    private val timeline = StringBuilder()

    fun register(messenger: BinaryMessenger) {
        val created = MethodChannel(messenger, CHANNEL)
        channel = created
        created.setMethodCallHandler(this)
    }

    /** Ends whatever is running. Called when the activity goes away. */
    fun dispose() {
        channel?.setMethodCallHandler(null)
        channel = null
        pending = null
        endSession()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(availability())
            "transcribe" -> transcribe(call, result)
            else -> result.notImplemented()
        }
    }

    // ------------------------------------------------------------- answering

    /**
     * Whether this phone can read a recording at all: the file-as-audio-source
     * extra needs Android 13, and a speech service has to be installed.
     */
    private fun availability(): Map<String, Any?> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            return mapOf<String, Any?>("available" to false, "reason" to "androidVersion")
        }
        val installed = try {
            SpeechRecognizer.isRecognitionAvailable(context)
        } catch (error: Exception) {
            false
        }
        return if (installed) {
            mapOf<String, Any?>("available" to true, "reason" to null)
        } else {
            mapOf<String, Any?>("available" to false, "reason" to "noRecognizer")
        }
    }

    private fun transcribe(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path")
        val localeId = call.argument<String>("localeId")

        if (path.isNullOrBlank()) {
            result.success(failed("missing", "The recording has no file to read"))
            return
        }
        val support = availability()
        if (support["available"] != true) {
            val reason = support["reason"] as? String ?: "unavailable"
            result.success(failed(reason, unsupportedMessage(reason)))
            return
        }
        if (pending != null) {
            result.success(failed("busy", "Another recording is still being transcribed"))
            return
        }
        val source = File(path)
        if (!source.exists()) {
            result.success(failed("missing", "The audio file is missing from this phone"))
            return
        }
        if (source.length() == 0L) {
            result.success(failed("missing", "The audio file is empty"))
            return
        }

        val mine = ++run
        pending = result
        pcmBytes = 0L
        micSample = "not sampled"
        timeline.setLength(0)
        Log.i(
            TAG,
            "transcribe start: file=${source.name} size=${source.length()} bytes " +
                "sdk=${Build.VERSION.SDK_INT} onDeviceAvailable=${onDeviceAvailable()} " +
                "locale=$localeId",
        )
        decoder.execute {
            val pcm = try {
                decodeToPcm(source)
            } catch (error: Exception) {
                val reason = error.message ?: error.javaClass.simpleName
                mainHandler.post {
                    if (mine == run && pending != null) {
                        Log.w(TAG, "decode failed: $reason")
                        finish(
                            mine,
                            failed(
                                "decode",
                                "The phone could not read this recording: $reason " +
                                    "(decoded PCM: $pcmBytes bytes)",
                            ),
                        )
                    }
                }
                return@execute
            }
            mainHandler.post {
                if (mine != run || pending == null) {
                    pcm.delete()
                    return@post
                }
                if (pcm.length() == 0L) {
                    Log.w(TAG, "decoded PCM is empty")
                    pcm.delete()
                    finish(
                        mine,
                        failed(
                            "empty",
                            "The decoded audio is empty: 0 bytes of PCM, so there was " +
                                "nothing for the recogniser to read",
                        ),
                    )
                    return@post
                }
                startRecognition(mine, pcm, localeId)
            }
        }
    }

    private fun finish(mine: Int, payload: Map<String, Any?>) {
        if (mine != run) return
        val result = pending ?: return
        pending = null
        endSession()
        result.success(payload)
    }

    private fun endSession() {
        run++
        timeout?.let { mainHandler.removeCallbacks(it) }
        timeout = null
        flush?.let { mainHandler.removeCallbacks(it) }
        flush = null
        micProbe?.let { mainHandler.removeCallbacks(it) }
        micProbe = null
        val recogniser = recognizer
        recognizer = null
        if (recogniser != null) {
            try {
                recogniser.cancel()
            } catch (_: Exception) {
            }
            try {
                recogniser.destroy()
            } catch (_: Exception) {
            }
        }
        // The caller owns the descriptor, so it is closed here, after the
        // recogniser has let go of it.
        try {
            audioSource?.close()
        } catch (_: Exception) {
        }
        audioSource = null
        // The feeder writes into the pipe. Closing the read end above makes its
        // next write fail, so it closes its own end and stops by itself.
        feeder?.interrupt()
        feeder = null
        pcmWriter = null
        pcmFile?.delete()
        pcmFile = null
        resampler = null
    }

    // ------------------------------------------------------------- recognise

    private fun startRecognition(mine: Int, pcm: File, localeId: String?) {
        pcmBytes = pcm.length()
        startedAt = SystemClock.elapsedRealtime()

        // The recogniser reads this descriptor at its own pace, so it is a pipe
        // and not the file itself: the audio is written into it one 100 ms slice
        // per 100 ms, so the session lasts about as long as the clip. Handed the
        // whole file at once, the recogniser swallowed 6 s of audio in half a
        // second, heard a scrap of speech and returned nothing.
        val pipe = try {
            ParcelFileDescriptor.createPipe()
        } catch (error: Exception) {
            pcm.delete()
            finish(mine, failed("decode", "The phone could not open the converted audio"))
            return
        }
        pcmFile = pcm
        val descriptor = pipe[0]
        audioSource = descriptor
        pcmWriter = pipe[1]

        // Say what the recogniser was handed. A pipe reports no size and cannot
        // be seeked, which is expected here; the numbers that matter are the
        // bytes and the rate.
        val statSize = try {
            descriptor.statSize
        } catch (error: Exception) {
            -1L
        }
        val position = try {
            Os.lseek(descriptor.fileDescriptor, 0L, OsConstants.SEEK_CUR)
        } catch (error: Exception) {
            -1L
        }
        Log.i(
            TAG,
            "pcm pipe=${pcm.name} bytes=${pcm.length()} statSize=$statSize " +
                "position=$position descriptorOpen=${descriptor.fileDescriptor.valid()} " +
                "seconds=${seconds(pcm.length())}",
        )

        val created = try {
            SpeechRecognizer.createSpeechRecognizer(context)
        } catch (error: Exception) {
            finish(mine, failed("unavailable", "The phone refused to start its speech recogniser"))
            return
        }
        recognizer = created
        created.setRecognitionListener(listener(mine))

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        intent.putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        intent.putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
        // The file replaces the microphone: the recogniser reads these samples
        // instead of opening the mic, and never asks for the speaker.
        intent.putExtra(EXTRA_AUDIO_SOURCE, descriptor)
        intent.putExtra(EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, outChannels)
        intent.putExtra(EXTRA_AUDIO_SOURCE_ENCODING, outEncoding)
        intent.putExtra(EXTRA_AUDIO_SOURCE_SAMPLING_RATE, outRate)
        // The recogniser has to be told which language to listen for. Left out,
        // it falls back to the phone's default, and Arabic audio then comes back
        // as a scrap of speech followed by no words.
        val language = if (localeId.isNullOrBlank()) {
            Locale.getDefault().toLanguageTag()
        } else {
            localeId
        }
        audioLocale = language
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
        Log.i(
            TAG,
            "audio source: rate=$outRate channels=$outChannels encoding=$outEncoding " +
                "language=$language",
        )

        try {
            created.startListening(intent)
        } catch (error: Exception) {
            try {
                pcmWriter?.close()
            } catch (_: Exception) {
            }
            pcmWriter = null
            finish(mine, failed("other", "The phone could not start reading the recording"))
            return
        }

        // Sample who holds a microphone shortly after the session opens. The
        // recogniser must not be one of them; if it is, it ignored the file and
        // opened the mic instead.
        val probe = Runnable {
            if (mine != run) return@Runnable
            micSample = microphonesInUse()
            Log.i(TAG, "mic at 500 ms: $micSample")
        }
        micProbe = probe
        mainHandler.postDelayed(probe, 500)

        // Now feed the pipe in real time. One thread, 100 ms slices, sleeping
        // the remainder of each slice so the audio arrives at the rate it was
        // recorded at.
        fedBytes = 0L
        fedMs = 0L
        val thread = Thread { feedPcm(pcm, pipe[1]) }
        thread.isDaemon = true
        feeder = thread
        thread.start()

        val frameBytes = (bytesPerSample(outEncoding) * outChannels).coerceAtLeast(1)
        val lengthMs = if (outRate > 0) {
            pcm.length() * 1000L / (frameBytes.toLong() * outRate.toLong())
        } else {
            0L
        }
        // A safety net only: if the recogniser waits for a pause in speech that
        // never comes, ask it to finish once the whole file has been read.
        val ask = Runnable {
            if (mine != run) return@Runnable
            try {
                created.stopListening()
            } catch (_: Exception) {
            }
        }
        flush = ask
        mainHandler.postDelayed(ask, lengthMs + 2500)

        val guard = Runnable {
            if (mine != run) return@Runnable
            val elapsed = SystemClock.elapsedRealtime() - startedAt
            val facts = facts(elapsed, "no callback at all")
            Log.w(TAG, "watchdog $facts")
            finish(mine, failed("timeout", "The recogniser did not answer in time [$facts]"))
        }
        timeout = guard
        mainHandler.postDelayed(guard, lengthMs + 20000)
    }

    private fun listener(mine: Int): RecognitionListener = object : RecognitionListener {
        override fun onReadyForSpeech(params: Bundle?) {
            note("ready")
            Log.i(TAG, "onReadyForSpeech after ${SystemClock.elapsedRealtime() - startedAt} ms")
        }

        override fun onBeginningOfSpeech() {
            note("speech")
            Log.i(TAG, "onBeginningOfSpeech after ${SystemClock.elapsedRealtime() - startedAt} ms")
        }

        override fun onRmsChanged(rmsdB: Float) {}

        override fun onBufferReceived(buffer: ByteArray?) {}

        override fun onEndOfSpeech() {
            note("endspeech")
            Log.i(TAG, "onEndOfSpeech after ${SystemClock.elapsedRealtime() - startedAt} ms")
        }

        override fun onEvent(eventType: Int, params: Bundle?) {}

        override fun onPartialResults(partialResults: Bundle?) {
            // The file is read in one go: the final result carries the words.
        }

        override fun onResults(results: Bundle?) {
            val elapsed = SystemClock.elapsedRealtime() - startedAt
            val words = results
                ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                ?.firstOrNull()
                ?.trim()
                .orEmpty()
            val facts = facts(elapsed, "results")
            Log.i(TAG, "onResults $facts words=${words.length}")
            if (words.isEmpty()) {
                finish(
                    mine,
                    failed(
                        "silence",
                        "The recogniser heard no words in the recording [$facts]",
                    ),
                )
            } else {
                finish(mine, mapOf<String, Any?>("ok" to true, "text" to words, "code" to null, "message" to ""))
            }
        }

        override fun onError(error: Int) {
            val elapsed = SystemClock.elapsedRealtime() - startedAt
            val facts = facts(elapsed, "${errorName(error)} $error")
            Log.w(TAG, "onError $facts")
            finish(mine, failed(codeFor(error), "${headFor(error)} [$facts]"))
        }
    }

    /** What the row says when the recogniser gives up, before the facts. */
    private fun headFor(error: Int): String = when (error) {
        SpeechRecognizer.ERROR_NO_MATCH,
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT ->
            "The recogniser heard no words in the recording"

        SpeechRecognizer.ERROR_NETWORK,
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT ->
            "The speech service needs a connection right now"

        SpeechRecognizer.ERROR_AUDIO ->
            "The recogniser could not read the audio in this recording"

        SpeechRecognizer.ERROR_CLIENT ->
            "The recogniser dropped the session before it started"

        SpeechRecognizer.ERROR_RECOGNIZER_BUSY ->
            "The recogniser is busy"

        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS ->
            "Android refused the request"

        SpeechRecognizer.ERROR_SERVER,
        SpeechRecognizer.ERROR_SERVER_DISCONNECTED,
        SpeechRecognizer.ERROR_TOO_MANY_REQUESTS ->
            "The speech service refused the request"

        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
        SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE ->
            "This phone has no speech support for that language"

        else -> "Speech recognition failed"
    }

    private fun codeFor(error: Int): String = when (error) {
        SpeechRecognizer.ERROR_NO_MATCH,
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "silence"

        SpeechRecognizer.ERROR_NETWORK,
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "network"

        SpeechRecognizer.ERROR_AUDIO -> "audio"
        SpeechRecognizer.ERROR_CLIENT -> "session"
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "busy"
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "permission"

        SpeechRecognizer.ERROR_SERVER,
        SpeechRecognizer.ERROR_SERVER_DISCONNECTED,
        SpeechRecognizer.ERROR_TOO_MANY_REQUESTS -> "server"

        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
        SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "language"

        else -> "other"
    }

    /** The Android error constant, spelled the way the documentation names it. */
    private fun errorName(error: Int): String = when (error) {
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "ERROR_NETWORK_TIMEOUT"
        SpeechRecognizer.ERROR_NETWORK -> "ERROR_NETWORK"
        SpeechRecognizer.ERROR_AUDIO -> "ERROR_AUDIO"
        SpeechRecognizer.ERROR_SERVER -> "ERROR_SERVER"
        SpeechRecognizer.ERROR_CLIENT -> "ERROR_CLIENT"
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "ERROR_SPEECH_TIMEOUT"
        SpeechRecognizer.ERROR_NO_MATCH -> "ERROR_NO_MATCH"
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "ERROR_RECOGNIZER_BUSY"
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "ERROR_INSUFFICIENT_PERMISSIONS"
        SpeechRecognizer.ERROR_TOO_MANY_REQUESTS -> "ERROR_TOO_MANY_REQUESTS"
        SpeechRecognizer.ERROR_SERVER_DISCONNECTED -> "ERROR_SERVER_DISCONNECTED"
        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED -> "ERROR_LANGUAGE_NOT_SUPPORTED"
        SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "ERROR_LANGUAGE_UNAVAILABLE"
        SpeechRecognizer.ERROR_CANNOT_CHECK_SUPPORT -> "ERROR_CANNOT_CHECK_SUPPORT"
        else -> "ERROR_UNKNOWN"
    }

    /**
     * Everything worth knowing about a session that just ended: what the
     * recogniser said, how long it took, how much audio it was handed, the
     * callbacks it reported, and whether a microphone was in use while it ran.
     */
    private fun facts(elapsedMs: Long, detail: String): String =
        "$detail after $elapsedMs ms; " +
            "PCM $pcmBytes bytes = ${seconds(pcmBytes)} s; " +
            "format decoder $audioRate Hz $audioChannels ch ${encodingName(audioEncoding)}; " +
            "out $outRate Hz $outChannels ch ${encodingName(outEncoding)}, " +
            "$pcmBytes bytes = ${seconds(pcmBytes)} s " +
            "${if (resampled) "(resampled)" else "(no resampling needed)"}; " +
            "locale ${audioLocale ?: "unset"}; " +
            "fed $fedBytes bytes over $fedMs ms; " +
            "events=[${if (timeline.isEmpty()) "none" else timeline.toString()}]; " +
            "mic at 500 ms: $micSample; mic now: ${microphonesInUse()}"

    /** Adds one recogniser callback and the moment it arrived. */
    private fun note(event: String) {
        if (timeline.isNotEmpty()) timeline.append(',')
        timeline.append(event).append('@').append(SystemClock.elapsedRealtime() - startedAt)
    }

    /** How many seconds of audio [bytes] of the delivered format works out to. */
    private fun seconds(bytes: Long): String {
        val perSecond = bytesPerSample(outEncoding) * outChannels * outRate
        if (perSecond <= 0) return "?"
        return String.format(Locale.US, "%.2f", bytes.toDouble() / perSecond.toDouble())
    }

    /** Bytes per sample in the given encoding. */
    private fun bytesPerSample(encoding: Int): Int = when (encoding) {
        AudioFormat.ENCODING_PCM_8BIT -> 1
        AudioFormat.ENCODING_PCM_FLOAT -> 4
        else -> 2
    }

    /** The decoder's sample encoding in words, for the failure line. */
    private fun encodingName(encoding: Int): String = when (encoding) {
        AudioFormat.ENCODING_PCM_8BIT -> "8-bit"
        AudioFormat.ENCODING_PCM_16BIT -> "16-bit"
        AudioFormat.ENCODING_PCM_FLOAT -> "float"
        else -> "encoding=$encoding"
    }

    /**
     * Which clients hold a microphone right now. A transcribe opens none of its
     * own, so any client here means the recogniser opened the mic instead of
     * reading the file it was given. Android does not name the app behind a
     * recording client, so the audio source identifies it: a speech recogniser
     * records from VOICE_RECOGNITION (6), the microphone itself is 1.
     */
    private fun microphonesInUse(): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return "not reportable"
        return try {
            val manager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val clients = manager.activeRecordingConfigurations
            if (clients.isNullOrEmpty()) {
                "none"
            } else {
                "active=${clients.size} " + clients.joinToString(separator = ",") { config ->
                    val source = try {
                        config.clientAudioSource
                    } catch (error: Exception) {
                        -1
                    }
                    val session = try {
                        config.clientAudioSessionId
                    } catch (error: Exception) {
                        -1
                    }
                    val current = try {
                        config.audioSource
                    } catch (error: Exception) {
                        -1
                    }
                    val silenced = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                        config.isClientSilenced
                    ) {
                        "/silenced"
                    } else {
                        ""
                    }
                    "src=$source/now=$current/session=$session$silenced"
                }
            }
        } catch (error: Exception) {
            "unknown (${error.javaClass.simpleName})"
        }
    }

    private fun onDeviceAvailable(): Boolean = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            SpeechRecognizer.isOnDeviceRecognitionAvailable(context)
        } else {
            false
        }
    } catch (error: Exception) {
        false
    }

    // ---------------------------------------------------------------- decode

    /**
     * Decodes the clip to raw PCM in a cache file and returns it. The decoder's
     * own rate, channel count and sample encoding are kept in [audioRate],
     * [audioChannels] and [audioEncoding]; when they are not already 16 kHz mono
     * the samples pass through [SincResampler] on their way to the file, so what
     * the recogniser is handed is always 16 kHz mono 16-bit. AAC in an m4a
     * container is what the recorder writes; anything else Android can decode
     * works the same way.
     */
    private fun decodeToPcm(source: File): File {
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        var sink: FileOutputStream? = null
        var target: File? = null
        try {
            extractor.setDataSource(source.absolutePath)

            var track = -1
            var format: MediaFormat? = null
            var index = 0
            while (index < extractor.trackCount) {
                val candidate = extractor.getTrackFormat(index)
                val mime = candidate.getString(MediaFormat.KEY_MIME)
                if (mime != null && mime.startsWith("audio/")) {
                    track = index
                    format = candidate
                    break
                }
                index++
            }
            val trackFormat = format
            if (track < 0 || trackFormat == null) {
                throw IOException("this file has no audio track")
            }
            extractor.selectTrack(track)

            val mime = trackFormat.getString(MediaFormat.KEY_MIME)
                ?: throw IOException("this file has no audio format")

            var inputRate = if (trackFormat.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                trackFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            } else {
                DEFAULT_RATE
            }
            var inputChannels = if (trackFormat.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                trackFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            } else {
                1
            }
            Log.i(TAG, "decode: mime=$mime inputRate=$inputRate inputChannels=$inputChannels")

            val created = MediaCodec.createDecoderByType(mime)
            codec = created
            created.configure(trackFormat, null, null, 0)
            created.start()

            val pcm = File.createTempFile("voice-notes-transcribe-", ".pcm", context.cacheDir)
            target = pcm
            val output = FileOutputStream(pcm)
            sink = output
            audioRate = inputRate
            audioChannels = inputChannels
            openResampler(output)

            val info = MediaCodec.BufferInfo()
            var inputDone = false
            var outputDone = false
            var decoded = 0L
            val deadline = System.currentTimeMillis() + DECODE_TIMEOUT_MS

            while (!outputDone) {
                if (System.currentTimeMillis() > deadline) {
                    throw IOException("reading the audio took too long")
                }
                if (!inputDone) {
                    val inIndex = created.dequeueInputBuffer(10_000)
                    if (inIndex >= 0) {
                        val buffer = created.getInputBuffer(inIndex)
                        if (buffer == null) {
                            inputDone = true
                        } else {
                            val size = extractor.readSampleData(buffer, 0)
                            if (size < 0) {
                                created.queueInputBuffer(
                                    inIndex,
                                    0,
                                    0,
                                    0L,
                                    MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                                )
                                inputDone = true
                            } else {
                                created.queueInputBuffer(inIndex, 0, size, extractor.sampleTime, 0)
                                extractor.advance()
                            }
                        }
                    }
                }

                val outIndex = created.dequeueOutputBuffer(info, 10_000)
                if (outIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    val outFormat = created.outputFormat
                    val rate = if (outFormat.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                        outFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    } else {
                        inputRate
                    }
                    val channels = if (outFormat.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                        outFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                    } else {
                        inputChannels
                    }
                    val encoding = if (outFormat.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                        outFormat.getInteger(MediaFormat.KEY_PCM_ENCODING)
                    } else {
                        AudioFormat.ENCODING_PCM_16BIT
                    }
                    Log.i(
                        TAG,
                        "decode format changed: rate=$rate channels=$channels encoding=$encoding",
                    )
                    inputRate = rate
                    inputChannels = channels
                    audioRate = rate
                    audioChannels = channels
                    audioEncoding = encoding
                    openResampler(output)
                } else if (outIndex >= 0) {
                    val buffer = created.getOutputBuffer(outIndex)
                    if (buffer != null && info.size > 0) {
                        buffer.position(info.offset)
                        buffer.limit(info.offset + info.size)
                        val chunk = ByteArray(info.size)
                        buffer.get(chunk)
                        val resampling = resampler
                        if (resampling != null) {
                            resampling.feed(chunk)
                        } else {
                            output.write(chunk, 0, chunk.size)
                        }
                        decoded += info.size.toLong()
                    }
                    created.releaseOutputBuffer(outIndex, false)
                    if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        outputDone = true
                    }
                }
            }

            resampler?.finish()
            resampler = null
            output.flush()
            output.close()
            sink = null
            pcmBytes = pcm.length()
            Log.i(
                TAG,
                "decode done: source=${source.length()} bytes decoded=$decoded pcm=${pcm.length()} " +
                    "rate=$audioRate channels=$audioChannels encoding=$audioEncoding " +
                    "seconds=${seconds(pcm.length())}",
            )
            if (pcm.length() == 0L) {
                throw IOException("the recording had no sound in it")
            }
            return pcm
        } catch (error: Exception) {
            target?.delete()
            throw error
        } finally {
            try {
                sink?.close()
            } catch (_: Exception) {
            }
            if (codec != null) {
                try {
                    codec.stop()
                } catch (_: Exception) {
                }
                try {
                    codec.release()
                } catch (_: Exception) {
                }
            }
            extractor.release()
        }
    }

    /**
     * Writes the PCM file into the pipe the recogniser is reading, one 100 ms
     * slice per 100 ms, so the session runs at the speed of the recording. Ends
     * by closing the write end, which is the end of the stream for the
     * recogniser.
     */
    private fun feedPcm(file: File, pipe: ParcelFileDescriptor) {
        val sliceMs = 100
        val frameBytes = (bytesPerSample(outEncoding) * outChannels).coerceAtLeast(1)
        val sliceBytes = (outRate.toLong() * frameBytes * sliceMs / 1000L).toInt().coerceAtLeast(2)
        val source = try {
            FileInputStream(file)
        } catch (error: Exception) {
            Log.w(TAG, "feed: cannot open ${file.name}: ${error.javaClass.simpleName}")
            return
        }
        val sink = ParcelFileDescriptor.AutoCloseOutputStream(pipe)
        val buffer = ByteArray(sliceBytes)
        val began = SystemClock.elapsedRealtime()
        var slices = 0L
        try {
            while (true) {
                val read = source.read(buffer)
                if (read <= 0) break
                sink.write(buffer, 0, read)
                fedBytes += read.toLong()
                slices++
                val due = began + slices * sliceMs
                val now = SystemClock.elapsedRealtime()
                if (due > now) {
                    try {
                        Thread.sleep(due - now)
                    } catch (_: InterruptedException) {
                        break
                    }
                }
                fedMs = SystemClock.elapsedRealtime() - began
            }
        } catch (error: Exception) {
            Log.w(TAG, "feed stopped: ${error.javaClass.simpleName} ${error.message}")
        } finally {
            try {
                source.close()
            } catch (_: Exception) {
            }
            try {
                sink.close()
            } catch (_: Exception) {
            }
            fedMs = SystemClock.elapsedRealtime() - began
            Log.i(TAG, "fed $fedBytes bytes in $fedMs ms")
        }
    }

    /**
     * Opens the resampler for the format the decoder just reported, or clears it
     * when the decoder already produced 16 kHz mono. Whatever the decoder
     * produced, the recogniser is handed 16 kHz mono 16-bit PCM.
     */
    private fun openResampler(sink: FileOutputStream) {
        val existing = resampler
        if (existing != null) {
            try {
                existing.finish()
            } catch (_: IOException) {
            }
            resampler = null
        }
        val needed = audioRate != TARGET_RATE || audioChannels != 1
        resampled = needed
        if (needed) {
            resampler = SincResampler(audioRate, audioChannels, TARGET_RATE, sink)
            outRate = TARGET_RATE
            outChannels = 1
            outEncoding = AudioFormat.ENCODING_PCM_16BIT
        } else {
            outRate = audioRate
            outChannels = audioChannels
            outEncoding = audioEncoding
        }
        Log.i(
            TAG,
            "resample: decoder=$audioRate/$audioChannels needed=$needed " +
                "out=$outRate/$outChannels encoding=$outEncoding",
        )
    }

    /**
     * Band-limited resampler: windowed-sinc interpolation with a Blackman window
     * and the cutoff at 0.45 of the lower rate (7.2 kHz for 44.1 kHz to 16 kHz),
     * so nothing above the output Nyquist folds back into the speech band.
     * Channels are averaged to one before filtering. The kernel is tabulated at
     * [STEPS] positions per input sample and read at the fractional position of
     * every output sample, then normalised so a steady signal keeps its level.
     */
    private class SincResampler(
        inputRate: Int,
        inputChannels: Int,
        outputRate: Int,
        private val sink: FileOutputStream,
    ) {
        private val channels = if (inputChannels < 1) 1 else inputChannels
        private val ratio = inputRate.toDouble() / outputRate.toDouble()
        private val table = DoubleArray(TAPS * STEPS + 2)

        /** Mono input history, with [consumed] as the absolute index of [0]. */
        private var samples = FloatArray(1 shl 14)
        private var count = 0
        private var consumed = 0L
        private var next = 0L

        private val out = ByteArray(1 shl 13)
        private var outLen = 0

        init {
            // The cutoff sits at 0.45 of the lower of the two rates; against the
            // input rate that is 0.45 / ratio cycles per sample.
            val edge = 0.45 / ratio
            var i = 0
            while (i < table.size) {
                val x = i.toDouble() / STEPS
                val z = 2.0 * PI * edge * x
                val sinc = if (x == 0.0) 1.0 else sin(z) / z
                val window = 0.42 +
                    0.5 * cos(PI * x / TAPS) +
                    0.08 * cos(2.0 * PI * x / TAPS)
                table[i] = 2.0 * edge * sinc * window
                i++
            }
            // Silence before the first sample, so the first output has history.
            consumed = -TAPS.toLong()
            var pad = 0
            while (pad < TAPS) {
                append(0f)
                pad++
            }
        }

        fun feed(chunk: ByteArray) {
            val frame = 2 * channels
            var offset = 0
            while (offset + frame <= chunk.size) {
                var sum = 0
                var channel = 0
                while (channel < channels) {
                    val low = chunk[offset + channel * 2].toInt() and 0xFF
                    val high = chunk[offset + channel * 2 + 1].toInt()
                    sum += ((high shl 8) or low).toShort().toInt()
                    channel++
                }
                append(sum.toFloat() / channels)
                offset += frame
            }
            pump()
        }

        fun finish() {
            val end = consumed + count
            while (true) {
                val position = next * ratio
                val base = floor(position).toLong()
                if (base - TAPS + 1 >= end) break
                while (consumed + count - 1 < base + TAPS) append(0f)
                emit(base, position - base)
                next++
                trim(base)
            }
            flushOut()
        }

        private fun pump() {
            while (true) {
                val position = next * ratio
                val base = floor(position).toLong()
                if (base + TAPS > consumed + count - 1) return
                emit(base, position - base)
                next++
                trim(base)
            }
        }

        private fun emit(base: Long, frac: Double) {
            var total = 0.0
            var value = 0.0
            var k = 0
            while (k < TAPS) {
                val left = table[index(frac + k)]
                val right = table[index(1.0 - frac + k)]
                value += left * sample(base - k) + right * sample(base + 1 + k)
                total += left + right
                k++
            }
            if (total != 0.0) value /= total
            write(value)
        }

        private fun index(x: Double): Int {
            val i = (x * STEPS).roundToInt()
            return i.coerceIn(0, table.size - 1)
        }

        private fun sample(absolute: Long): Double {
            val i = (absolute - consumed).toInt()
            return if (i < 0 || i >= count) 0.0 else samples[i].toDouble()
        }

        private fun append(value: Float) {
            if (count == samples.size) {
                val bigger = FloatArray(samples.size * 2)
                System.arraycopy(samples, 0, bigger, 0, count)
                samples = bigger
            }
            samples[count] = value
            count++
        }

        private fun trim(base: Long) {
            val keep = base - TAPS + 1
            val drop = keep - consumed
            if (drop <= 0) return
            val n = if (drop > count) count else drop.toInt()
            if (n <= 0) return
            System.arraycopy(samples, n, samples, 0, count - n)
            count -= n
            consumed += n
        }

        private fun write(value: Double) {
            val sample = value.roundToInt().coerceIn(-32768, 32767)
            if (outLen + 2 > out.size) flushOut()
            out[outLen] = (sample and 0xFF).toByte()
            out[outLen + 1] = ((sample shr 8) and 0xFF).toByte()
            outLen += 2
        }

        private fun flushOut() {
            if (outLen == 0) return
            sink.write(out, 0, outLen)
            outLen = 0
        }

        companion object {
            /** Taps on each side of the fractional position. */
            private const val TAPS = 32

            /** Table positions per input sample. */
            private const val STEPS = 512
        }
    }

    private fun unsupportedMessage(reason: String): String = when (reason) {
        "androidVersion" -> "Transcribing a saved recording needs Android 13 or newer"
        "noRecognizer" -> "This phone has no speech recogniser that can read a recording"
        else -> "Transcribing a saved recording is not available on this phone"
    }

    companion object {
        const val CHANNEL = "com.ahmedshaban.voicenotesflutter/audio_file_transcribe"

        /** One tag for every line this class writes to logcat. */
        const val TAG = "VoiceNotesTranscribe"

        /** Only a fallback: the decoder normally reports its own rate. */
        private const val DEFAULT_RATE = 16000

        /** What the recogniser is handed: 16 kHz mono 16-bit PCM. */
        private const val TARGET_RATE = 16000
        private const val DECODE_TIMEOUT_MS = 120_000L

        // RecognizerIntent.EXTRA_AUDIO_SOURCE and its three companions, added
        // in Android 13. Spelled out so the app does not need the newer SDK to
        // compile; the values are the platform's own.
        private const val EXTRA_AUDIO_SOURCE = "android.speech.extra.AUDIO_SOURCE"
        private const val EXTRA_AUDIO_SOURCE_CHANNEL_COUNT =
            "android.speech.extra.AUDIO_SOURCE_CHANNEL_COUNT"
        private const val EXTRA_AUDIO_SOURCE_ENCODING = "android.speech.extra.AUDIO_SOURCE_ENCODING"
        private const val EXTRA_AUDIO_SOURCE_SAMPLING_RATE =
            "android.speech.extra.AUDIO_SOURCE_SAMPLING_RATE"

        private fun failed(code: String, message: String): Map<String, Any?> =
            mapOf<String, Any?>("ok" to false, "text" to null, "code" to code, "message" to message)
    }
}
