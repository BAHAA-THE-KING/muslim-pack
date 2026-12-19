package com.muslimpack.muslim_pack

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val widgetDataChannel = "com.muslimpack.muslim_pack/widget_data"

    @Volatile
    private var pendingTodayOpen = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (intent?.action == PrayerWidgetProvider.ACTION_OPEN_TODAY) {
            pendingTodayOpen = true
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            widgetDataChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "updatePrayerWidget" -> {
                    val json = call.argument<String>("json")
                    if (json == null) {
                        result.error("NO_JSON", "Missing prayer widget snapshot", null)
                    } else {
                        PrayerWidgetProvider.saveSnapshotAsync(applicationContext, json)
                        result.success(true)
                    }
                }

                "consumeTodayOpen" -> {
                    val shouldOpen = pendingTodayOpen
                    pendingTodayOpen = false
                    result.success(shouldOpen)
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == PrayerWidgetProvider.ACTION_OPEN_TODAY) {
            pendingTodayOpen = true
        }
    }
}
