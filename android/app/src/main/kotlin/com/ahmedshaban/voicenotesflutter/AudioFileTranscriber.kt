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
import java.io.FileOutputStream
import java.io.IOException
import java.util.Locale
import java.util.concurrent.Executors
import kotlin.math.roundToInt

/**
 * Turns a saved recording into words by handing the audio to Android's own
 * speech recogniser as a file.
 *
 * The clip is decoded to 16 kHz mono PCM in the app's cache, and the open file
 * descriptor is passed in `RecognizerIntent.EXTRA_AUDIO_SOURCE` (Android 13 and
 * newer). The recogniser should read that file instead of opening the
 * microphone, so headphones, Bluetooth, silent mode and a noisy room make no
 * difference, and nothing is played out loud.
 *
 * This build is instrumented: every failure carries the decoded PCM size, the
 * recogniser's error name and code, how long the session lasted, and whether a
 * microphone was in use while it ran. That is what tells a silent fall-back to
 * the microphone apart from audio the recogniser could not use. The same facts
 * go to logcat under [TAG].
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
    private var timeout: Runnable? = null
    private var flush: Runnable? = null
    private var micProbe: Runnable? = null

    /** Facts about the run in progress: the decoded size, when it started, and
     *  whether anything held the microphone while the recogniser was open. */
    private var pcmBytes = 0L
    private var startedAt = 0L
    private var micSample = "not sampled"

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
                            "The decoded audio is empty: 0 bytes of PCM at 16 kHz mono " +
                                "16-bit, so there was nothing for the recogniser to read",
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
        pcmFile?.delete()
        pcmFile = null
    }

    // ------------------------------------------------------------- recognise

    private fun startRecognition(mine: Int, pcm: File, localeId: String?) {
        pcmBytes = pcm.length()
        startedAt = SystemClock.elapsedRealtime()

        val descriptor = try {
            ParcelFileDescriptor.open(pcm, ParcelFileDescriptor.MODE_READ_ONLY)
        } catch (error: Exception) {
            pcm.delete()
            finish(mine, failed("decode", "The phone could not open the converted audio"))
            return
        }
        pcmFile = pcm
        audioSource = descriptor

        // The descriptor has to be a real, seekable file positioned at its
        // start, and it has to stay open for the whole session. Say so in the
        // log, so a bad descriptor is visible instead of guessed at.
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
            "pcm file=${pcm.name} bytes=${pcm.length()} statSize=$statSize " +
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
        intent.putExtra(EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
        intent.putExtra(EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
        intent.putExtra(EXTRA_AUDIO_SOURCE_SAMPLING_RATE, TARGET_RATE)
        if (!localeId.isNullOrBlank()) {
            intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, localeId)
        }

        try {
            created.startListening(intent)
        } catch (error: Exception) {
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

        val lengthMs = pcm.length() * 1000L / (2L * TARGET_RATE)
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
            "PCM $pcmBytes bytes = ${seconds(pcmBytes)} s at 16 kHz mono 16-bit; " +
            "events=[${if (timeline.isEmpty()) "none" else timeline.toString()}]; " +
            "mic at 500 ms: $micSample; mic now: ${microphonesInUse()}"

    /** Adds one recogniser callback and the moment it arrived. */
    private fun note(event: String) {
        if (timeline.isNotEmpty()) timeline.append(',')
        timeline.append(event).append('@').append(SystemClock.elapsedRealtime() - startedAt)
    }

    /** The length [bytes] of 16 kHz mono 16-bit PCM works out to. */
    private fun seconds(bytes: Long): String =
        String.format(Locale.US, "%.2f", bytes.toDouble() / (2.0 * TARGET_RATE))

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
     * Decodes the clip to 16 kHz mono 16-bit PCM in a cache file and returns
     * it. AAC in an m4a container is what the recorder writes; anything else
     * Android can decode works the same way.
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
                TARGET_RATE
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
            var resampler = PcmResampler(inputRate, inputChannels, TARGET_RATE, output)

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
                    Log.i(TAG, "decode format changed: rate=$rate channels=$channels")
                    if (rate != inputRate || channels != inputChannels) {
                        inputRate = rate
                        inputChannels = channels
                        resampler = PcmResampler(rate, channels, TARGET_RATE, output)
                    }
                } else if (outIndex >= 0) {
                    val buffer = created.getOutputBuffer(outIndex)
                    if (buffer != null && info.size > 0) {
                        buffer.position(info.offset)
                        buffer.limit(info.offset + info.size)
                        val chunk = ByteArray(info.size)
                        buffer.get(chunk)
                        resampler.feed(chunk)
                        decoded += info.size.toLong()
                    }
                    created.releaseOutputBuffer(outIndex, false)
                    if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        outputDone = true
                    }
                }
            }

            resampler.finish()
            output.flush()
            output.close()
            sink = null
            pcmBytes = pcm.length()
            Log.i(
                TAG,
                "decode done: source=${source.length()} bytes decoded=$decoded pcm=${pcm.length()} " +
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
     * Turns decoded PCM into the 16 kHz mono 16-bit stream the recogniser is
     * told to expect: channels are averaged down to one, and the rate is
     * changed by linear interpolation.
     */
    private class PcmResampler(
        inputRate: Int,
        inputChannels: Int,
        outputRate: Int,
        private val sink: FileOutputStream,
    ) {
        private val channels = if (inputChannels < 1) 1 else inputChannels
        private val step = inputRate.toDouble() / outputRate.toDouble()
        private var previous = 0.0
        private var started = false
        private var position = 0.0
        private val buffer = ByteArray(4096)
        private var length = 0

        fun feed(chunk: ByteArray) {
            val frameBytes = 2 * channels
            var offset = 0
            while (offset + frameBytes <= chunk.size) {
                var sum = 0
                var channel = 0
                while (channel < channels) {
                    val low = chunk[offset + channel * 2].toInt() and 0xFF
                    val high = chunk[offset + channel * 2 + 1].toInt()
                    sum += ((high shl 8) or low).toShort().toInt()
                    channel++
                }
                val mono = sum.toDouble() / channels
                if (started) {
                    while (position < 1.0) {
                        write(previous + (mono - previous) * position)
                        position += step
                    }
                    position -= 1.0
                }
                previous = mono
                started = true
                offset += frameBytes
            }
        }

        fun finish() {
            flush()
        }

        private fun write(value: Double) {
            val sample = value.roundToInt().coerceIn(-32768, 32767)
            if (length + 2 > buffer.size) flush()
            buffer[length] = (sample and 0xFF).toByte()
            buffer[length + 1] = ((sample shr 8) and 0xFF).toByte()
            length += 2
        }

        private fun flush() {
            if (length == 0) return
            sink.write(buffer, 0, length)
            length = 0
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
