package com.blackpirateapps.musii

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (!flutterEngine.plugins.has(YouTubeMusicPlugin::class.java)) {
            flutterEngine.plugins.add(YouTubeMusicPlugin())
        }
        if (!flutterEngine.plugins.has(AppUpdatePlugin::class.java)) {
            flutterEngine.plugins.add(AppUpdatePlugin())
        }
    }
}
