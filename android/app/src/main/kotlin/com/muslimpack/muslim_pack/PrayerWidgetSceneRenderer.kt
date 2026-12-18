package com.muslimpack.muslim_pack

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * Draws a small bitmap scene that mirrors the app's hero-card styles.
 *
 * RemoteViews cannot run Flutter animations, so "movement" is represented as a
 * time-based phase: when animation is enabled we pick a frame from the current
 * minute/second and redraw on the widget refresh tick.
 */
object PrayerWidgetSceneRenderer {
    enum class Style { RETRO_PIXEL, SMOOTH_VECTOR, MINIMAL_GRADIENT }
    enum class Span {
        PRE_DAWN, SUNRISE, MORNING_DUHA, MIDDAY, AFTERNOON, SUNSET, NIGHT, LATE_NIGHT
    }

    data class Palette(
        val sky: IntArray,
        val sun: Int,
        val moon: Int,
        val cloud: Int,
        val star: Int,
        val silhouette: Int,
        val window: Int,
        val scrim: Int,
    )

    fun render(
        width: Int,
        height: Int,
        styleKey: String,
        animated: Boolean,
        timespanKey: String,
        progress: Float,
        nowMillis: Long,
    ): Bitmap {
        val w = max(320, width)
        val h = max(160, height)
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val style = parseStyle(styleKey)
        val span = parseSpan(timespanKey)
        val palette = paletteFor(span)
        val p = progress.coerceIn(0f, 1f)
        // A gentle phase that changes over time when animation is enabled.
        val phase = if (animated && style != Style.MINIMAL_GRADIENT) {
            ((nowMillis / 1000L) % 120L).toFloat() / 120f
        } else {
            0.25f
        }

        drawSky(canvas, w.toFloat(), h.toFloat(), palette)

        when (style) {
            Style.MINIMAL_GRADIENT -> {
                // No scene objects, just the gradient like the app's minimal style.
            }

            Style.RETRO_PIXEL -> drawPixelScene(canvas, w, h, palette, span, p, phase, animated)
            Style.SMOOTH_VECTOR -> drawVectorScene(canvas, w, h, palette, span, p, phase, animated)
        }

        drawScrim(canvas, w.toFloat(), h.toFloat(), palette.scrim)
        return bmp
    }

    fun parseStyle(key: String?): Style = when (key) {
        "smooth_vector" -> Style.SMOOTH_VECTOR
        "minimal_gradient" -> Style.MINIMAL_GRADIENT
        else -> Style.RETRO_PIXEL
    }

    fun parseSpan(key: String?): Span = when (key) {
        "sunrise" -> Span.SUNRISE
        "morningDuha" -> Span.MORNING_DUHA
        "midday" -> Span.MIDDAY
        "afternoon" -> Span.AFTERNOON
        "sunset" -> Span.SUNSET
        "night" -> Span.NIGHT
        "lateNight" -> Span.LATE_NIGHT
        else -> Span.PRE_DAWN
    }

