package com.blackpirateapps.musii

import android.content.Intent
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var jamChannel: MethodChannel? = null
    private var pendingJamInvite: String? = null
    private var songLinksChannel: MethodChannel? = null
    private var pendingSongLink: String? = null
    private val songPath = Regex("/[A-Za-z0-9_-]{11}")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (!flutterEngine.plugins.has(YouTubeMusicPlugin::class.java)) {
            flutterEngine.plugins.add(YouTubeMusicPlugin())
        }
        if (!flutterEngine.plugins.has(AppUpdatePlugin::class.java)) {
            flutterEngine.plugins.add(AppUpdatePlugin())
        }

        if (!flutterEngine.plugins.has(JamPhotoPlugin::class.java)) {
            flutterEngine.plugins.add(JamPhotoPlugin())
        }

        if (!flutterEngine.plugins.has(LyricImagePlugin::class.java)) {
            flutterEngine.plugins.add(LyricImagePlugin())
        }

        if (!flutterEngine.plugins.has(PlaylistFilePlugin::class.java)) {
            flutterEngine.plugins.add(PlaylistFilePlugin())
        }

        pendingSongLink = songLink(intent)
        songLinksChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "musii/song_links")
        songLinksChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "takeLink" -> {
                    val link = pendingSongLink
                    pendingSongLink = null
                    result.success(link)
                }
                "share" -> {
                    val link = call.arguments as? String
                    if (link == null) {
                        result.error("INVALID_LINK", null, null)
                    } else {
                        val send = Intent(Intent.ACTION_SEND)
                            .setType("text/plain")
                            .putExtra(Intent.EXTRA_TEXT, link)
                        startActivity(Intent.createChooser(send, "Share song"))
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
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
        songLink(intent)?.let { link ->
            pendingSongLink = link
            songLinksChannel?.invokeMethod("linkAvailable", null)
        }
        jamInvite(intent)?.let { invite ->
            pendingJamInvite = invite
            jamChannel?.invokeMethod("inviteAvailable", null)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        jamChannel?.setMethodCallHandler(null)
        jamChannel = null
        pendingJamInvite = null
        songLinksChannel?.setMethodCallHandler(null)
        songLinksChannel = null
        pendingSongLink = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun songLink(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        val data = intent.data ?: return null
        if (data.userInfo != null || data.port != -1) return null
        val path = data.path ?: return null
        val videoPath = when {
            data.scheme == "https" && data.host == "jam.blackpiratex.com" &&
                path.startsWith("/song/") -> path.removePrefix("/song")
            data.scheme == "musii" && data.host == "song" -> path
            else -> return null
        }
        if (!songPath.matches(videoPath)) return null
        intent.data = null
        return data.toString()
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
