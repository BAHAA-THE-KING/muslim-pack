package com.muslimpack.muslim_pack

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.os.SystemClock
import android.util.TypedValue
import android.widget.RemoteViews
import org.json.JSONObject
import kotlin.math.max
import kotlin.math.min

/**
 * Home-screen card mirroring the Today screen: five prayer times, the
 * current/next prayer highlighted, and logged/missed status per card.
 *
 * The payload is written by Dart through MainActivity into private
 * SharedPreferences, then this provider re-renders on a minute tick so the
 * countdown/progress moves. When hero-scene animation is enabled (and the
 * selected style is not the static minimal gradient), the background bitmap is
 * redrawn with a time-based phase to reflect movement.
 */
class PrayerWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            render(context, appWidgetManager, id)
        }
        scheduleTick(context)
        super.onUpdate(context, appWidgetManager, appWidgetIds)
    }

    override fun onEnabled(context: Context) {
        scheduleTick(context)
        super.onEnabled(context)
    }

    override fun onDisabled(context: Context) {
        cancelTick(context)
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
            views.setImageViewResource(R.id.widget_scene, R.drawable.widget_card_background)
            views.setTextViewText(R.id.widget_title, context.getString(R.string.prayer_widget_title))
            views.setTextViewText(R.id.widget_countdown, "افتح التطبيق لتحديث المواقيت")
            views.setProgressBar(R.id.widget_progress, 1000, 0, false)
            for (i in 0 until 5) {
                views.setTextViewText(rowName(i), "--")
                views.setTextViewText(rowTime(i), "--:--")
                views.setTextViewText(rowStatus(i), "")
                views.setInt(rowCard(i), "setBackgroundResource", R.drawable.widget_prayer_card)
            }
            manager.updateAppWidget(appWidgetId, views)
            return
        }

        val sceneStyle = snapshot.optString(KEY_SCENE_STYLE, "retro_pixel")
        val sceneAnimated = snapshot.optBoolean(KEY_SCENE_ANIMATED, true)
        val timespan = snapshot.optString(KEY_TIMESPAN, "night")
        val timespanProgress = snapshot.optDouble(KEY_TIMESPAN_PROGRESS, 0.0).toFloat()

        val options = manager.getAppWidgetOptions(appWidgetId)
        val widthDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH) ?: 320
        val heightDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT) ?: 140
        val density = context.resources.displayMetrics.density
        val bitmapWidth = max(480, (widthDp * density).toInt())
        val bitmapHeight = max(220, (heightDp * density).toInt())
        val scene = PrayerWidgetSceneRenderer.render(
            width = bitmapWidth,
            height = bitmapHeight,
            styleKey = sceneStyle,
            animated = sceneAnimated,
            timespanKey = timespan,
            progress = timespanProgress,
            nowMillis = System.currentTimeMillis(),
        )
        views.setImageViewBitmap(R.id.widget_scene, scene)

        val nextIndex = snapshot.optInt(KEY_NEXT_INDEX, -1)
        val prayers = snapshot.optJSONArray(KEY_PRAYERS)
        for (i in 0 until 5) {
            val item = prayers?.optJSONObject(i)
            val name = item?.optString("name", "") ?: ""
            val time = item?.optString("time", "") ?: "--:--"
            val status = item?.optInt("status", 0) ?: 0
            val isNext = i == nextIndex

            views.setTextViewText(rowName(i), name.ifEmpty { "--" })
            views.setTextViewText(rowTime(i), time)
            views.setTextViewText(rowStatus(i), statusLabel(status))
            views.setTextColor(rowStatus(i), statusColor(status))
            views.setInt(
                rowCard(i),
                "setBackgroundResource",
                if (isNext) R.drawable.widget_prayer_card_next else R.drawable.widget_prayer_card,
            )
            // Emphasize the active/next card (animated feel comes from the moving
            // scene + countdown/progress; RemoteViews cannot animate text size).
            views.setTextViewTextSize(rowName(i), TypedValue.COMPLEX_UNIT_SP, if (isNext) 13f else 12f)
            views.setTextViewTextSize(rowTime(i), TypedValue.COMPLEX_UNIT_SP, if (isNext) 11f else 10f)
        }

        val modeLabel = snapshot.optString(KEY_MODE_LABEL, "الصلاة القادمة")
        val nextName = snapshot.optString(KEY_NEXT_NAME, "")
        val start = snapshot.optLong(KEY_NEXT_START, 0L)
        val end = snapshot.optLong(KEY_NEXT_END, 0L)
        val now = System.currentTimeMillis()

        views.setTextViewText(R.id.widget_title, "مواقيت الصلاة")

        if (nextIndex in 0..4 && end > start) {
            val remainingMinutes = max(0L, (end - now + 59_999L) / 60_000L).toInt()
            val span = max(1L, end - start)
            val progress = min(1000, max(0, ((now - start) * 1000 / span).toInt()))
            val namePart = if (nextName.isEmpty()) "" else " $nextName"
            views.setTextViewText(
                R.id.widget_countdown,
                "$modeLabel$namePart · ${toArabicDigits(remainingMinutes)} د",
            )
            views.setProgressBar(R.id.widget_progress, 1000, progress, false)
        } else if (nextIndex in 0..4 && end > 0L && now >= end) {
            val namePart = if (nextName.isEmpty()) "" else " $nextName"
            views.setTextViewText(R.id.widget_countdown, "$modeLabel$namePart الآن")
            views.setProgressBar(R.id.widget_progress, 1000, 1000, false)
        } else {
            val namePart = if (nextName.isEmpty()) "" else " $nextName"
            views.setTextViewText(R.id.widget_countdown, "$modeLabel$namePart")
            views.setProgressBar(R.id.widget_progress, 1000, 0, false)
        }

        manager.updateAppWidget(appWidgetId, views)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle,
    ) {
        render(context, appWidgetManager, appWidgetId)
        scheduleTick(context)
    }

    private fun rowCard(i: Int) = when (i) {
        0 -> R.id.widget_card_0
        1 -> R.id.widget_card_1
        2 -> R.id.widget_card_2
        3 -> R.id.widget_card_3
        else -> R.id.widget_card_4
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
        private const val KEY_SCENE_STYLE = "sceneStyle"
        private const val KEY_SCENE_ANIMATED = "sceneAnimated"
        private const val KEY_TIMESPAN = "timespan"
        private const val KEY_TIMESPAN_PROGRESS = "timespanProgress"

        private const val STATUS_UPCOMING = 0
        private const val STATUS_ACTIVE = 1
        private const val STATUS_DONE = 2
        private const val STATUS_MISSED = 3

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
            for (id in ids) {
                PrayerWidgetProvider().render(context, manager, id)
            }
            scheduleTick(context)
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

        private fun currentSnapshot(context: Context): JSONObject? {
            val raw = context
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(KEY_SNAPSHOT, null) ?: return null
            return runCatching { JSONObject(raw) }.getOrNull()
        }

        private fun tickIntervalMillis(context: Context): Long {
            val snapshot = currentSnapshot(context) ?: return 60_000L
            val style = snapshot.optString(KEY_SCENE_STYLE, "retro_pixel")
            val animated = snapshot.optBoolean(KEY_SCENE_ANIMATED, true)
            // RemoteViews cannot run Flutter's AnimationController. We redraw the
            // same scene math with a phase derived from wall-clock (4500ms period,
            // identical to the app). Animated styles tick more often so movement is
            // visible; minimal gradient is static and only needs the minute tick.
            return if (animated && style != "minimal_gradient") 8_000L else 60_000L
        }

        fun scheduleTick(context: Context) {
            val interval = tickIntervalMillis(context)
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pending = refreshIntent(context)
            val triggerAt = SystemClock.elapsedRealtime() + interval
            // Exact/inexact based on platform; this is a visual refresh, not a prayer alarm.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarm.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME, triggerAt, pending)
            } else {
                alarm.set(AlarmManager.ELAPSED_REALTIME, triggerAt, pending)
            }
        }

        fun cancelTick(context: Context) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarm.cancel(refreshIntent(context))
        }
    }
}
