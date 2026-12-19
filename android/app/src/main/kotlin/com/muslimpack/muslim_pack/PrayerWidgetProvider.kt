package com.muslimpack.muslim_pack

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RectF
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.FileProvider
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.min

/**
 * Home-screen card mirroring the Today screen: five prayer times, the
 * current/next prayer highlighted, and logged/missed status per card.
 *
 * The payload is written by Dart through MainActivity into private
 * SharedPreferences, then this provider re-renders on a short tick so the
 * countdown and day-cycle scene keep moving with local clock time.
 *
 * The background is a full-size PNG of the 0-99 day cycle, shared as a
 * FileProvider URI so the launcher does not receive a large bitmap binder.
 */
class PrayerWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            safeRender(context, appWidgetManager, id)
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
        val action = intent.action
        val widgetAction = action == ACTION_REFRESH ||
            action == AppWidgetManager.ACTION_APPWIDGET_UPDATE ||
            action == AppWidgetManager.ACTION_APPWIDGET_OPTIONS_CHANGED ||
            action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            action == "android.intent.action.QUICKBOOT_POWERON" ||
            action == "com.htc.intent.action.QUICKBOOT_POWERON"
        if (!widgetAction) {
            super.onReceive(context, intent)
            return
        }
        val pending = goAsync()
        val app = context.applicationContext
        worker.execute {
            try {
                super.onReceive(app, intent)
                when (action) {
                    ACTION_REFRESH,
                    Intent.ACTION_BOOT_COMPLETED,
                    Intent.ACTION_MY_PACKAGE_REPLACED,
                    "android.intent.action.QUICKBOOT_POWERON",
                    "com.htc.intent.action.QUICKBOOT_POWERON",
                    -> refreshAll(app)
                }
            } finally {
                pending.finish()
            }
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle,
    ) {
        safeRender(context, appWidgetManager, appWidgetId)
        scheduleTick(context)
    }

    private fun safeRender(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
    ) {
        runCatching { render(context, manager, appWidgetId) }
            .onFailure { renderFallback(context, manager, appWidgetId) }
    }

    private fun render(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_prayer_times)
        views.setOnClickPendingIntent(R.id.widget_root, openTodayIntent(context))

        val snapshot = readSnapshot(context)
        bindContent(context, views, snapshot)
        runCatching { bindScene(context, manager, appWidgetId, views, snapshot) }
            .onFailure { bindSceneFallback(views) }

        manager.updateAppWidget(appWidgetId, views)
    }

    /** Text, countdown and the five prayer cards. */
    private fun bindContent(
        context: Context,
        views: RemoteViews,
        snapshot: JSONObject?,
    ) {
        if (snapshot == null) {
            views.setTextViewText(R.id.widget_title, context.getString(R.string.prayer_widget_title))
            views.setTextViewText(R.id.widget_countdown, "افتح التطبيق لتحديث المواقيت")
            views.setProgressBar(R.id.widget_progress, 1000, 0, false)
            for (i in 0 until 5) {
                views.setTextViewText(rowName(i), "--")
                views.setTextViewText(rowTime(i), "--:--")
                views.setTextViewText(rowStatus(i), "")
                views.setInt(rowCard(i), "setBackgroundResource", R.drawable.widget_prayer_card)
            }
            return
        }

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
            views.setTextViewTextSize(rowName(i), TypedValue.COMPLEX_UNIT_SP, if (isNext) 13f else 12f)
            views.setTextViewTextSize(rowTime(i), TypedValue.COMPLEX_UNIT_SP, if (isNext) 11f else 10f)
        }

        val modeLabel = snapshot.optString(KEY_MODE_LABEL, "الصلاة القادمة")
        val nextName = snapshot.optString(KEY_NEXT_NAME, "")
        val start = snapshot.optLong(KEY_NEXT_START, 0L)
        val end = snapshot.optLong(KEY_NEXT_END, 0L)
        val now = System.currentTimeMillis()
        val namePart = if (nextName.isEmpty()) "" else " $nextName"

        views.setTextViewText(R.id.widget_title, "مواقيت الصلاة")

        if (nextIndex in 0..4 && end > start) {
            val remainingMinutes = max(0L, (end - now + 59_999L) / 60_000L).toInt()
            val span = max(1L, end - start)
            val progress = min(1000, max(0, ((now - start) * 1000 / span).toInt()))
            views.setTextViewText(
                R.id.widget_countdown,
                "$modeLabel$namePart · ${toArabicDigits(remainingMinutes)} د",
            )
            views.setProgressBar(R.id.widget_progress, 1000, progress, false)
        } else if (nextIndex in 0..4 && end > 0L && now >= end) {
            views.setTextViewText(R.id.widget_countdown, "$modeLabel$namePart الآن")
            views.setProgressBar(R.id.widget_progress, 1000, 1000, false)
        } else {
            views.setTextViewText(R.id.widget_countdown, "$modeLabel$namePart")
            views.setProgressBar(R.id.widget_progress, 1000, 0, false)
        }
    }

    /** Paint the saved hero scene and point the ViewFlipper at those files. */
    private fun bindScene(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        views: RemoteViews,
        snapshot: JSONObject?,
    ) {
        val size = sceneBitmapSize(context, manager, appWidgetId)
        val density = context.resources.displayMetrics.density
        val radius = 16f * density

        val style = snapshot?.optString("sceneStyle", "day_cycle")
            ?.takeIf { it.isNotEmpty() } ?: "day_cycle"
        val animated = snapshot?.optBoolean("sceneAnimated", true) ?: true
        val timespan = snapshot?.optString("timespan", "night")
            ?.takeIf { it.isNotEmpty() } ?: "night"
        val timespanProgress = (snapshot?.optDouble("timespanProgress", 0.0) ?: 0.0)
            .toFloat()
            .coerceIn(0f, 1f)
        val usesDayCycle = style == "day_cycle"
        val animating = animated && style != "minimal_gradient"
        val loopFrames = when {
            !animating -> 1
            usesDayCycle -> FRAME_COUNT
            else -> LEGACY_FRAME_COUNT
        }
        val flipInterval = when {
            !animating -> 3_600_000
            usesDayCycle -> FLIP_INTERVAL_MS
            else -> LEGACY_FLIP_INTERVAL_MS
        }

        val generation = System.currentTimeMillis()
        val wallSec = ((generation / 1000L) % 86_400L).toFloat()
        val dir = File(context.cacheDir, "widget_scene").apply { mkdirs() }
        val progress = PrayerWidgetSceneRenderer.progressNow()

        for (i in 0 until FRAME_COUNT) {
            val viewId = frameId(i)
            if (i >= loopFrames) {
                views.setViewVisibility(viewId, View.GONE)
                continue
            }
            val rendered = if (usesDayCycle) {
                val loopPhase = if (animating) i / FRAME_COUNT.toFloat() else 0f
                PrayerWidgetSceneRenderer.render(
                    width = size.widthPx,
                    height = size.heightPx,
                    density = density,
                    progress = progress,
                    elapsedSec = if (animating) {
                        wallSec + loopPhase * PrayerWidgetSceneRenderer.LOOP_SECONDS
                    } else {
                        0f
                    },
                    loopPhase = if (animating) loopPhase else null,
                )
            } else {
                val phaseMillis = if (animating) {
                    i * LegacyPrayerWidgetSceneRenderer.PHASE_PERIOD_MS / LEGACY_FRAME_COUNT
                } else {
                    0L
                }
                LegacyPrayerWidgetSceneRenderer.render(
                    width = size.widthPx,
                    height = size.heightPx,
                    styleKey = style,
                    animated = animating,
                    timespanKey = timespan,
                    progress = timespanProgress,
                    nowMillis = phaseMillis,
                )
            }
            val rounded = roundScene(rendered, radius.coerceAtLeast(8f))
            val file = File(dir, "w${appWidgetId}_${generation}_$i.png")
            file.outputStream().use { out ->
                rounded.compress(Bitmap.CompressFormat.PNG, 100, out)
            }
            rounded.recycle()
            val uri = FileProvider.getUriForFile(context, fileAuthority(context), file)
            grantSceneUri(context, uri)
            views.setViewVisibility(viewId, View.VISIBLE)
            views.setImageViewUri(viewId, uri)
        }
        views.setInt(R.id.widget_scene, "setFlipInterval", flipInterval)
        pruneOldFrames(dir, appWidgetId, generation)
    }

    private fun bindSceneFallback(views: RemoteViews) {
        views.setInt(R.id.widget_scene, "setFlipInterval", 3_600_000)
        for (i in 0 until FRAME_COUNT) {
            val viewId = frameId(i)
            views.setViewVisibility(viewId, if (i == 0) View.VISIBLE else View.GONE)
            views.setImageViewResource(viewId, R.drawable.widget_card_background)
        }
    }

    private data class SceneSize(
        val widthDp: Int,
        val widthPx: Int,
        val heightPx: Int,
    )

    /** Render at the widget's real pixel size so fitXY does not blur the scene. */
    private fun sceneBitmapSize(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
    ): SceneSize {
        val metrics = context.resources.displayMetrics
        val density = metrics.density.coerceAtLeast(1f)
        val options = runCatching { manager.getAppWidgetOptions(appWidgetId) }.getOrNull()
        val minW = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) ?: 0
        val maxW = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH) ?: 0
        val minH = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT) ?: 0
        val maxH = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT) ?: 0
        val widthDp = max(minW, maxW).takeIf { it > 0 } ?: 320
        val heightDp = max(minH, maxH).takeIf { it > 0 } ?: 180
        val width = (widthDp * density).toInt().coerceIn(200, metrics.widthPixels.coerceAtLeast(200))
        val height = (heightDp * density).toInt().coerceIn(120, metrics.heightPixels.coerceAtLeast(120))
        return SceneSize(widthDp = widthDp, widthPx = width, heightPx = height)
    }

    private fun renderFallback(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_prayer_times)
        views.setOnClickPendingIntent(R.id.widget_root, openTodayIntent(context))
        bindContent(context, views, readSnapshot(context))
        bindSceneFallback(views)
        runCatching { manager.updateAppWidget(appWidgetId, views) }
    }

    private fun openTodayIntent(context: Context): PendingIntent {
        val openApp = Intent(context, MainActivity::class.java).apply {
            action = ACTION_OPEN_TODAY
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        return PendingIntent.getActivity(
            context,
            0,
            openApp,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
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

        /**
         * Persist the latest prayer snapshot immediately, then redraw widgets
         * on the background worker so the Flutter UI thread is not blocked.
         */
        fun saveSnapshotAsync(context: Context, json: String) {
            val app = context.applicationContext
            app.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_SNAPSHOT, json)
                .apply()
            worker.execute {
                runCatching { refreshAll(app) }
            }
        }

        /** Last snapshot written by Dart, or null when the app never synced. */
        fun readSnapshot(context: Context): JSONObject? {
            val raw = context
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(KEY_SNAPSHOT, null) ?: return null
            return runCatching { JSONObject(raw) }.getOrNull()
        }

        private const val FRAME_COUNT = 16
        private const val FLIP_INTERVAL_MS = 300
        private const val LEGACY_FRAME_COUNT = 12
        private const val LEGACY_FLIP_INTERVAL_MS = 375
        private val worker = Executors.newSingleThreadExecutor()

        private fun fileAuthority(context: Context) = "${context.packageName}.widgetscene"

        private fun frameId(i: Int) = when (i) {
            0 -> R.id.widget_scene_0
            1 -> R.id.widget_scene_1
            2 -> R.id.widget_scene_2
            3 -> R.id.widget_scene_3
            4 -> R.id.widget_scene_4
            5 -> R.id.widget_scene_5
            6 -> R.id.widget_scene_6
            7 -> R.id.widget_scene_7
            8 -> R.id.widget_scene_8
            9 -> R.id.widget_scene_9
            10 -> R.id.widget_scene_10
            11 -> R.id.widget_scene_11
            12 -> R.id.widget_scene_12
            13 -> R.id.widget_scene_13
            14 -> R.id.widget_scene_14
            else -> R.id.widget_scene_15
        }

        private fun grantSceneUri(context: Context, uri: Uri) {
            val flags = Intent.FLAG_GRANT_READ_URI_PERMISSION
            val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
            val launchers = context.packageManager.queryIntentActivities(
                home,
                PackageManager.MATCH_DEFAULT_ONLY,
            )
            for (info in launchers) {
                runCatching {
                    context.grantUriPermission(info.activityInfo.packageName, uri, flags)
                }
            }
            runCatching { context.grantUriPermission("com.miui.home", uri, flags) }
        }

        private fun pruneOldFrames(dir: File, appWidgetId: Int, keepGeneration: Long) {
            val prefix = "w${appWidgetId}_"
            dir.listFiles()?.forEach { file ->
                val name = file.name
                if (name.startsWith(prefix) && !name.startsWith("w${appWidgetId}_${keepGeneration}_")) {
                    runCatching { file.delete() }
                }
            }
        }

        /** Clip a scene frame to the widget's rounded corners. */
        fun roundScene(source: Bitmap, radiusPx: Float): Bitmap {
            val out = Bitmap.createBitmap(source.width, source.height, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(out)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val rect = RectF(0f, 0f, source.width.toFloat(), source.height.toFloat())
            canvas.drawRoundRect(rect, radiusPx, radiusPx, paint)
            paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
            canvas.drawBitmap(source, 0f, 0f, paint)
            if (source !== out) source.recycle()
            return out
        }

        /** Re-render all installed widgets from the last snapshot. */
        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, PrayerWidgetProvider::class.java),
            )
            if (ids.isEmpty()) return
            val provider = PrayerWidgetProvider()
            for (id in ids) {
                provider.safeRender(context, manager, id)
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

        fun scheduleTick(context: Context) {
            val interval = 60_000L
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pending = refreshIntent(context)
            val triggerAt = SystemClock.elapsedRealtime() + interval
            runCatching {
                when {
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
                        if (alarm.canScheduleExactAlarms()) {
                            alarm.setExactAndAllowWhileIdle(
                                AlarmManager.ELAPSED_REALTIME,
                                triggerAt,
                                pending,
                            )
                        } else {
                            alarm.setAndAllowWhileIdle(
                                AlarmManager.ELAPSED_REALTIME,
                                triggerAt,
                                pending,
                            )
                        }
                    }

                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.M -> {
                        alarm.setExactAndAllowWhileIdle(
                            AlarmManager.ELAPSED_REALTIME,
                            triggerAt,
                            pending,
                        )
                    }

                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT -> {
                        alarm.setExact(AlarmManager.ELAPSED_REALTIME, triggerAt, pending)
                    }

                    else -> {
                        alarm.set(AlarmManager.ELAPSED_REALTIME, triggerAt, pending)
                    }
                }
            }
        }

        fun cancelTick(context: Context) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            runCatching { alarm.cancel(refreshIntent(context)) }
        }
    }
}
