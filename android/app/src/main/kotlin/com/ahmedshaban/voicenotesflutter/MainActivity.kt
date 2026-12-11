package com.ahmedshaban.voicenotesflutter

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var transcriber: AudioFileTranscriber? = null
    private var speaker: SpeakerAudio? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val created = AudioFileTranscriber(applicationContext)
        created.register(flutterEngine.dartExecutor.binaryMessenger)
        transcriber = created
        val loud = SpeakerAudio(applicationContext)
        loud.register(flutterEngine.dartExecutor.binaryMessenger)
        speaker = loud
    }

    override fun onDestroy() {
        transcriber?.dispose()
        transcriber = null
        speaker?.dispose()
        speaker = null
        super.onDestroy()
    }
}
