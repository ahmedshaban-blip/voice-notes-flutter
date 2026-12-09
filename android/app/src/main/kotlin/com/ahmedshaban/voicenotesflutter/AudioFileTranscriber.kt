package com.ahmedshaban.voicenotesflutter

import android.content.Context
import android.content.Intent
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.util.concurrent.Executors
import kotlin.math.roundToInt

/**
 * Turns a saved recording into words by handing the audio to Android's own
 * speech recogniser as a file.
 *
 * The clip is decoded to 16 kHz mono PCM in the app's cache, and the open file
 * descriptor is passed in `RecognizerIntent.EXTRA_AUDIO_SOURCE` (Android 13 and
 * newer). The recogniser reads that file instead of opening the microphone, so
 * headphones, Bluetooth, silent mode and a noisy room make no difference, and
 * nothing is played out loud. The player and the microphone are never touched
 * here.
 *
 * One transcription runs at a time. Every path answers the Dart side exactly
 * once, with either the words or a reason.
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
        decoder.execute {
            val pcm = try {
                decodeToPcm(source)
            } catch (error: Exception) {
                val reason = error.message ?: error.javaClass.simpleName
                mainHandler.post {
                    if (mine == run && pending != null) {
                        finish(mine, failed("decode", "The phone could not read this recording: $reason"))
                    }
                }
                return@execute
            }
            mainHandler.post {
                if (mine != run || pending == null) {
                    pcm.delete()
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
        val descriptor = try {
            ParcelFileDescriptor.open(pcm, ParcelFileDescriptor.MODE_READ_ONLY)
        } catch (error: Exception) {
            pcm.delete()
            finish(mine, failed("decode", "The phone could not open the converted audio"))
            return
        }
        pcmFile = pcm
        audioSource = descriptor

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
            finish(mine, failed("timeout", "The recogniser did not answer in time"))
        }
        timeout = guard
        mainHandler.postDelayed(guard, lengthMs + 20000)
    }

    private fun listener(mine: Int): RecognitionListener = object : RecognitionListener {
        override fun onReadyForSpeech(params: Bundle?) {}

        override fun onBeginningOfSpeech() {}

        override fun onRmsChanged(rmsdB: Float) {}

        override fun onBufferReceived(buffer: ByteArray?) {}

        override fun onEndOfSpeech() {}

        override fun onEvent(eventType: Int, params: Bundle?) {}

        override fun onPartialResults(partialResults: Bundle?) {
            // The file is read in one go: the final result carries the words.
        }

        override fun onResults(results: Bundle?) {
            val words = results
                ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                ?.firstOrNull()
                ?.trim()
                .orEmpty()
            if (words.isEmpty()) {
                finish(mine, failed("silence", "The recogniser heard no words in the recording"))
            } else {
                finish(mine, mapOf<String, Any?>("ok" to true, "text" to words, "code" to null, "message" to ""))
            }
        }

        override fun onError(error: Int) {
            finish(mine, failureFor(error))
        }
    }

    private fun failureFor(error: Int): Map<String, Any?> = when (error) {
        SpeechRecognizer.ERROR_NO_MATCH,
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT ->
            failed("silence", "The recogniser heard no words in the recording")

        SpeechRecognizer.ERROR_NETWORK,
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT ->
            failed("network", "The speech service needs a connection right now")

        SpeechRecognizer.ERROR_AUDIO ->
            failed("audio", "The recogniser could not read the audio in this recording")

        SpeechRecognizer.ERROR_CLIENT ->
            failed("session", "The recogniser dropped the session before it started")

        SpeechRecognizer.ERROR_RECOGNIZER_BUSY ->
            failed("busy", "The recogniser is busy")

        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS ->
            failed("permission", "Android refused the request")

        SpeechRecognizer.ERROR_SERVER,
        SpeechRecognizer.ERROR_SERVER_DISCONNECTED,
        SpeechRecognizer.ERROR_TOO_MANY_REQUESTS ->
            failed("server", "The speech service refused the request")

        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
        SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE ->
            failed("language", "This phone has no speech support for that language")

        else -> failed("other", "Speech recognition failed (Android error $error)")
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
