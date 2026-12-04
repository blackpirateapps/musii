package com.blackpirateapps.musii

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.io.File
import kotlin.concurrent.thread

class UpdateApkProvider : FileProvider()

internal class AppUpdatePlugin : FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler,
    PluginRegistry.ActivityResultListener {
    private lateinit var channel: MethodChannel
    private var binding: ActivityPluginBinding? = null
    private var permissionResult: MethodChannel.Result? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "musii/app_update")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        this.binding = binding
        binding.addActivityResultListener(this)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() {
        binding?.removeActivityResultListener(this)
        binding = null
    }

    override fun onDetachedFromActivity() {
        onDetachedFromActivityForConfigChanges()
        permissionResult?.success(false)
        permissionResult = null
    }

    @Suppress("DEPRECATION")
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val host = binding?.activity
        if (host == null) {
            result.error("no_activity", "Open Musii to continue the update.", null)
            return
        }
        when (call.method) {
            "getInstalledApp" -> {
                val info = host.packageManager.getPackageInfo(host.packageName, 0)
                result.success(
                    mapOf(
                        "version" to info.versionName,
                        "buildNumber" to PackageInfoCompat.getLongVersionCode(info),
                        "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
                    ),
                )
            }
            "openInstallPermissionSettings" -> openInstallPermissionSettings(host, result)
            "openInstaller" -> openInstaller(
                host,
                call.argument<String>("path"),
                call.argument<String>("version"),
                result,
            )
            else -> result.notImplemented()
        }
    }

    private fun canInstall(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            context.packageManager.canRequestPackageInstalls()

    @Suppress("DEPRECATION")
    private fun openInstallPermissionSettings(host: Activity, result: MethodChannel.Result) {
        if (canInstall(host)) {
            result.success(true)
            return
        }
        if (permissionResult != null) {
            result.error("settings_open", "The install permission screen is already open.", null)
            return
        }
        permissionResult = result
        val intent = Intent(
            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
            Uri.fromParts("package", host.packageName, null),
        )
        try {
            host.startActivityForResult(intent, INSTALL_PERMISSION_REQUEST)
        } catch (_: Exception) {
            permissionResult = null
            result.error("settings_failed", "Could not open Android install settings.", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != INSTALL_PERMISSION_REQUEST) return false
        val result = permissionResult ?: return false
        permissionResult = null
        result.success(binding?.activity?.let(::canInstall) == true)
        return true
    }

    private fun openInstaller(
        host: Activity,
        path: String?,
        version: String?,
        result: MethodChannel.Result,
    ) {
        if (!canInstall(host)) {
            result.success(false)
            return
        }
        val app = host.applicationContext
        thread(name = "musii-apk-verification") {
            val apk = runCatching { validateApk(app, path, version) }.getOrNull()
            host.runOnUiThread {
                val activity = binding?.activity
                when {
                    activity == null ->
                        result.error("no_activity", "Open Musii to continue the update.", null)
                    apk == null ->
                        result.error("invalid_apk", "This APK is not a newer build of Musii.", null)
                    !apk.isFile ->
                        result.error("missing_apk", "The download was cleared. Download it again.", null)
                    !canInstall(activity) -> result.success(false)
                    else -> launchInstaller(activity, apk, result)
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun validateApk(app: Context, path: String?, version: String?): File? {
        if (path == null || version == null) return null
        val apk = File(path).canonicalFile
        val updateDirectory = File(app.cacheDir, "app-updates").canonicalFile
        if (apk.parentFile != updateDirectory || !APK_NAME.matches(apk.name)) return null
        if (!apk.isFile) return apk

        val manager = app.packageManager
        val candidate = manager.getPackageArchiveInfo(apk.path, 0) ?: return null
        val installed = manager.getPackageInfo(app.packageName, 0)
        if (candidate.packageName != app.packageName || candidate.versionName != version ||
            PackageInfoCompat.getLongVersionCode(candidate) <=
                PackageInfoCompat.getLongVersionCode(installed)
        ) {
            return null
        }
        return apk
    }

    private fun launchInstaller(host: Activity, apk: File, result: MethodChannel.Result) {
        try {
            val uri = FileProvider.getUriForFile(host, "${host.packageName}.updates", apk)
            val intent = Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            host.startActivity(intent)
            result.success(true)
        } catch (_: Exception) {
            result.error("installer_failed", "Could not open the Android installer.", null)
        }
    }

    private companion object {
        const val INSTALL_PERMISSION_REQUEST = 0x4D55
        val APK_NAME = Regex("[0-9]+\\.apk")
    }
}
