package com.blackpirateapps.musii

import android.app.Activity
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

class PlaylistFilePlugin : FlutterPlugin, ActivityAware,
    MethodChannel.MethodCallHandler, PluginRegistry.ActivityResultListener {
    private lateinit var channel: MethodChannel
    private var binding: ActivityPluginBinding? = null
    private var pending: MethodChannel.Result? = null
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(engine: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(engine.binaryMessenger, "musii/playlist_file")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(engine: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        finish(null)
        worker.shutdown()
    }

    override fun onAttachedToActivity(activity: ActivityPluginBinding) {
        binding = activity
        activity.addActivityResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        binding?.removeActivityResultListener(this)
        binding = null
    }

    override fun onReattachedToActivityForConfigChanges(activity: ActivityPluginBinding) =
        onAttachedToActivity(activity)

    override fun onDetachedFromActivity() {
        onDetachedFromActivityForConfigChanges()
        finish(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "pick") {
            result.notImplemented()
            return
        }
        val activity = binding?.activity
        if (activity == null || pending != null) {
            result.error("UNAVAILABLE", "The document picker is unavailable.", null)
            return
        }
        pending = result
        try {
            activity.startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("*/*")
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
                PICK,
            )
        } catch (_: Exception) {
            finish(null, "The document picker could not be opened.")
        }
    }

    override fun onActivityResult(request: Int, result: Int, data: Intent?): Boolean {
        if (request != PICK) return false
        val reply = pending ?: return true
        val uri = data?.data
        if (result != Activity.RESULT_OK || uri == null) {
            finish(null)
            return true
        }
        val resolver = binding?.activity?.contentResolver
        if (uri.scheme != "content" || resolver == null) {
            finish(null, "Choose a document from the file picker.")
            return true
        }
        worker.execute {
            var resultData: Map<String, Any>? = null
            var error: String? = null
            try {
                var name = ""
                resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
                    null, null, null)?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        name = cursor.getString(0).orEmpty()
                        if (!cursor.isNull(1) && cursor.getLong(1) > MAX_BYTES) throw TooLarge()
                    }
                }
                val extension = name.substringAfterLast('.', "").lowercase()
                if (extension !in EXTENSIONS) {
                    error = "Choose a JSON, CSV, M3U or M3U8 file. Extract ZIP exports first."
                } else {
                    val output = ByteArrayOutputStream()
                    resolver.openInputStream(uri)?.use { input ->
                        val buffer = ByteArray(8192)
                        while (true) {
                            val count = input.read(buffer)
                            if (count < 0) break
                            if (count == 0) throw java.io.IOException("Empty read")
                            if (output.size() + count > MAX_BYTES) throw TooLarge()
                            output.write(buffer, 0, count)
                        }
                    } ?: throw java.io.IOException("File unavailable")
                    resultData = mapOf("name" to name.takeLast(512), "bytes" to output.toByteArray())
                }
            } catch (_: TooLarge) {
                error = "Choose a playlist file smaller than 4 MiB."
            } catch (_: Exception) {
                error = "This file could not be read. Choose the file again."
            }
            main.post { if (pending === reply) finish(resultData, error) }
        }
        return true
    }

    private fun finish(data: Map<String, Any>?, error: String? = null) {
        val reply = pending
        pending = null
        if (error == null) reply?.success(data) else reply?.error("FILE", error, null)
    }

    private class TooLarge : Exception()

    companion object {
        private const val PICK = 6109
        private const val MAX_BYTES = 4 * 1024 * 1024
        private val EXTENSIONS = setOf("json", "csv", "m3u", "m3u8")
    }
}
