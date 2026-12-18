package com.muslimpack.muslim_pack

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Pixel-faithful port of the app's hero scene painters for Android RemoteViews.
 *
 * Flutter drives animation with an AnimationController(duration: 4500ms) that
 * repeats and exposes `value` in [0,1). We mirror that by deriving the same
 * phase from wall-clock time so the widget animates without a Flutter engine.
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
        val foreground: Int,
        val scrim: Int,
    )

    private const val PHASE_PERIOD_MS = 4500L

    fun phaseFor(nowMillis: Long, animated: Boolean): Float {
        if (!animated) return 0f
        return ((nowMillis % PHASE_PERIOD_MS).toFloat() / PHASE_PERIOD_MS.toFloat())
    }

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
        val phase = phaseFor(nowMillis, animated && style != Style.MINIMAL_GRADIENT)

        drawSky(canvas, w.toFloat(), h.toFloat(), palette)

        when (style) {
            Style.MINIMAL_GRADIENT -> Unit
            Style.RETRO_PIXEL -> drawRetroPixel(canvas, w.toFloat(), h.toFloat(), span, p, phase, palette)
            Style.SMOOTH_VECTOR -> drawSmoothVector(canvas, w.toFloat(), h.toFloat(), span, p, phase, palette)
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

    private fun isNight(span: Span): Boolean =
        span == Span.PRE_DAWN || span == Span.NIGHT || span == Span.LATE_NIGHT

    // Palette values ported from hero_scene_palettes.dart.
    private fun paletteFor(span: Span): Palette = when (span) {
        Span.PRE_DAWN -> Palette(
            intArrayOf(c("#0B1026"), c("#16213E"), c("#1E3A5F")),
            c("#FDE68A"), c("#E2E8F0"), c("#334155"), Color.WHITE, c("#060913"),
            c("#FBBF24"), Color.WHITE, argb(0.30f, 0, 0, 0),
        )

        Span.SUNRISE -> Palette(
            intArrayOf(c("#FDE68A"), c("#F59E0B"), c("#FB7185")),
            c("#FFF7ED"), c("#E2E8F0"), argb(0.65f, 255, 255, 255), Color.WHITE,
            c("#7C2D12"), c("#FDE68A"), c("#3B1F0B"), argb(0.26f, 255, 255, 255),
        )

        Span.MORNING_DUHA -> Palette(
            intArrayOf(c("#BAE6FD"), c("#7DD3FC"), c("#FDE68A")),
            c("#FFFBEB"), c("#E2E8F0"), argb(0.80f, 255, 255, 255), Color.WHITE,
            c("#0E7490"), c("#FDE68A"), c("#0C4A6E"), argb(0.24f, 255, 255, 255),
        )

        Span.MIDDAY -> Palette(
            intArrayOf(c("#38BDF8"), c("#0EA5E9"), c("#E0F2FE")),
            c("#FFFBEB"), c("#E2E8F0"), argb(0.90f, 255, 255, 255), Color.WHITE,
            c("#075985"), c("#FDE68A"), c("#082F49"), argb(0.20f, 255, 255, 255),
        )

        Span.AFTERNOON -> Palette(
            intArrayOf(c("#FCD34D"), c("#F59E0B"), c("#B45309")),
            c("#FFF7ED"), c("#E2E8F0"), argb(0.55f, 255, 255, 255), Color.WHITE,
            c("#78350F"), c("#FDE68A"), c("#431407"), argb(0.24f, 255, 255, 255),
        )

        Span.SUNSET -> Palette(
            intArrayOf(c("#FB7185"), c("#7C3AED"), c("#1E1B4B")),
            c("#FDBA74"), c("#E2E8F0"), argb(0.45f, 255, 255, 255), Color.WHITE,
            c("#1E1B4B"), c("#FBBF24"), Color.WHITE, argb(0.28f, 0, 0, 0),
        )

        Span.NIGHT -> Palette(
            intArrayOf(c("#1E1B4B"), c("#0F172A"), c("#020617")),
            c("#FDE68A"), c("#E2E8F0"), c("#1F2937"), Color.WHITE, c("#020617"),
            c("#FBBF24"), Color.WHITE, argb(0.30f, 0, 0, 0),
        )

        Span.LATE_NIGHT -> Palette(
            intArrayOf(c("#020617"), c("#0F172A"), c("#111827")),
            c("#FDE68A"), c("#CBD5E1"), c("#1F2937"), Color.WHITE, c("#000000"),
            c("#F59E0B"), Color.WHITE, argb(0.34f, 0, 0, 0),
        )
    }

    private fun drawSky(canvas: Canvas, w: Float, h: Float, palette: Palette) {
        val paint = Paint().apply {
            shader = LinearGradient(0f, 0f, 0f, h, palette.sky, null, Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, w, h, paint)
    }

    private fun drawScrim(canvas: Canvas, w: Float, h: Float, scrim: Int) {
        val top = withAlphaFactor(scrim, 0.55f)
        val paint = Paint().apply {
            shader = LinearGradient(
                0f, 0f, 0f, h,
                intArrayOf(top, scrim),
                null,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRect(0f, 0f, w, h, paint)
    }

    // ---------------------------------------------------------------------
    // Retro pixel scene (port of retro_pixel_scene_painter.dart)
    // ---------------------------------------------------------------------

    private fun drawRetroPixel(
        canvas: Canvas,
        w: Float,
        h: Float,
        span: Span,
        progress: Float,
        phase: Float,
        palette: Palette,
    ) {
        val cols = 72
        val rows = 40
        val cellW = w / cols
        val cellH = h / rows
        val quant = floor(phase * 24f).toInt()
        val night = isNight(span)

        fun px(x: Double, y: Double, pw: Double, ph: Double, color: Int) {
            val left = floor((x * cellW).toDouble()).toFloat()
            val top = floor((y * cellH).toDouble()).toFloat()
            val right = ceilToDouble(((x + pw) * cellW).toFloat()).toFloat()
            val bottom = ceilToDouble(((y + ph) * cellH).toFloat()).toFloat()
            val paint = Paint().apply {
                this.color = color
                isAntiAlias = false
                style = Paint.Style.FILL
            }
            canvas.drawRect(left, top, right, bottom, paint)
        }

        // Sky gradient already drawn.

        // Chunky dithering bands.
        val dither = withAlpha(palette.sky[0], 0.06f)
        var y = 0
        while (y < (rows * 0.6).toInt()) {
            var x = 0
            while (x < cols) {
                if ((x + y + quant) % 4 == 0) {
                    px(x.toDouble(), y.toDouble(), 1.0, 1.0, dither)
                }
                x += 2
            }
            y += 2
        }

        // Celestial body along a stepped arc.
        val bodyX = (4.0 + progress * (cols - 12))
        val bodyY = (22.0 - sin(progress * PI).toFloat() * 15.0)
        if (night) {
            drawPixelMoon(::px, bodyX, bodyY, quant, palette)
        } else {
            drawPixelSun(::px, bodyX, bodyY, quant, palette)
        }

        // Stars.
        if (night) {
            for (i in 0 until 22) {
                val sx = ((i * 37) % 70) + 1.0
                val sy = ((i * 13) % 18) + 1.0
                val bright = (quant + i * 5) % 4 == 0
                px(sx, sy, 1.0, 1.0, withAlpha(palette.star, if (bright) 0.95f else 0.45f))
                if (bright && i % 3 == 0) {
                    val dim = withAlpha(palette.star, 0.55f)
                    px(sx - 1, sy, 1.0, 1.0, dim)
                    px(sx + 1, sy, 1.0, 1.0, dim)
                    px(sx, sy - 1, 1.0, 1.0, dim)
                    px(sx, sy + 1, 1.0, 1.0, dim)
                }
            }
        }

        // Drifting pixel clouds.
        if (!night) {
            for (i in 0 until 3) {
                val drift = ((quant * 0.8f) + i * 26f) % 96f
                val cx = drift - 14f
                val cy = 4.0 + i * 3.0
                px(cx.toDouble(), cy + 1.0, 10.0, 2.0, palette.cloud)
                px(cx + 2.0, cy, 12.0, 2.0, palette.cloud)
                px(cx + 4.0, cy + 2.0, 8.0, 1.0, withAlpha(palette.cloud, 0.75f))
            }
        }

        // Gliding pixel birds.
        if (span == Span.SUNRISE || span == Span.AFTERNOON) {
            for (i in 0 until 2) {
                val bx = 16.0 + i * 14 + (quant % 3)
                val by = 8.0 + i * 2
                val bird = withAlpha(palette.silhouette, 0.9f)
                px(bx, by + 1.0, 1.0, 1.0, bird)
                px(bx + 1.0, by, 1.0, 1.0, bird)
                px(bx + 2.0, by + 1.0, 1.0, 1.0, bird)
            }
        }

        // Shooting star on late nights.
        if (span == Span.LATE_NIGHT) {
            val cycle = quant % 24
            if (cycle in 17..20) {
                val offset = (cycle - 17).toDouble()
                for (i in 0 until 4) {
                    px(
                        52.0 + i + offset,
                        4.0 + i,
                        1.0,
                        1.0,
                        withAlpha(palette.star, 0.9f - i * 0.15f),
                    )
                }
            }
        }

        drawPixelMosque(::px, quant, span, palette)
    }

    private fun drawPixelSun(
        px: (Double, Double, Double, Double, Int) -> Unit,
        cx: Double,
        cy: Double,
        quant: Int,
        palette: Palette,
    ) {
        val radius = 3
        for (yy in -radius..radius) {
            for (xx in -radius..radius) {
                if (xx * xx + yy * yy <= radius * radius + 1) {
                    px(cx + xx, cy + yy, 1.0, 1.0, palette.sun)
                }
            }
        }
        val ray = withAlpha(palette.sun, 0.85f)
        val long = quant % 2 == 0
        val extent = if (long) 5 else 4
        for (i in 1..extent) {
            px(cx + i, cy, 1.0, 1.0, ray)
            px(cx - i, cy, 1.0, 1.0, ray)
            px(cx, cy + i, 1.0, 1.0, ray)
            px(cx, cy - i, 1.0, 1.0, ray)
        }
        if (long) {
            px(cx + 3, cy + 3, 1.0, 1.0, ray)
            px(cx - 3, cy + 3, 1.0, 1.0, ray)
            px(cx + 3, cy - 3, 1.0, 1.0, ray)
            px(cx - 3, cy - 3, 1.0, 1.0, ray)
        }
    }

    private fun drawPixelMoon(
        px: (Double, Double, Double, Double, Int) -> Unit,
        cx: Double,
        cy: Double,
        quant: Int,
        palette: Palette,
    ) {
        val radius = 3
        for (yy in -radius..radius) {
            for (xx in -radius..radius) {
                if (xx * xx + yy * yy <= radius * radius + 1) {
                    px(cx + xx, cy + yy, 1.0, 1.0, palette.moon)
                }
            }
        }
        // Bite out the crescent with the top sky colour.
        for (yy in -radius..radius) {
            for (xx in -radius..radius) {
                val dx = xx - 1.6
                if (dx * dx + yy * yy <= (radius - 1.2) * (radius - 1.2)) {
                    px(cx + xx, cy + yy, 1.0, 1.0, palette.sky[0])
                }
            }
        }
        if (quant % 3 == 0) {
            px(cx + 4, cy - 2, 1.0, 1.0, palette.star)
            px(cx + 5, cy - 2, 1.0, 1.0, withAlpha(palette.star, 0.6f))
        }
    }

    private fun drawPixelMosque(
        px: (Double, Double, Double, Double, Int) -> Unit,
        quant: Int,
        span: Span,
        palette: Palette,
    ) {
        val silhouette = palette.silhouette
        // Horizon ground.
        px(0.0, 33.0, 72.0, 7.0, silhouette)
        // Main prayer hall.
        px(25.0, 34.0, 22.0, 6.0, silhouette)
        // Central dome.
        px(31.0, 32.0, 10.0, 2.0, silhouette)
        px(33.0, 31.0, 6.0, 1.0, silhouette)
        px(35.0, 30.0, 2.0, 1.0, silhouette)
        // Crescent finial.
        px(35.5, 29.0, 1.0, 1.0, palette.window)
        px(36.5, 28.0, 1.0, 1.0, palette.window)
        // Twin minarets.
        for (x in doubleArrayOf(21.0, 49.0)) {
            px(x, 27.0, 2.0, 13.0, silhouette)
            px(x + 0.5, 26.0, 1.0, 1.0, silhouette)
            px(x + 0.5, 25.0, 1.0, 1.0, silhouette)
            px(x + 0.5, 24.0, 1.0, 1.0, palette.window)
        }
        // Side low hills.
        px(2.0, 35.0, 18.0, 5.0, withAlpha(silhouette, 0.9f))
        px(52.0, 35.0, 18.0, 5.0, withAlpha(silhouette, 0.9f))

        val showWindows = span == Span.SUNSET || span == Span.NIGHT ||
            span == Span.LATE_NIGHT || span == Span.PRE_DAWN
        if (showWindows) {
            for (i in 0 until 5) {
                val flicker = (quant + i * 3) % 6 == 0
                val color = withAlpha(palette.window, if (flicker) 1f else 0.65f)
                px(27.0 + i * 4, 36.0, 1.0, 2.0, color)
                if (i % 2 == 0) {
                    px(27.0 + i * 4, 39.0, 1.0, 1.0, withAlpha(color, 0.5f))
                }
            }
            // Dome lantern.
            px(35.5, 33.0, 1.0, 1.0, palette.window)
        }
    }

    // ---------------------------------------------------------------------
    // Smooth vector scene (port of smooth_vector_scene_painter.dart)
    // ---------------------------------------------------------------------

    private fun drawSmoothVector(
        canvas: Canvas,
        w: Float,
        h: Float,
        span: Span,
        progress: Float,
        phase: Float,
        palette: Palette,
    ) {
        val night = isNight(span)
        val bodyCenterX = w * (0.12f + progress * 0.76f)
        val bodyCenterY = h * (0.52f - sin(progress * PI).toFloat() * 0.38f)
        val bodyColor = if (night) palette.moon else palette.sun

        // Soft radial halo.
        val haloPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                bodyCenterX, bodyCenterY, 74f,
                intArrayOf(withAlpha(bodyColor, 0.45f), withAlpha(bodyColor, 0.0f)),
                floatArrayOf(0f, 1f),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawCircle(bodyCenterX, bodyCenterY, 74f, haloPaint)

        if (night) {
            drawSmoothMoon(canvas, bodyCenterX, bodyCenterY, palette)
            drawSmoothStars(canvas, w, h, phase, palette)
        } else {
            drawSmoothSun(canvas, bodyCenterX, bodyCenterY, bodyColor, phase)
        }

        drawSmoothClouds(canvas, w, h, phase, night, palette)
        drawSmoothHills(canvas, w, h, palette)
        drawSmoothMosque(canvas, w, h, span, phase, palette)
    }

    private fun drawSmoothSun(canvas: Canvas, cx: Float, cy: Float, color: Int, phase: Float) {
        val rayPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = withAlpha(color, 0.55f)
            strokeWidth = 2.2f
            strokeCap = Paint.Cap.ROUND
            style = Paint.Style.STROKE
        }
        for (i in 0 until 8) {
            val angle = (i * PI / 4.0 + phase * PI * 0.4).toFloat()
            val startX = cx + cos(angle) * 28f
            val startY = cy + sin(angle) * 28f
            val endX = cx + cos(angle) * 38f
            val endY = cy + sin(angle) * 38f
            canvas.drawLine(startX, startY, endX, endY, rayPaint)
        }
        canvas.drawCircle(cx, cy, 19f, Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color })
        canvas.drawCircle(
            cx, cy, 19f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 2f
                this.color = withAlpha(Color.WHITE, 0.35f)
            },
        )
    }

    private fun drawSmoothMoon(canvas: Canvas, cx: Float, cy: Float, palette: Palette) {
        val radius = 18f
        val moon = Path().apply { addOval(RectF(cx - radius, cy - radius, cx + radius, cy + radius), Path.Direction.CW) }
        val biteCx = cx + radius * 0.62f
        val biteCy = cy - radius * 0.18f
        val biteR = radius * 0.92f
        val bite = Path().apply { addOval(RectF(biteCx - biteR, biteCy - biteR, biteCx + biteR, biteCy + biteR), Path.Direction.CW) }
        val crescent = Path()
        crescent.op(moon, bite, Path.Op.DIFFERENCE)
        canvas.drawPath(crescent, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.moon })
        canvas.drawCircle(
            cx - radius * 0.35f,
            cy - radius * 0.25f,
            3f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = withAlpha(palette.star, 0.9f) },
        )
    }

    private fun drawSmoothStars(canvas: Canvas, w: Float, h: Float, phase: Float, palette: Palette) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        for (i in 0 until 20) {
            val x = ((i * 37) % 97) / 97f * w
            val y = ((i * 23) % 55) / 100f * h
            val twinkle = 0.35f + 0.55f * (0.5f + 0.5f * sin(phase * PI.toFloat() * 2f + i * 0.9f))
            paint.color = withAlpha(palette.star, twinkle)
            canvas.drawCircle(x, y, if (i % 4 == 0) 1.7f else 1.0f, paint)
        }
    }

    private fun drawSmoothClouds(
        canvas: Canvas,
        w: Float,
        h: Float,
        phase: Float,
        night: Boolean,
        palette: Palette,
    ) {
        if (night) return
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.cloud }
        for (i in 0 until 3) {
            val drift = (((phase + i * 0.33f) % 1.3f) - 0.15f)
            val cx = w * drift
            val cy = h * (0.16f + i * 0.10f)
            val scale = 0.7f + i * 0.12f
            val rr = RectF(cx - 37f * scale, cy - 10f * scale, cx + 37f * scale, cy + 10f * scale)
            canvas.drawRoundRect(rr, 12f * scale, 12f * scale, paint)
            canvas.drawCircle(cx - 18f * scale, cy, 13f * scale, paint)
            canvas.drawCircle(cx + 20f * scale, cy, 15f * scale, paint)
        }
    }

    private fun drawSmoothHills(canvas: Canvas, w: Float, h: Float, palette: Palette) {
        val far = Path().apply {
            moveTo(0f, h)
            lineTo(0f, h * 0.76f)
            quadTo(w * 0.16f, h * 0.66f, w * 0.34f, h * 0.75f)
            quadTo(w * 0.55f, h * 0.84f, w * 0.74f, h * 0.73f)
            quadTo(w * 0.88f, h * 0.66f, w, h * 0.75f)
            lineTo(w, h)
            close()
        }
        canvas.drawPath(
            far,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = withAlpha(palette.silhouette, 0.45f) },
        )

        val near = Path().apply {
            moveTo(0f, h)
            lineTo(0f, h * 0.85f)
            quadTo(w * 0.22f, h * 0.76f, w * 0.46f, h * 0.85f)
            quadTo(w * 0.70f, h * 0.93f, w, h * 0.81f)
            lineTo(w, h)
            close()
        }
        canvas.drawPath(
            near,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = withAlpha(palette.silhouette, 0.68f) },
        )
    }

    private fun drawSmoothMosque(
        canvas: Canvas,
        w: Float,
        h: Float,
        span: Span,
        phase: Float,
        palette: Palette,
    ) {
        val ink = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.silhouette }
        val baseY = h * 0.86f
        val buildingTop = h * 0.60f
        val left = w * 0.34f
        val right = w * 0.66f

        // Prayer hall.
        val building = Path().apply {
            moveTo(left, baseY)
            lineTo(left, buildingTop)
            lineTo(right, buildingTop)
            lineTo(right, baseY)
            close()
        }
        canvas.drawPath(building, ink)

        // Dome.
        val dome = Path().apply {
            moveTo(w * 0.40f, buildingTop)
            quadTo(w * 0.50f, h * 0.40f, w * 0.60f, buildingTop)
            close()
        }
        canvas.drawPath(dome, ink)

        // Minarets.
        for (x in floatArrayOf(w * 0.295f, w * 0.705f)) {
            val rrect = RectF(x - 5f, h * 0.46f, x + 5f, baseY)
            canvas.drawRoundRect(rrect, 3f, 3f, ink)
            canvas.drawCircle(x, h * 0.46f, 6f, ink)
            canvas.drawLine(
                x, h * 0.415f, x, h * 0.44f,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = palette.window
                    strokeWidth = 2f
                    strokeCap = Paint.Cap.ROUND
                },
            )
        }

        // Crescent finial.
        val finialCx = w * 0.50f
        val finialCy = h * 0.395f
        val moon = Path().apply { addOval(RectF(finialCx - 5f, finialCy - 5f, finialCx + 5f, finialCy + 5f), Path.Direction.CW) }
        val biteCx = finialCx + 2.4f
        val biteCy = finialCy - 0.8f
        val biteR = 4.2f
        val bite = Path().apply { addOval(RectF(biteCx - biteR, biteCy - biteR, biteCx + biteR, biteCy + biteR), Path.Direction.CW) }
        val crescent = Path()
        crescent.op(moon, bite, Path.Op.DIFFERENCE)
        canvas.drawPath(crescent, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.moon })
        canvas.drawLine(
            finialCx, h * 0.37f, finialCx, h * 0.395f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.moon
                strokeWidth = 1.6f
                strokeCap = Paint.Cap.ROUND
            },
        )

        val showWindows = span == Span.SUNSET || span == Span.NIGHT ||
            span == Span.LATE_NIGHT || span == Span.PRE_DAWN
        if (!showWindows) return
        val windowPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        for (i in 0 until 4) {
            val glow = 0.55f + 0.45f * sin(phase * PI.toFloat() * 2f + i)
            windowPaint.color = withAlpha(palette.window, glow)
            val rect = RectF(w * (0.40f + i * 0.05f), h * 0.68f, w * (0.40f + i * 0.05f) + w * 0.025f, h * 0.75f)
            canvas.drawRoundRect(rect, 2f, 2f, windowPaint)
        }
        // Dome lantern.
        canvas.drawCircle(
            w * 0.50f, h * 0.62f, 2.4f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.window },
        )
    }

    // ---------------------------------------------------------------------
    // Helpers
    // ---------------------------------------------------------------------

    private fun c(hex: String): Int = Color.parseColor(hex)

    private fun argb(alpha: Float, r: Int, g: Int, b: Int): Int =
        Color.argb((alpha.coerceIn(0f, 1f) * 255).roundToInt(), r, g, b)

    private fun withAlpha(color: Int, alpha: Float): Int {
        val a = (alpha.coerceIn(0f, 1f) * 255).roundToInt()
        return Color.argb(a, Color.red(color), Color.green(color), Color.blue(color))
    }

    private fun withAlphaFactor(color: Int, factor: Float): Int {
        val a = ((Color.alpha(color) * factor).roundToInt()).coerceIn(0, 255)
        return Color.argb(a, Color.red(color), Color.green(color), Color.blue(color))
    }

    private fun ceilToDouble(v: Float): Double = kotlin.math.ceil(v.toDouble())
}
