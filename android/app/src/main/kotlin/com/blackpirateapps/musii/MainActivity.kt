package com.blackpirateapps.musii

import android.content.Intent
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var jamChannel: MethodChannel? = null
    private var pendingJamInvite: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (!flutterEngine.plugins.has(YouTubeMusicPlugin::class.java)) {
            flutterEngine.plugins.add(YouTubeMusicPlugin())
        }
        if (!flutterEngine.plugins.has(AppUpdatePlugin::class.java)) {
            flutterEngine.plugins.add(AppUpdatePlugin())
        }

        pendingJamInvite = jamInvite(intent)
        jamChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.blackpirateapps.musii/jam")
        jamChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "takeInvite" -> {
                    result.success(pendingJamInvite)
                    pendingJamInvite = null
                }
                "share" -> {
                    val invite = call.arguments as? String
                    if (invite == null) {
                        result.error("INVALID_INVITE", null, null)
                    } else {
                        val send = Intent(Intent.ACTION_SEND)
                            .setType("text/plain")
                            .putExtra(Intent.EXTRA_TEXT, invite)
                        startActivity(Intent.createChooser(send, "Share Jam invite"))
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        jamInvite(intent)?.let { invite ->
            pendingJamInvite = invite
            jamChannel?.invokeMethod("inviteAvailable", null)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        jamChannel?.setMethodCallHandler(null)
        jamChannel = null
        pendingJamInvite = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun jamInvite(intent: Intent?): String? {
        val data = intent?.data ?: return null
        return if (intent.action == Intent.ACTION_VIEW && data.scheme == "https" && data.path == "/join") {
            intent.data = null
            data.toString()
        } else {
            null
        }
    }
}
