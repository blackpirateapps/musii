package com.blackpirateapps.musii

import android.app.Activity
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.schabi.newpipe.extractor.exceptions.ContentNotAvailableException
import java.io.IOException
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

internal class YouTubeMusicPlugin : FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler {
    private val main = Handler(Looper.getMainLooper())
    private val videoIdPattern = Regex("[A-Za-z0-9_-]{11}")
    private lateinit var channel: MethodChannel
    private lateinit var worker: ExecutorService
    private lateinit var catalogWorker: ExecutorService
    private lateinit var historyWorker: ExecutorService
    private val resolver = YouTubeMusicResolver()
    private val catalog = YouTubeMusicCatalog()
    private var activity: Activity? = null
    private var signIn: YouTubeMusicSignIn? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        worker = Executors.newFixedThreadPool(2)
        catalogWorker = Executors.newFixedThreadPool(2)
        historyWorker = Executors.newSingleThreadExecutor()
        channel = MethodChannel(binding.binaryMessenger, "musii/youtube_music")
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "signIn") {
            startSignIn(result)
            return
        }
        val isPlayback = call.method == "getTrack" || call.method == "resolveAudio"
        val isHistory = call.method == "getPlaybackTracking" || call.method == "reportPlayback"
        val needsVideo = isPlayback || call.method in setOf(
            "getLyrics", "getTrackCollections", "getPlaybackTracking", "setSongLiked", "addToPlaylist",
        )
        val needsAccount = isHistory || call.method in setOf(
            "getLibrary", "getMixes", "getCommunityPlaylists", "getAccountProfile", "setCollectionInLibrary",
            "setSongLiked", "createPrivatePlaylist", "addToPlaylist",
        )
        if (!needsVideo && !needsAccount &&
            call.method !in setOf(
                "getHome", "getExplore", "searchSongs", "searchCollections", "getCollection", "getAlbumNames",
                "getTrackDurations",
            )
        ) {
            result.notImplemented()
            return
        }
        val cookie = call.argument<String>("cookie")
        val session = YouTubeMusicSession.fromCookie(cookie)
        if ((needsAccount || cookie != null) && session == null) {
            result.error("authentication", null, null)
            return
        }
        val videoId = call.argument<String>("videoId")
        if (needsVideo && (videoId == null || !videoIdPattern.matches(videoId))) {
            result.error("invalid_id", "Invalid video ID", null)
            return
        }
        val playlistVideos = if (call.method == "createPrivatePlaylist") {
            val ids = call.argument<List<*>>("videoIds") ?: listOfNotNull(videoId)
            if (ids.any { it !is String || !videoIdPattern.matches(it) }) {
                result.error("invalid_id", "Invalid video ID", null)
                return
            }
            ids.filterIsInstance<String>()
        } else emptyList()
        val nonce = call.argument<String>("nonce")
        if (isHistory && !YouTubeMusicHistory.validNonce(nonce)) {
            result.error("invalid_nonce", null, null)
            return
        }
        val executor = when {
            isPlayback -> worker
            isHistory -> historyWorker
            else -> catalogWorker
        }
        executor.execute {
            val reply = runCatching {
                when (call.method) {
                    "getTrack" -> resolver.getTrack(videoId!!)
                    "resolveAudio" -> resolver.resolveAudio(videoId!!)
                    "getPlaybackTracking" -> catalog.getPlaybackTracking(videoId!!, nonce!!, session!!)
                    "reportPlayback" -> YouTubeMusicHistory.report(
                        call.argument<String>("url"),
                        call.argument<String>("kind"),
                        nonce!!,
                        call.argument<String>("start"),
                        call.argument<String>("end"),
                        session!!,
                    )
                    "getHome" -> catalog.getHome(
                        call.argument<String>("feed").orEmpty(),
                        call.argument<String>("region"),
                        call.argument<String>("nextPage"),
                    )
                    "getExplore" -> catalog.getExplore(
                        call.argument<String>("feed").orEmpty(),
                        call.argument<String>("region"),
                        call.argument<String>("params"),
                        session,
                    )
                    "getAlbumNames" -> catalog.getAlbumNames(
                        call.argument<List<String>>("videoIds").orEmpty(),
                    )
                    "getTrackDurations" -> catalog.getTrackDurations(
                        call.argument<List<String>>("videoIds").orEmpty(),
                    )
                    "getLyrics" -> catalog.getLyrics(videoId!!)
                    "getTrackCollections" -> catalog.getTrackCollections(videoId!!)
                    "getLibrary" -> catalog.getLibrary(
                        call.argument<String>("kind").orEmpty(),
                        call.argument<String>("nextPage"),
                        session!!,
                    )
                    "setSongLiked" -> catalog.setSongLiked(
                        videoId!!,
                        call.argument<Boolean>("liked") ?: error("Missing song rating"),
                        session!!,
                    )
                    "createPrivatePlaylist" -> catalog.createPrivatePlaylist(
                        call.argument<String>("title").orEmpty(),
                        call.argument<String>("description"),
                        playlistVideos,
                        session!!,
                    )
                    "addToPlaylist" -> catalog.addToPlaylist(
                        call.argument<String>("playlistId").orEmpty(),
                        videoId!!,
                        session!!,
                    )
                    "setCollectionInLibrary" -> catalog.setCollectionInLibrary(
                        call.argument<String>("kind").orEmpty(),
                        call.argument<String>("browseId").orEmpty(),
                        call.argument<String>("albumPlaylistId"),
                        call.argument<Boolean>("saved") ?: error("Missing collection state"),
                        session!!,
                    )
                    "getMixes" -> catalog.getMixes(call.argument<String>("nextPage"), session!!)
                    "getCommunityPlaylists" -> catalog.getCommunityPlaylists(
                        call.argument<String>("region"),
                        call.argument<String>("nextPage"),
                        session!!,
                    )
                    "getAccountProfile" -> catalog.getAccountProfile(session!!)
                    "getCollection" -> catalog.getCollection(
                        call.argument<String>("browseId").orEmpty(),
                        call.argument<String>("nextPage"),
                        session,
                    )
                    "searchSongs" -> catalog.searchSongs(
                        call.argument<String>("query").orEmpty(),
                        call.argument<String>("nextPage"),
                        call.argument<Boolean>("importEligibleOnly") == true,
                    )
                    else -> catalog.search(
                        call.argument<String>("query").orEmpty(),
                        call.argument<String>("kind").orEmpty(),
                        call.argument<String>("nextPage"),
                    )
                }
            }
            main.post {
                if (executor.isShutdown) return@post
                reply.fold(
                    onSuccess = { result.success(it) },
                    onFailure = {
                        val code = when (it) {
                            is YouTubeMusicSession.Rejected -> "authentication"
                            is ContentNotAvailableException -> "unavailable"
                            is IOException -> "network"
                            else -> "extraction"
                        }
                        // Extractor exception messages may include temporary URLs.
                        result.error(code, null, null)
                    },
                )
            }
        }
    }

    private fun startSignIn(result: MethodChannel.Result) {
        val host = activity
        if (host == null || signIn != null) {
            result.error("sign_in", null, null)
            return
        }
        signIn = YouTubeMusicSignIn(host, ::verifyAccount) { account, error ->
            signIn = null
            if (error != null) {
                result.error(error, null, null)
            } else {
                result.success(account ?: emptyMap<String, String>())
            }
        }
        signIn?.show()
    }

    private fun verifyAccount(session: YouTubeMusicSession, complete: (Result<Map<String, String>>) -> Unit) {
        val executor = catalogWorker
        executor.execute {
            val account = runCatching { catalog.getAccountProfile(session) }
            main.post { if (!executor.isShutdown) complete(account) }
        }
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onDetachedFromActivity() {
        activity = null
        signIn?.finish()
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        onDetachedFromActivity()
        channel.setMethodCallHandler(null)
        worker.shutdownNow()
        catalogWorker.shutdownNow()
        historyWorker.shutdownNow()
    }
}
