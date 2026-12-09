package com.ahmedshaban.voicenotesflutter

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var transcriber: AudioFileTranscriber? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val created = AudioFileTranscriber(applicationContext)
        created.register(flutterEngine.dartExecutor.binaryMessenger)
        transcriber = created
    }

    override fun onDestroy() {
        transcriber?.dispose()
        transcriber = null
        super.onDestroy()
    }
}