    private fun paletteFor(span: Span): Palette = when (span) {
        Span.PRE_DAWN -> Palette(
            intArrayOf(Color.parseColor("#0B1026"), Color.parseColor("#16213E"), Color.parseColor("#1E3A5F")),
            Color.parseColor("#FDE68A"), Color.parseColor("#E2E8F0"),
            Color.parseColor("#334155"), Color.WHITE, Color.parseColor("#060913"),
            Color.parseColor("#FBBF24"), argb(0.30f, 0, 0, 0),
        )

        Span.SUNRISE -> Palette(
            intArrayOf(Color.parseColor("#FDE68A"), Color.parseColor("#F59E0B"), Color.parseColor("#FB7185")),
            Color.parseColor("#FFF7ED"), Color.parseColor("#E2E8F0"),
            argb(0.65f, 255, 255, 255), Color.WHITE, Color.parseColor("#7C2D12"),
            Color.parseColor("#FDE68A"), argb(0.28f, 255, 255, 255),
        )

        Span.MORNING_DUHA -> Palette(
            intArrayOf(Color.parseColor("#BAE6FD"), Color.parseColor("#7DD3FC"), Color.parseColor("#FDE68A")),
            Color.parseColor("#FFFBEB"), Color.parseColor("#E2E8F0"),
            argb(0.80f, 255, 255, 255), Color.WHITE, Color.parseColor("#0E7490"),
            Color.parseColor("#FDE68A"), argb(0.22f, 255, 255, 255),
        )

        Span.MIDDAY -> Palette(
            intArrayOf(Color.parseColor("#38BDF8"), Color.parseColor("#0EA5E9"), Color.parseColor("#E0F2FE")),
            Color.parseColor("#FFFBEB"), Color.parseColor("#E2E8F0"),
            argb(0.90f, 255, 255, 255), Color.WHITE, Color.parseColor("#075985"),
            Color.parseColor("#FDE68A"), argb(0.20f, 255, 255, 255),
        )

        Span.AFTERNOON -> Palette(
            intArrayOf(Color.parseColor("#FCD34D"), Color.parseColor("#F59E0B"), Color.parseColor("#B45309")),
            Color.parseColor("#FFF7ED"), Color.parseColor("#E2E8F0"),
            argb(0.55f, 255, 255, 255), Color.WHITE, Color.parseColor("#78350F"),
            Color.parseColor("#FDE68A"), argb(0.24f, 255, 255, 255),
        )

        Span.SUNSET -> Palette(
            intArrayOf(Color.parseColor("#FB7185"), Color.parseColor("#7C3AED"), Color.parseColor("#1E1B4B")),
            Color.parseColor("#FDBA74"), Color.parseColor("#E2E8F0"),
            argb(0.45f, 255, 255, 255), Color.WHITE, Color.parseColor("#1E1B4B"),
            Color.parseColor("#FBBF24"), argb(0.28f, 0, 0, 0),
        )

        Span.NIGHT -> Palette(
            intArrayOf(Color.parseColor("#1E1B4B"), Color.parseColor("#0F172A"), Color.parseColor("#020617")),
            Color.parseColor("#FDE68A"), Color.parseColor("#E2E8F0"),
            Color.parseColor("#1F2937"), Color.WHITE, Color.parseColor("#020617"),
            Color.parseColor("#FBBF24"), argb(0.30f, 0, 0, 0),
        )

        Span.LATE_NIGHT -> Palette(
            intArrayOf(Color.parseColor("#020617"), Color.parseColor("#0F172A"), Color.parseColor("#111827")),
            Color.parseColor("#FDE68A"), Color.parseColor("#CBD5E1"),
            Color.parseColor("#1F2937"), Color.WHITE, Color.parseColor("#000000"),
            Color.parseColor("#F59E0B"), argb(0.34f, 0, 0, 0),
        )
    }

