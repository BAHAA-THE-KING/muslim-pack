package com.muslimpack.muslim_pack

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import java.util.Calendar
import kotlin.math.PI
import kotlin.math.max
import kotlin.math.sin

/**
 * Android Canvas port of [DayCycleView].
 *
 * The home widget cannot host Flutter or Compose, so the same 0–99 clock
 * scene is painted into a bitmap and shown through RemoteViews.
 */
object PrayerWidgetSceneRenderer {
    private val stops = floatArrayOf(0f, 0.33f, 0.66f, 0.85f, 1f)
    private val skyTop = intArrayOf(
        c("#4A90E2"), c("#1E88E5"), c("#2C1E4A"), c("#090D1A"), c("#4A90E2"),
    )
    private val skyBottom = intArrayOf(
        c("#FFB787"), c("#81D4FA"), c("#FF7043"), c("#1A2342"), c("#FFB787"),
    )
    private val backHill = intArrayOf(
        c("#5C8D76"), c("#4CAF50"), c("#4A354F"), c("#162038"), c("#5C8D76"),
    )
    private val frontHill = intArrayOf(
        c("#2E5A44"), c("#2E7D32"), c("#281B30"), c("#0D1324"), c("#2E5A44"),
    )
    private val starCoords = arrayOf(
        floatArrayOf(0.12f, 0.14f),
        floatArrayOf(0.25f, 0.24f),
        floatArrayOf(0.38f, 0.10f),
        floatArrayOf(0.52f, 0.20f),
        floatArrayOf(0.68f, 0.12f),
        floatArrayOf(0.84f, 0.22f),
        floatArrayOf(0.18f, 0.36f),
        floatArrayOf(0.76f, 0.34f),
    )

    /** `00:00:00` -> 0, `23:59:59` -> 99. */
    fun progressNow(now: Calendar = Calendar.getInstance()): Int {
        val seconds = now.get(Calendar.HOUR_OF_DAY) * 3600 +
            now.get(Calendar.MINUTE) * 60 +
            now.get(Calendar.SECOND)
        return ((seconds * 100) / 86400).coerceIn(0, 99)
    }

    fun render(width: Int, height: Int, density: Float, progress: Int = progressNow()): Bitmap {
        val w = max(1, width)
        val h = max(1, height)
        val scale = density.coerceAtLeast(1f)
        val clamped = progress.coerceIn(0, 99)
        val t = clamped / 99f
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val wf = w.toFloat()
        val hf = h.toFloat()

        val top = sampleColor(skyTop, t)
        val bottom = sampleColor(skyBottom, t)
        val skyPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(0f, 0f, 0f, hf, top, bottom, Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, wf, hf, skyPaint)

        val nightAlpha = when {
            clamped < 70 -> 0f
            clamped < 78 -> (clamped - 70) / 8f
            clamped > 94 -> (99 - clamped) / 5f
            else -> 1f
        }

        if (nightAlpha > 0f) {
            val starPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb((nightAlpha * 0.85f * 255).toInt().coerceIn(0, 255), 255, 255, 255)
            }
            starCoords.forEachIndexed { index, pos ->
                val twinkle = 0.6f + 0.4f * sin((clamped * 0.5) + index).toFloat()
                val radius = (if (index % 2 == 0) 2.2f else 1.5f) * scale * twinkle
                canvas.drawCircle(pos[0] * wf, pos[1] * hf, radius, starPaint)
            }
        }

        if (clamped in 80..94) {
            drawMeteor(
                canvas,
                (clamped - 80) / 10f,
                wf * 0.78f,
                hf * 0.08f,
                wf * 0.32f,
                hf * 0.42f,
                scale,
            )
            drawMeteor(
                canvas,
                (clamped - 84) / 10f,
                wf * 0.92f,
                hf * 0.16f,
                wf * 0.48f,
                hf * 0.48f,
                scale,
            )
        }

