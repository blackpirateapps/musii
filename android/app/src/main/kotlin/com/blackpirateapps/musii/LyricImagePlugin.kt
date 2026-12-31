package com.blackpirateapps.musii

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.system.ErrnoException
import android.system.OsConstants
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.io.File
import java.io.IOException

class LyricImageProvider : FileProvider()

class LyricImagePlugin : FlutterPlugin, ActivityAware {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private var activityBinding: ActivityPluginBinding? = null
    private var sharing: MethodChannel.Result? = null
    private var permission: Pair<File, MethodChannel.Result>? = null
    private var saving = false
    private val main = Handler(Looper.getMainLooper())

    private val chooserResult = PluginRegistry.ActivityResultListener { request, _, _ ->
        if (request != SHARE_REQUEST || sharing == null) false
        else {
            // Android's chooser result does not indicate that a recipient posted anything.
            sharing?.success(true)
            sharing = null
            true
        }
    }

    private val permissionResult = PluginRegistry.RequestPermissionsResultListener { request, _, grants ->
        val pending = permission
        if (request != STORAGE_REQUEST || pending == null) false
        else {
            permission = null
            if (grants.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
                save(pending.first, pending.second)
            } else {
                pending.second.error("PERMISSION", null, null)
            }
            true
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "musii/lyric_images")
        channel.setMethodCallHandler { call, result ->
            if (call.method != "share" && call.method != "save") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val activity = activityBinding?.activity
            if (activity == null || activity.isFinishing || activity.isDestroyed ||
                sharing != null || permission != null || saving) {
                result.error("UNAVAILABLE", null, null)
                return@setMethodCallHandler
            }
            val name = call.arguments as? String
            if (name == null || !NAME.matches(name)) {
                result.error("INVALID_FILE", null, null)
                return@setMethodCallHandler
            }
            val file = File(File(context.cacheDir, CACHE_DIRECTORY), name)
            if (call.method == "share") {
                try {
                    val uri = FileProvider.getUriForFile(context, "${context.packageName}.lyric-images", file)
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = PNG
                        putExtra(Intent.EXTRA_STREAM, uri)
                        clipData = ClipData.newUri(context.contentResolver, "Musii", uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    if (send.resolveActivity(context.packageManager) == null) {
                        result.error("NO_TARGET", null, null)
                    } else {
                        sharing = result
                        @Suppress("DEPRECATION")
                        activity.startActivityForResult(
                            Intent.createChooser(send, "Share lyrics"), SHARE_REQUEST
                        )
                    }
                } catch (_: ActivityNotFoundException) {
                    sharing = null
                    result.error("NO_TARGET", null, null)
                } catch (_: RuntimeException) {
                    sharing = null
                    result.error("UNAVAILABLE", null, null)
                }
            } else if (Build.VERSION.SDK_INT < 29 &&
                activity.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED) {
                permission = file to result
                try {
                    activity.requestPermissions(
                        arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), STORAGE_REQUEST
                    )
                } catch (_: RuntimeException) {
                    permission = null
                    result.error("PERMISSION", null, null)
                }
            } else {
                save(file, result)
            }
        }
    }

    private fun save(file: File, result: MethodChannel.Result) {
        saving = true
        Thread({
            try {
                if (Build.VERSION.SDK_INT >= 29) {
                    saveToMediaStore(file)
                } else {
                    saveLegacy(file)
                }
                main.post {
                    saving = false
                    result.success(true)
                }
            } catch (error: Exception) {
                val code = when {
                    error is SecurityException -> "PERMISSION"
                    generateSequence<Throwable>(error) { it.cause }
                        .any { it is ErrnoException && it.errno == OsConstants.ENOSPC } -> "NO_SPACE"
                    else -> "SAVE_FAILED"
                }
                main.post {
                    saving = false
                    result.error(code, null, null)
                }
            }
        }, "musii-lyric-image-save").start()
    }

    @android.annotation.TargetApi(29)
    private fun saveToMediaStore(file: File) {
        val resolver = context.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, file.name)
            put(MediaStore.Images.Media.MIME_TYPE, PNG)
            put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/Musii")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val collection = MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri = resolver.insert(collection, values) ?: throw IOException()
        try {
            val output = resolver.openOutputStream(uri) ?: throw IOException()
            output.use { sink -> file.inputStream().use { it.copyTo(sink) } }
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            if (resolver.update(uri, values, null, null) != 1) throw IOException()
        } catch (error: Exception) {
            runCatching { resolver.delete(uri, null, null) }
            throw error
        }
    }

    @Suppress("DEPRECATION")
    private fun saveLegacy(file: File) {
        val pictures = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES)
        val directory = File(pictures, "Musii")
        if (!directory.isDirectory && !directory.mkdirs()) throw IOException()
        val target = File(directory, file.name)
        val staged = File.createTempFile(".musii-", ".partial", directory)
        var reserved = false
        try {
            staged.outputStream().use { sink ->
                file.inputStream().use { it.copyTo(sink) }
                sink.fd.sync()
            }
            reserved = target.createNewFile()
            if (!reserved || !staged.renameTo(target)) throw IOException()
            // Scan before reporting success so the file is visible to gallery apps.
            val scanned = java.util.concurrent.CountDownLatch(1)
            var registered = false
            MediaScannerConnection.scanFile(context, arrayOf(target.path), arrayOf(PNG)) { _, uri ->
                registered = uri != null
                scanned.countDown()
            }
            if (!scanned.await(15, java.util.concurrent.TimeUnit.SECONDS) || !registered) throw IOException()
        } catch (error: Exception) {
            if (reserved) target.delete()
            throw error
        } finally {
            staged.delete()
        }
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addActivityResultListener(chooserResult)
        binding.addRequestPermissionsResultListener(permissionResult)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() {
        activityBinding?.removeActivityResultListener(chooserResult)
        activityBinding?.removeRequestPermissionsResultListener(permissionResult)
        activityBinding = null
    }

    override fun onDetachedFromActivity() {
        onDetachedFromActivityForConfigChanges()
        sharing?.success(false)
        sharing = null
        permission?.second?.error("UNAVAILABLE", null, null)
        permission = null
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    private companion object {
        const val CACHE_DIRECTORY = "lyric_images"
        const val PNG = "image/png"
        const val SHARE_REQUEST = 5141
        const val STORAGE_REQUEST = 5142
        val NAME = Regex("Musii-[0-9]+-[0-9a-f]{24}\\.png")
    }
}
