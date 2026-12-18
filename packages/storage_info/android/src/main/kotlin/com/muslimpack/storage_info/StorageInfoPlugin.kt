package com.muslimpack.storage_info

import android.os.Build
import android.os.Environment
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * Serves the storage method channel from every Flutter engine (including the
 * background engine created by android_alarm_manager_plus and workmanager),
 * where activity-level channels from MainActivity are not registered.
 */
class StorageInfoPlugin : FlutterPlugin, MethodCallHandler {
    private lateinit var channel: MethodChannel

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "com.muslimpack.muslim_pack/storage")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "getSdkInt" -> result.success(Build.VERSION.SDK_INT)
            "getPublicRootPath" -> {
                @Suppress("DEPRECATION")
                val path = Environment.getExternalStorageDirectory().absolutePath
                result.success(path)
            }
            else -> result.notImplemented()
        }
    }
}
