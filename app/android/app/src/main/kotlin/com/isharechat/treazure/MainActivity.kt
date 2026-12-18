package com.isharechat.treazure

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "treazure/local-note-images")
            .setMethodCallHandler { call, result ->
                if (call.method == "privateRoot") {
                    result.success(File(noBackupFilesDir, "note-images-v1").absolutePath)
                } else {
                    result.notImplemented()
                }
            }
    }
}
