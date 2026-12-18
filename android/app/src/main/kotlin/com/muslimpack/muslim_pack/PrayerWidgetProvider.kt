package com.muslimpack.muslim_pack

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.SystemClock
import android.widget.RemoteViews
import org.json.JSONObject
import kotlin.math.max
import kotlin.math.min

/**
 * Home-screen card mirroring the Today screen: five prayer times, the
 * current/next prayer highlighted, and logged/missed status per row.
 *
 * The payload is written by Dart through MainActivity into the same private
 * SharedPreferences file, then this provider re-renders every minute so the
 * countdown and progress bar keep moving even when the app is not running.
 */
class PrayerWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        scheduleMinuteRefresh(context)
        for (id in appWidgetIds) {
            render(context, appWidgetManager, id)
        }
        super.onUpdate(context, appWidgetManager, appWidgetIds)
    }

    override fun onEnabled(context: Context) {
        scheduleMinuteRefresh(context)
        super.onEnabled(context)
    }

    override fun onDisabled(context: Context) {
        cancelMinuteRefresh(context)
        super.onDisabled(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_REFRESH,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON",
            -> refreshAll(context)
        }
    }

    private fun render(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_prayer_times)
        val raw = context
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_SNAPSHOT, null)
        val snapshot = raw?.let { runCatching { JSONObject(it) }.getOrNull() }

        val openApp = Intent(context, MainActivity::class.java).apply {
            action = ACTION_OPEN_TODAY
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pending = PendingIntent.getActivity(
            context,
            0,
            openApp,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        views.setOnClickPendingIntent(R.id.widget_root, pending)

        if (snapshot == null) {
            views.setTextViewText(R.id.widget_countdown, "افتح التطبيق لتحديث المواقيت")
            views.setProgressBar(R.id.widget_progress, 100, 0, false)
            for (i in 0 until 5) {
                views.setTextViewText(rowName(i), "--")
                views.setTextViewText(rowTime(i), "--:--")
                views.setTextViewText(rowStatus(i), "")
            }
            manager.updateAppWidget(appWidgetId, views)
            return
        }

        val nextIndex = snapshot.optInt(KEY_NEXT_INDEX, -1)
        val prayers = snapshot.optJSONArray(KEY_PRAYERS)
        for (i in 0 until 5) {
            val item = prayers?.optJSONObject(i)
            val name = item?.optString("name", "") ?: ""
            val time = item?.optString("time", "") ?: "--:--"
            val status = item?.optInt("status", 0) ?: 0

            views.setTextViewText(rowName(i), name.ifEmpty { "--" })
            views.setTextViewText(rowTime(i), time)
            views.setTextViewText(rowStatus(i), statusLabel(status))
            views.setTextColor(rowStatus(i), statusColor(status))
            views.setInt(
                rowId(i),
                "setBackgroundColor",
                if (i == nextIndex) COLOR_NEXT else Color.TRANSPARENT,
            )
        }

        val modeLabel = snapshot.optString(KEY_MODE_LABEL, "الصلاة القادمة")
        val nextName = snapshot.optString(KEY_NEXT_NAME, "")
        val start = snapshot.optLong(KEY_NEXT_START, 0L)
        val end = snapshot.optLong(KEY_NEXT_END, 0L)
        val now = System.currentTimeMillis()

        if (nextIndex in 0..4 && end > now) {
            val remainingMinutes = max(0L, (end - now + 59_999L) / 60_000L).toInt()
            val span = max(1L, end - start)
            val progress = min(
                100,
                max(0, ((now - start) * 100 / span).toInt()),
            )
            val namePart = if (nextName.isEmpty()) "" else " · $nextName"
            views.setTextViewText(
                R.id.widget_countdown,
                "$modeLabel$namePart · باقي ${toArabicDigits(remainingMinutes)} د",
            )
            views.setProgressBar(R.id.widget_progress, 100, progress, false)
        } else if (nextIndex in 0..4) {
            views.setTextViewText(R.id.widget_countdown, "$modeLabel: $nextName الآن")
            views.setProgressBar(R.id.widget_progress, 100, 100, false)
        } else {
            views.setTextViewText(R.id.widget_countdown, "لا توجد صلاة قادمة اليوم")
            views.setProgressBar(R.id.widget_progress, 100, 0, false)
        }

        manager.updateAppWidget(appWidgetId, views)
    }

    private fun rowId(i: Int) = when (i) {
        0 -> R.id.widget_row_0
        1 -> R.id.widget_row_1
        2 -> R.id.widget_row_2
        3 -> R.id.widget_row_3
        else -> R.id.widget_row_4
    }

    private fun rowName(i: Int) = when (i) {
        0 -> R.id.widget_name_0
        1 -> R.id.widget_name_1
        2 -> R.id.widget_name_2
        3 -> R.id.widget_name_3
        else -> R.id.widget_name_4
    }

    private fun rowTime(i: Int) = when (i) {
        0 -> R.id.widget_time_0
        1 -> R.id.widget_time_1
        2 -> R.id.widget_time_2
        3 -> R.id.widget_time_3
        else -> R.id.widget_time_4
    }

    private fun rowStatus(i: Int) = when (i) {
        0 -> R.id.widget_status_0
        1 -> R.id.widget_status_1
        2 -> R.id.widget_status_2
        3 -> R.id.widget_status_3
        else -> R.id.widget_status_4
    }

    private fun statusLabel(status: Int) = when (status) {
        STATUS_DONE -> "أُديت"
        STATUS_MISSED -> "فائتة"
        STATUS_ACTIVE -> "الآن"
        else -> "متبقية"
    }

    private fun statusColor(status: Int) = when (status) {
        STATUS_DONE -> Color.parseColor("#66BB6A")
        STATUS_MISSED -> Color.parseColor("#FF8A80")
        STATUS_ACTIVE -> Color.parseColor("#FFD54F")
        else -> Color.parseColor("#E0E0E0")
    }

    private fun toArabicDigits(value: Int): String {
        val western = "0123456789"
        val arabic = "٠١٢٣٤٥٦٧٨٩"
        return value.toString().map { ch ->
            val index = western.indexOf(ch)
            if (index >= 0) arabic[index] else ch
        }.joinToString("")
    }

    companion object {
        const val ACTION_REFRESH = "com.muslimpack.muslim_pack.WIDGET_REFRESH"
        const val ACTION_OPEN_TODAY = "com.muslimpack.muslim_pack.OPEN_TODAY"

        private const val PREFS = "prayer_widget"
        private const val KEY_SNAPSHOT = "snapshot"
        private const val KEY_PRAYERS = "prayers"
        private const val KEY_NEXT_INDEX = "nextIndex"
        private const val KEY_MODE_LABEL = "modeLabel"
        private const val KEY_NEXT_NAME = "nextName"
        private const val KEY_NEXT_START = "nextStartMillis"
        private const val KEY_NEXT_END = "nextEndMillis"

        private const val STATUS_UPCOMING = 0
        private const val STATUS_ACTIVE = 1
        private const val STATUS_DONE = 2
        private const val STATUS_MISSED = 3

        private val COLOR_NEXT = Color.argb(56, 255, 255, 255)

        /** Called from Dart via the widget-data MethodChannel. */
        fun saveSnapshot(context: Context, json: String) {
            context
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_SNAPSHOT, json)
                .apply()
            refreshAll(context)
        }

        /** Re-render all installed widgets from the last snapshot. */
        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, PrayerWidgetProvider::class.java),
            )
            if (ids.isEmpty()) return
            scheduleMinuteRefresh(context)
            for (id in ids) {
                PrayerWidgetProvider().render(context, manager, id)
            }
        }

        private fun refreshIntent(context: Context): PendingIntent {
            val intent = Intent(context, PrayerWidgetProvider::class.java).apply {
                action = ACTION_REFRESH
            }
            return PendingIntent.getBroadcast(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        fun scheduleMinuteRefresh(context: Context) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarm.setRepeating(
                AlarmManager.ELAPSED_REALTIME,
                SystemClock.elapsedRealtime() + 60_000L,
                60_000L,
                refreshIntent(context),
            )
        }

        fun cancelMinuteRefresh(context: Context) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarm.cancel(refreshIntent(context))
        }
    }
}