        if (clamped <= 74) {
            val sunNorm = clamped / 74f
            val sunX = wf * (0.12f + sunNorm * 0.76f)
            val sunY = hf * (0.68f - sin(sunNorm * PI).toFloat() * 0.50f)
            canvas.drawCircle(
                sunX,
                sunY,
                34f * scale,
                Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(64, 255, 235, 59) },
            )
            canvas.drawCircle(
                sunX,
                sunY,
                20f * scale,
                Paint(Paint.ANTI_ALIAS_FLAG).apply { color = c("#FFD54F") },
            )
        }

        if (clamped >= 70) {
            val moonNorm = (clamped - 70) / 29f
            val moonX = wf * (0.18f + moonNorm * 0.64f)
            val moonY = hf * (0.62f - sin(moonNorm * PI).toFloat() * 0.44f)
            canvas.drawCircle(
                moonX,
                moonY,
                17f * scale,
                Paint(Paint.ANTI_ALIAS_FLAG).apply { color = c("#F4F6F0") },
            )
            canvas.drawCircle(
                moonX + 6f * scale,
                moonY - 4f * scale,
                14f * scale,
                Paint(Paint.ANTI_ALIAS_FLAG).apply { color = top },
            )
        }

        val cloudAlpha = (1f - nightAlpha * 0.75f).coerceIn(0.2f, 1f) * 0.85f
        val cloudColor = Color.argb((cloudAlpha * 255).toInt().coerceIn(0, 255), 255, 255, 255)
        val cloudSpan = wf + 120f * scale
        val cloudShift1 = ((t * wf * 0.6f) % cloudSpan) - 60f * scale
        val cloudShift2 = (((t * wf * 0.4f) + wf * 0.5f) % cloudSpan) - 60f * scale
        drawFlatCloud(canvas, cloudShift1, hf * 0.22f, 1.0f, cloudColor, scale)
        drawFlatCloud(canvas, cloudShift2, hf * 0.33f, 0.75f, cloudColor, scale)

        val backPath = Path().apply {
            moveTo(0f, hf)
            lineTo(0f, hf * 0.66f)
            quadTo(wf * 0.28f, hf * 0.52f, wf * 0.58f, hf * 0.65f)
            quadTo(wf * 0.82f, hf * 0.75f, wf, hf * 0.60f)
            lineTo(wf, hf)
            close()
        }
        canvas.drawPath(backPath, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = sampleColor(backHill, t) })

        val frontPath = Path().apply {
            moveTo(0f, hf)
            lineTo(0f, hf * 0.76f)
            quadTo(wf * 0.35f, hf * 0.84f, wf * 0.68f, hf * 0.70f)
            quadTo(wf * 0.88f, hf * 0.63f, wf, hf * 0.74f)
            lineTo(wf, hf)
            close()
        }
        canvas.drawPath(frontPath, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = sampleColor(frontHill, t) })

        // White widget text needs a dark scrim on every time of day.
        canvas.drawRect(
            0f,
            0f,
            wf,
            hf,
            Paint().apply { color = Color.argb(96, 0, 0, 0) },
        )
        return bmp
    }

    private fun drawMeteor(
        canvas: Canvas,
        localProgress: Float,
        startX: Float,
        startY: Float,
        endX: Float,
        endY: Float,
        scale: Float,
    ) {
        if (localProgress < 0f || localProgress > 1f) return
        val headX = startX + (endX - startX) * localProgress
        val headY = startY + (endY - startY) * localProgress
        val tailT = (localProgress - 0.28f).coerceIn(0f, 1f)
        val tailX = startX + (endX - startX) * tailT
        val tailY = startY + (endY - startY) * tailT
        val opacity = sin(localProgress * PI).toFloat().coerceIn(0f, 1f)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            strokeWidth = 2.5f * scale
            strokeCap = Paint.Cap.ROUND
            shader = LinearGradient(
                tailX,
                tailY,
                headX,
                headY,
                intArrayOf(
                    Color.argb(0, 255, 255, 255),
                    Color.argb((opacity * 0.9f * 255).toInt().coerceIn(0, 255), 128, 222, 234),
                    Color.argb((opacity * 255).toInt().coerceIn(0, 255), 255, 255, 255),
                ),
                floatArrayOf(0f, 0.55f, 1f),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawLine(tailX, tailY, headX, headY, paint)
        canvas.drawCircle(
            headX,
            headY,
            2.4f * scale,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb((opacity * 255).toInt().coerceIn(0, 255), 255, 255, 255)
            },
        )
    }

    private fun drawFlatCloud(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        scale: Float,
        color: Int,
        density: Float,
    ) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
        val w = 64f * scale * density
        val h = 18f * scale * density
        canvas.drawRoundRect(
            RectF(cx - w / 2f, cy - h / 2f, cx + w / 2f, cy + h / 2f),
            9f * scale * density,
            9f * scale * density,
            paint,
        )
        canvas.drawCircle(cx - 10f * scale * density, cy - 7f * scale * density, 12f * scale * density, paint)
        canvas.drawCircle(cx + 8f * scale * density, cy - 5f * scale * density, 10f * scale * density, paint)
    }

    private fun sampleColor(colors: IntArray, u: Float): Int {
        for (i in 0 until stops.size - 1) {
            if (u >= stops[i] && u <= stops[i + 1]) {
                val localT = (u - stops[i]) / (stops[i + 1] - stops[i])
                return lerpColor(colors[i], colors[i + 1], localT)
            }
        }
        return colors.first()
    }

    private fun lerpColor(a: Int, b: Int, t: Float): Int {
        val u = t.coerceIn(0f, 1f)
        val aa = Color.alpha(a)
        val ar = Color.red(a)
        val ag = Color.green(a)
        val ab = Color.blue(a)
        return Color.argb(
            (aa + (Color.alpha(b) - aa) * u).toInt(),
            (ar + (Color.red(b) - ar) * u).toInt(),
            (ag + (Color.green(b) - ag) * u).toInt(),
            (ab + (Color.blue(b) - ab) * u).toInt(),
        )
    }

    private fun c(hex: String): Int = Color.parseColor(hex)
}
