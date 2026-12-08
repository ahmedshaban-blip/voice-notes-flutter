package com.ahmedshaban.voicenotesflutter

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Lets the note ask the recogniser to read a saved recording instead of
        // the microphone. See FileTranscriber.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            FileTranscriber.CHANNEL,
        ).setMethodCallHandler(FileTranscriber(this))
    }
}
