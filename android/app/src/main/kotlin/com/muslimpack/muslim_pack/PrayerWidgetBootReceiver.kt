package com.muslimpack.muslim_pack

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Restarts the minute refresh and redraws the widget after a reboot/update. */
class PrayerWidgetBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON",
            -> PrayerWidgetProvider.refreshAll(context)
        }
    }
}
