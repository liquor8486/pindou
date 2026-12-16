package com.liquor8486.pindou

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import androidx.core.content.FileProvider
import java.io.File

class MainActivity : FlutterActivity() {
    private val updateChannel = "com.liquor8486.pindou/update_installer"
    private val permissionRequestCode = 8472
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updateChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestInstallPermission" -> requestInstallPermission(result)
                    "installApk" -> installApk(call.argument<String>("path"), result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun canInstallPackages(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O || packageManager.canRequestPackageInstalls()

    private fun requestInstallPermission(result: MethodChannel.Result) {
        if (canInstallPackages()) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.error("permission_in_progress", "安装权限请求正在进行。", null)
            return
        }
        pendingPermissionResult = result
        try {
            startActivityForResult(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                    data = Uri.parse("package:$packageName")
                },
                permissionRequestCode,
            )
        } catch (error: Exception) {
            pendingPermissionResult = null
            result.error("settings_unavailable", error.message, null)
        }
    }

    private fun installApk(path: String?, result: MethodChannel.Result) {
        if (!canInstallPackages()) {
            result.error("install_permission_denied", "尚未允许安装未知应用。", null)
            return
        }
        if (path.isNullOrBlank()) {
            result.error("missing_apk", "APK 路径为空。", null)
            return
        }
        val apk = File(path)
        if (!apk.isFile) {
            result.error("apk_missing", "找不到已校验的 APK 文件。", null)
            return
        }
        try {
            val contentUri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                apk,
            )
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(contentUri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(installIntent)
            result.success(null)
        } catch (error: Exception) {
            result.error("installer_unavailable", error.message, null)
        }
    }

    @Deprecated("Deprecated in Android, retained for returning from the settings page")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == permissionRequestCode) {
            val pending = pendingPermissionResult ?: return
            pendingPermissionResult = null
            pending.success(canInstallPackages())
        }
    }
}