    private fun drawSky(canvas: Canvas, w: Float, h: Float, palette: Palette) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(0f, 0f, 0f, h, palette.sky, null, Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, w, h, paint)
    }

    private fun drawScrim(canvas: Canvas, w: Float, h: Float, color: Int) {
        val paint = Paint().apply {
            shader = LinearGradient(
                0f, 0f, 0f, h,
                intArrayOf(adjustAlpha(color, 0.55f), color),
                null,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRect(0f, 0f, w, h, paint)
    }

    private fun drawPixelScene(
        canvas: Canvas,
        w: Int,
        h: Int,
        palette: Palette,
        span: Span,
        progress: Float,
        phase: Float,
        animated: Boolean,
    ) {
        val px = max(6f, w / 72f)
        fun snap(v: Float): Float = (kotlin.math.floor(v / px) * px)
        val groundY = snap(h * 0.78f)

        // Stars / clouds
        if (span == Span.NIGHT || span == Span.LATE_NIGHT || span == Span.PRE_DAWN) {
            val starPaint = Paint().apply { color = palette.star }
            val twinkle = if (animated) (0.4f + 0.6f * ((sin(phase * Math.PI * 2).toFloat() + 1f) / 2f)) else 0.8f
            for (i in 0 until 18) {
                val sx = snap((w * ((i * 37 % 100) / 100f)))
                val sy = snap((h * ((i * 19 % 45) / 100f)))
                starPaint.alpha = ((120 + (i * 17 % 120)) * twinkle).toInt().coerceIn(40, 255)
                canvas.drawRect(sx, sy, sx + px, sy + px, starPaint)
            }
            drawPixelMoon(canvas, snap(w * 0.78f), snap(h * 0.16f), px, palette, phase, animated)
        } else {
            drawPixelCloud(canvas, snap(w * (0.08f + phase * 0.18f)), snap(h * 0.18f), px, palette.cloud)
            drawPixelCloud(canvas, snap(w * (0.58f + phase * 0.10f)), snap(h * 0.30f), px, adjustAlpha(palette.cloud, 0.8f))
            drawPixelSun(canvas, w, h, px, palette, span, progress, phase, animated)
        }

        // Ground / silhouette skyline
        val gPaint = Paint().apply { color = palette.silhouette }
        canvas.drawRect(0f, groundY, w.toFloat(), h.toFloat(), gPaint)
        val blockW = px * 4
        var x = 0f
        var i = 0
        while (x < w + blockW) {
            val bh = px * (3 + (i * 5 % 7))
            canvas.drawRect(x, groundY - bh, x + blockW - px, groundY, gPaint)
            // windows
            val win = Paint().apply { color = palette.window }
            if (span == Span.NIGHT || span == Span.LATE_NIGHT || span == Span.SUNSET || span == Span.PRE_DAWN) {
                val wy = groundY - bh + px * 1.5f
                if (wy < groundY - px) canvas.drawRect(x + px, wy, x + px * 2, wy + px, win)
            }
            x += blockW
            i++
        }

        // Mosque dome silhouette
        val domePaint = Paint().apply { color = palette.silhouette }
        val cx = w * 0.52f
        val domeR = px * 5
        canvas.drawRect(cx - domeR, groundY - px * 5, cx + domeR, groundY, domePaint)
        canvas.drawCircle(cx, groundY - px * 5, domeR, domePaint)
        canvas.drawRect(cx - px * 0.5f, groundY - px * 9, cx + px * 0.5f, groundY - px * 6, domePaint)
        canvas.drawCircle(cx, groundY - px * 9.2f, px * 0.8f, domePaint)
    }

    private fun drawPixelSun(
        canvas: Canvas, w: Int, h: Int, px: Float, palette: Palette,
        span: Span, progress: Float, phase: Float, animated: Boolean,
    ) {
        val paint = Paint().apply { color = palette.sun }
        val bob = if (animated) (sin(phase * Math.PI * 2).toFloat() * px * 0.8f) else 0f
        val yBase = when (span) {
            Span.SUNRISE -> h * (0.52f - progress * 0.18f)
            Span.SUNSET -> h * (0.30f + progress * 0.22f)
            Span.MORNING_DUHA -> h * 0.28f
            Span.AFTERNOON -> h * 0.34f
            else -> h * 0.18f
        }
        val x = when (span) {
            Span.SUNRISE -> w * 0.72f
            Span.SUNSET -> w * 0.28f
            Span.AFTERNOON -> w * 0.68f
            else -> w * 0.78f
        }
        val r = px * 2.5f
        canvas.drawRect(x - r, yBase - r + bob, x + r, yBase + r + bob, paint)
    }

    private fun drawPixelMoon(
        canvas: Canvas, x: Float, y: Float, px: Float, palette: Palette, phase: Float, animated: Boolean,
    ) {
        val paint = Paint().apply { color = palette.moon }
        val bob = if (animated) (cos(phase * Math.PI * 2).toFloat() * px * 0.5f) else 0f
        val yy = y + bob
        val r = px * 2
        canvas.drawRect(x - r, yy - r, x + r, yy + r, paint)
        val cut = Paint().apply { color = palette.sky[1] }
        canvas.drawRect(x - r + px, yy - r - px * 0.2f, x + r + px, yy + r - px * 0.2f, cut)
    }

    private fun drawPixelCloud(canvas: Canvas, x: Float, y: Float, px: Float, color: Int) {
        val p = Paint().apply { this.color = color }
        canvas.drawRect(x, y, x + px * 6, y + px * 2, p)
        canvas.drawRect(x + px, y - px, x + px * 3, y, p)
        canvas.drawRect(x + px * 3, y - px * 1.5f, x + px * 5, y, p)
    }

    private fun drawVectorScene(
        canvas: Canvas,
        w: Int,
        h: Int,
        palette: Palette,
        span: Span,
        progress: Float,
        phase: Float,
        animated: Boolean,
    ) {
        val wf = w.toFloat()
        val hf = h.toFloat()
        val bob = if (animated) (sin(phase * Math.PI * 2).toFloat() * hf * 0.015f) else 0f
        val drift = if (animated) (phase * wf * 0.12f) else 0f

        if (span == Span.NIGHT || span == Span.LATE_NIGHT || span == Span.PRE_DAWN) {
            val starPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.star }
            for (i in 0 until 22) {
                val sx = wf * ((i * 37 % 100) / 100f)
                val sy = hf * ((i * 19 % 45) / 100f)
                starPaint.alpha = (90 + (i * 23 % 140))
                canvas.drawCircle(sx, sy, max(1.5f, wf * 0.0035f), starPaint)
            }
            val moonPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.moon }
            val mx = wf * 0.78f
            val my = hf * 0.24f + bob
            canvas.drawCircle(mx, my, hf * 0.11f, moonPaint)
            val cut = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.sky[1] }
            canvas.drawCircle(mx + hf * 0.05f, my - hf * 0.02f, hf * 0.095f, cut)
        } else {
            val cloudPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.cloud }
            drawCloud(canvas, wf * 0.10f + drift, hf * 0.22f + bob, wf * 0.12f, cloudPaint)
            drawCloud(canvas, wf * 0.58f + drift * 0.6f, hf * 0.34f - bob, wf * 0.10f, cloudPaint)

            val sunPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.sun }
            val (sx, sy) = sunPosition(span, progress, wf, hf)
            canvas.drawCircle(sx, sy + bob, hf * 0.11f, sunPaint)
            sunPaint.alpha = 55
            canvas.drawCircle(sx, sy + bob, hf * 0.16f, sunPaint)
        }

        // Hills / ground
        val hillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.silhouette }
        val path = Path().apply {
            moveTo(0f, hf)
            lineTo(0f, hf * 0.78f)
            quadTo(wf * 0.20f, hf * 0.62f, wf * 0.42f, hf * 0.76f)
            quadTo(wf * 0.62f, hf * 0.58f, wf * 0.82f, hf * 0.74f)
            quadTo(wf * 0.92f, hf * 0.80f, wf, hf * 0.72f)
            lineTo(wf, hf)
            close()
        }
        canvas.drawPath(path, hillPaint)

        // Mosque silhouette
        drawMosque(canvas, wf * 0.52f, hf * 0.78f, hf * 0.24f, palette.silhouette, palette.window, span)
    }

    private fun sunPosition(span: Span, progress: Float, w: Float, h: Float): Pair<Float, Float> {
        return when (span) {
            Span.SUNRISE -> Pair(w * 0.74f, h * (0.56f - progress * 0.20f))
            Span.SUNSET -> Pair(w * 0.26f, h * (0.34f + progress * 0.20f))
            Span.MORNING_DUHA -> Pair(w * 0.72f, h * 0.28f)
            Span.AFTERNOON -> Pair(w * 0.64f, h * 0.34f)
            else -> Pair(w * 0.78f, h * 0.20f)
        }
    }

    private fun drawCloud(canvas: Canvas, cx: Float, cy: Float, r: Float, paint: Paint) {
        canvas.drawOval(RectF(cx - r, cy - r * 0.45f, cx + r, cy + r * 0.45f), paint)
        canvas.drawCircle(cx - r * 0.45f, cy - r * 0.10f, r * 0.38f, paint)
        canvas.drawCircle(cx, cy - r * 0.25f, r * 0.45f, paint)
        canvas.drawCircle(cx + r * 0.45f, cy - r * 0.08f, r * 0.34f, paint)
    }

    private fun drawMosque(
        canvas: Canvas,
        cx: Float,
        baseY: Float,
        size: Float,
        color: Int,
        windowColor: Int,
        span: Span,
    ) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
        val bodyW = size * 0.75f
        val bodyH = size * 0.45f
        canvas.drawRect(cx - bodyW / 2, baseY - bodyH, cx + bodyW / 2, baseY, paint)
        canvas.drawCircle(cx, baseY - bodyH, bodyW * 0.32f, paint)
        // minaret
        canvas.drawRect(cx + bodyW * 0.45f, baseY - size * 0.95f, cx + bodyW * 0.62f, baseY, paint)
        canvas.drawCircle(cx + bodyW * 0.535f, baseY - size * 1.0f, size * 0.05f, paint)
        // window glow at night/sunset
        if (span == Span.NIGHT || span == Span.LATE_NIGHT || span == Span.SUNSET || span == Span.PRE_DAWN) {
            val wp = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = windowColor }
            canvas.drawRoundRect(
                RectF(cx - size * 0.07f, baseY - bodyH * 0.55f, cx + size * 0.07f, baseY - bodyH * 0.10f),
                size * 0.04f, size * 0.04f, wp,
            )
        }
    }

    private fun argb(alpha: Float, r: Int, g: Int, b: Int): Int {
        return Color.argb((alpha.coerceIn(0f, 1f) * 255).toInt(), r, g, b)
    }

    private fun adjustAlpha(color: Int, factor: Float): Int {
        val a = ((Color.alpha(color) * factor).toInt()).coerceIn(0, 255)
        return Color.argb(a, Color.red(color), Color.green(color), Color.blue(color))
    }
}
