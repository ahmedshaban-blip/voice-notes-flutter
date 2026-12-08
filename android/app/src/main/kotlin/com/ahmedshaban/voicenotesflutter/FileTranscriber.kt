package com.ahmedshaban.voicenotesflutter

import android.content.Context
import android.content.Intent
import android.media.AudioFormat
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Hands a saved audio file to the phone's speech recogniser instead of the
 * microphone.
 *
 * `RecognizerIntent.EXTRA_AUDIO_SOURCE` (API 33+) is the only public way to do
 * that, and the Android docs say a recogniser implementation may ignore it. So
 * this class never assumes the file was read: it reports `ok` with the words,
 * or `unsupported` / `empty` / `error` / `timeout`, and the app falls back to
 * playing the clip out loud for the recogniser to hear.
 *
 * The app records AAC-LC, mono, 44.1 kHz, so those are the format hints passed
 * along with the file. Whether the installed service decodes AAC through this
 * route is exactly what the app cannot know without trying it on the phone.
 */
class FileTranscriber(private val context: Context) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "com.ahmedshaban.voicenotesflutter/file_transcriber"
    }

    private val main = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var pending: MethodChannel.Result? = null
    private var audio: ParcelFileDescriptor? = null
    private var timeout: Runnable? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isSupported" -> result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU)
            "transcribe" -> {
                val path = call.argument<String>("path")
                val locale = call.argument<String>("locale")
                val timeoutMs = (call.argument<Int>("timeoutMs") ?: 60000).toLong()
                if (path.isNullOrEmpty()) {
                    result.error("bad_arguments", "No file path", null)
                    return
                }
                start(path, locale, timeoutMs, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun start(
        path: String,
        locale: String?,
        timeoutMs: Long,
        result: MethodChannel.Result,
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(
                mapOf(
                    "status" to "unsupported",
                    "detail" to "Android ${Build.VERSION.RELEASE} has no EXTRA_AUDIO_SOURCE",
                )
            )
            return
        }
        if (!File(path).exists()) {
            result.success(mapOf("status" to "error", "detail" to "The recording file is missing"))
            return
        }
        clear()
        pending = result
        try {
            val descriptor = ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY)
            audio = descriptor
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
                if (!locale.isNullOrEmpty()) putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, descriptor)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_AAC_LC)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, 44100)
            }
            val created = SpeechRecognizer.createSpeechRecognizer(context)
            if (created == null) {
                finish(mapOf("status" to "unsupported", "detail" to "No speech recogniser on this phone"))
                return
            }
            recognizer = created
            created.setRecognitionListener(listener)
            created.startListening(intent)
            val run = Runnable {
                finish(mapOf("status" to "timeout", "detail" to "No answer within ${timeoutMs / 1000}s"))
            }
            timeout = run
            main.postDelayed(run, timeoutMs)
        } catch (error: Exception) {
            finish(
                mapOf(
                    "status" to "error",
                    "detail" to (error.message ?: error.toString()),
                )
            )
        }
    }

    private val listener = object : RecognitionListener {
        override fun onReadyForSpeech(params: Bundle?) {}
        override fun onBeginningOfSpeech() {}
        override fun onRmsChanged(rmsdB: Float) {}
        override fun onBufferReceived(buffer: ByteArray?) {}
        override fun onEndOfSpeech() {}

        override fun onError(error: Int) {
            finish(mapOf("status" to "error", "detail" to errorName(error)))
        }

        override fun onResults(results: Bundle?) {
            val text = results
                ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                ?.firstOrNull { it.isNotBlank() }
            if (text.isNullOrBlank()) {
                finish(
                    mapOf(
                        "status" to "empty",
                        "detail" to "The recogniser took the file but heard no words",
                    )
                )
            } else {
                finish(mapOf("status" to "ok", "text" to text))
            }
        }

        override fun onPartialResults(partialResults: Bundle?) {}
        override fun onEvent(eventType: Int, params: Bundle?) {}
    }

    /** Answers whoever is waiting, once, and lets go of the recogniser. */
    private fun finish(payload: Map<String, Any?>) {
        val waiting = pending
        pending = null
        clear()
        if (waiting != null) waiting.success(payload)
    }

    private fun clear() {
        timeout?.let { main.removeCallbacks(it) }
        timeout = null
        try {
            recognizer?.destroy()
        } catch (_: Exception) {
        }
        recognizer = null
        try {
            audio?.close()
        } catch (_: Exception) {
        }
        audio = null
    }

    private fun errorName(error: Int): String = when (error) {
        SpeechRecognizer.ERROR_AUDIO -> "ERROR_AUDIO"
        SpeechRecognizer.ERROR_CLIENT -> "ERROR_CLIENT"
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "ERROR_INSUFFICIENT_PERMISSIONS"
        SpeechRecognizer.ERROR_NETWORK -> "ERROR_NETWORK"
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "ERROR_NETWORK_TIMEOUT"
        SpeechRecognizer.ERROR_NO_MATCH -> "ERROR_NO_MATCH"
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "ERROR_RECOGNIZER_BUSY"
        SpeechRecognizer.ERROR_SERVER -> "ERROR_SERVER"
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "ERROR_SPEECH_TIMEOUT"
        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED -> "ERROR_LANGUAGE_NOT_SUPPORTED"
        SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "ERROR_LANGUAGE_UNAVAILABLE"
        else -> "ERROR_$error"
    }
}
