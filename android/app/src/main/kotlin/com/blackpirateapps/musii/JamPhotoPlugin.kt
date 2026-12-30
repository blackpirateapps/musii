package com.blackpirateapps.musii

import android.app.Activity
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ColorSpace
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.annotation.RequiresApi
import androidx.core.content.FileProvider
import androidx.exifinterface.media.ExifInterface
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.io.ByteArrayOutputStream
import java.io.DataInputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.roundToInt

class JamPhotoProvider : FileProvider()

class JamPhotoPlugin : FlutterPlugin, ActivityAware, PluginRegistry.ActivityResultListener,
    MethodChannel.MethodCallHandler {
    private companion object {
        const val PICK = 6142
        const val CAPTURE = 6143
        const val MAX_SOURCE_BYTES = 48L * 1024 * 1024
        const val MAX_SOURCE_PIXELS = 100_000_000L
        val stillFormats = setOf("image/jpeg", "image/png", "image/webp", "image/heif", "image/heic", "image/avif")
    }

    private lateinit var context: Context
    private lateinit var channel: MethodChannel
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var activity: ActivityPluginBinding? = null
    private var pending: MethodChannel.Result? = null
    private var capture: File? = null
    private var maxBytes = 0
    private var maxSide = 0
    private val scratch get() = File(context.cacheDir, "jam-photos")

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "musii/jam_photos")
        channel.setMethodCallHandler(this)
        // A camera result from a previous process has no active draft.
        worker.execute { scratch.listFiles()?.forEach { it.delete() } }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding
        binding.addActivityResultListener(this)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        onAttachedToActivity(binding)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity?.removeActivityResultListener(this)
        activity = null
    }

    override fun onDetachedFromActivity() {
        onDetachedFromActivityForConfigChanges()
        finish()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "cameraAvailable") {
            result.success(Intent(MediaStore.ACTION_IMAGE_CAPTURE).resolveActivity(context.packageManager) != null)
            return
        }
        if (call.method != "pick") {
            result.notImplemented()
            return
        }
        val host = activity?.activity
        if (host == null || pending != null) {
            result.error("PHOTO_UNAVAILABLE", "The photo picker is unavailable.", null)
            return
        }
        val camera = call.argument<Boolean>("camera") == true
        maxBytes = (call.argument<Int>("maxBytes") ?: 0).coerceIn(1, 2_000_000)
        maxSide = (call.argument<Int>("maxSide") ?: 0).coerceIn(1, 1600)
        pending = result
        if (!camera) {
            try {
                val intent = ActivityResultContracts.PickVisualMedia().createIntent(
                    host, PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly),
                )
                host.startActivityForResult(intent, PICK)
            } catch (error: Exception) {
                finish(error = error)
            }
            return
        }
        worker.execute {
            try {
                scratch.mkdirs()
                val file = File.createTempFile("capture-", ".jpg", scratch)
                main.post {
                    if (pending !== result) {
                        worker.execute { file.delete() }
                        return@post
                    }
                    capture = file
                    try {
                        val uri = FileProvider.getUriForFile(context, "${context.packageName}.jam-photos", file)
                        val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE)
                            .putExtra(MediaStore.EXTRA_OUTPUT, uri)
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                        intent.clipData = ClipData.newRawUri("Jam photo", uri)
                        (activity?.activity ?: throw IOException()).startActivityForResult(intent, CAPTURE)
                    } catch (error: Exception) {
                        finish(error = error)
                    }
                }
            } catch (error: Exception) {
                main.post { if (pending === result) finish(error = error) }
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != PICK && requestCode != CAPTURE) return false
        val result = pending ?: return true
        val file = capture
        capture = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || (requestCode == PICK && uri == null)) {
            worker.execute { file?.delete() }
            finish()
            return true
        }
        val side = maxSide
        val budget = maxBytes
        worker.execute {
            var copied: File? = null
            try {
                val source = if (requestCode == CAPTURE) {
                    file ?: throw IOException("The camera did not return a photo.")
                } else {
                    scratch.mkdirs()
                    val temporary = File.createTempFile("selected-", ".image", scratch)
                    copied = temporary
                    context.contentResolver.openInputStream(requireNotNull(uri))?.use { input ->
                        temporary.outputStream().use { output -> copyBounded(input, output) }
                    } ?: throw IOException("Could not open the selected photo.")
                    temporary
                }
                if (source.length() !in 1L..MAX_SOURCE_BYTES) throw IOException("Choose a photo smaller than 48 MB.")
                rejectAnimation(source)
                val bitmap = if (Build.VERSION.SDK_INT >= 28) decodeModern(source, side) else decodeLegacy(source, side)
                val prepared = try { encode(bitmap, side, budget) } finally { bitmap.recycle() }
                main.post { if (pending === result) finish(prepared) }
            } catch (error: Exception) {
                main.post { if (pending === result) finish(error = error) }
            } catch (_: OutOfMemoryError) {
                main.post { if (pending === result) finish(error = IOException("This photo is too large to prepare.")) }
            } finally {
                copied?.delete()
                file?.delete()
            }
        }
        return true
    }

    private fun finish(value: Any? = null, error: Exception? = null) {
        val result = pending
        pending = null
        val file = capture
        capture = null
        if (file != null) worker.execute { file.delete() }
        if (error == null) result?.success(value)
        else if (error is SecurityException) {
            result?.error("PHOTO_ACCESS", "Photo or camera access was denied. Check your device settings.", null)
        } else {
            result?.error("PHOTO_INVALID", (error as? IOException)?.message
                ?: "Could not open this photo. Choose a supported still image.", null)
        }
    }

    private fun copyBounded(input: InputStream, output: OutputStream) {
        val buffer = ByteArray(64 * 1024)
        var total = 0L
        while (true) {
            val count = input.read(buffer)
            if (count < 0) return
            total += count
            if (total > MAX_SOURCE_BYTES) throw IOException("Choose a photo smaller than 48 MB.")
            output.write(buffer, 0, count)
        }
    }

    // Some platform decoders treat APNG as a still image, even with animation chunks.
    private fun rejectAnimation(file: File) {
        DataInputStream(file.inputStream().buffered()).use { input ->
            val first = input.readInt()
            val second = input.readInt()
            if (first == 0x89504e47.toInt() && second == 0x0d0a1a0a) {
                var left = file.length() - 8
                while (left >= 12) {
                    val size = input.readInt()
                    val type = input.readInt()
                    if (size < 0 || size.toLong() + 12 > left) throw IOException("This photo is damaged.")
                    if (type == 0x6163544c || type == 0x6663544c || type == 0x66644154) animated()
                    skip(input, size + 4)
                    left -= size.toLong() + 12
                    if (type == 0x49454e44 && left == 0L) return
                }
                throw IOException("This photo is damaged.")
            }
            if (first == 0x52494646 && input.readInt() == 0x57454250) {
                var left = file.length() - 12
                while (left >= 8) {
                    val type = input.readInt()
                    val size = Integer.reverseBytes(input.readInt())
                    if (size < 0 || size.toLong() + 8 + size % 2 > left) throw IOException("This photo is damaged.")
                    if (type == 0x414e494d || type == 0x414e4d46) animated()
                    skip(input, size + size % 2)
                    left -= size.toLong() + 8 + size % 2
                }
                if (left != 0L) throw IOException("This photo is damaged.")
            } else if (second == 0x66747970 && first in 16..1024) {
                for (offset in 8 until first - 3 step 4) {
                    val brand = input.readInt()
                    if (offset != 12 && (brand == 0x61766973 || brand == 0x6d736631 ||
                                brand == 0x68657663 || brand == 0x68657678)) animated()
                }
            }
        }
    }

    private fun skip(input: DataInputStream, bytes: Int) {
        if (input.skipBytes(bytes) != bytes) throw IOException("This photo is damaged.")
    }

    private fun animated(): Nothing = throw IOException("Choose a still photo. Animated images aren’t supported.")

    private fun checkDimensions(width: Int, height: Int, mime: String?) {
        if (width < 1 || height < 1 || width.toLong() * height > MAX_SOURCE_PIXELS) {
            throw IOException("This photo is too large or damaged.")
        }
        if (mime !in stillFormats) throw IOException("Choose a supported still photo.")
    }

    @RequiresApi(28)
    private fun decodeModern(source: File, side: Int): Bitmap =
        ImageDecoder.decodeBitmap(ImageDecoder.createSource(source)) { decoder, info, _ ->
            if (info.isAnimated) animated()
            val (width, height) = info.size.run { width to height }
            checkDimensions(width, height, info.mimeType)
            val ratio = minOf(1.0, side.toDouble() / max(width, height))
            decoder.setTargetSize(max(1, (width * ratio).roundToInt()), max(1, (height * ratio).roundToInt()))
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB))
        }

    private fun decodeLegacy(source: File, side: Int): Bitmap {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(source.path, options)
        checkDimensions(options.outWidth, options.outHeight, options.outMimeType)
        options.inJustDecodeBounds = false
        options.inSampleSize = 1
        val longest = max(options.outWidth, options.outHeight)
        while (longest / (2 * options.inSampleSize) >= side) options.inSampleSize *= 2
        val bitmap = BitmapFactory.decodeFile(source.path, options) ?: throw IOException("Could not decode this photo.")
        val transform = Matrix()
        val exif = runCatching { ExifInterface(source) }.getOrNull()
        if (exif?.isFlipped == true) transform.postScale(-1f, 1f)
        if (exif != null) transform.postRotate(exif.rotationDegrees.toFloat())
        val ratio = minOf(1f, side.toFloat() / max(bitmap.width, bitmap.height))
        transform.postScale(ratio, ratio)
        val rotated = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, transform, true)
        if (rotated !== bitmap) bitmap.recycle()
        return rotated
    }

    private fun encode(photo: Bitmap, side: Int, budget: Int): Map<String, Any> {
        for (resolution in listOf(side, minOf(1280, side), minOf(1024, side)).distinct()) {
            val ratio = minOf(1.0, resolution.toDouble() / max(photo.width, photo.height))
            val width = max(1, (photo.width * ratio).roundToInt())
            val height = max(1, (photo.height * ratio).roundToInt())
            val bitmap = Bitmap.createScaledBitmap(photo, width, height, true)
            try {
                @Suppress("DEPRECATION")
                val webp = if (Build.VERSION.SDK_INT >= 30) Bitmap.CompressFormat.WEBP_LOSSY else Bitmap.CompressFormat.WEBP
                val choices = if (bitmap.hasAlpha()) listOf(
                    Triple(Bitmap.CompressFormat.PNG, 100, "image/png"),
                    Triple(webp, 90, "image/webp"), Triple(webp, 80, "image/webp"),
                ) else listOf(92, 85, 75).map { Triple(Bitmap.CompressFormat.JPEG, it, "image/jpeg") }
                for ((format, quality, mime) in choices) {
                    val output = BoundedOutput(budget)
                    if (bitmap.compress(format, quality, output) && !output.overflow && output.size() > 0) {
                        return mapOf("bytes" to output.toByteArray(), "mime" to mime, "width" to width, "height" to height)
                    }
                }
            } finally {
                if (bitmap !== photo) bitmap.recycle()
            }
        }
        throw IOException("This photo could not be reduced to 2 MB. Choose another photo.")
    }

    private class BoundedOutput(private val limit: Int) : ByteArrayOutputStream() {
        var overflow = false
            private set

        override fun write(value: Int) {
            if (!overflow && count < limit) super.write(value) else overflow = true
        }

        override fun write(bytes: ByteArray, offset: Int, length: Int) {
            if (!overflow && length <= limit - count) super.write(bytes, offset, length) else overflow = true
        }
    }
}
