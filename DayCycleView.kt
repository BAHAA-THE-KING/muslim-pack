import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Slider
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.unit.dp
import kotlin.math.PI
import kotlin.math.sin

@Composable
fun DayCycleView(
    progress: Int,
    modifier: Modifier = Modifier
) {
    val clamped = progress.coerceIn(0, 99)
    val t = clamped / 99f

    val stops = listOf(0f, 0.33f, 0.66f, 0.85f, 1f)
    val skyTopColors = listOf(
        Color(0xFF4A90E2), // Morning
        Color(0xFF1E88E5), // Afternoon
        Color(0xFF2C1E4A), // Evening
        Color(0xFF090D1A), // Night
        Color(0xFF4A90E2)  // Wrap to Morning
    )
    val skyBottomColors = listOf(
        Color(0xFFFFB787),
        Color(0xFF81D4FA),
        Color(0xFFFF7043),
        Color(0xFF1A2342),
        Color(0xFFFFB787)
    )
    val backHillColors = listOf(
        Color(0xFF5C8D76),
        Color(0xFF4CAF50),
        Color(0xFF4A354F),
        Color(0xFF162038),
        Color(0xFF5C8D76)
    )
    val frontHillColors = listOf(
        Color(0xFF2E5A44),
        Color(0xFF2E7D32),
        Color(0xFF281B30),
        Color(0xFF0D1324),
        Color(0xFF2E5A44)
    )

    Canvas(
        modifier = modifier.clip(RoundedCornerShape(16.dp))
    ) {
        val w = size.width
        val h = size.height

        val currentTop = sampleColor(skyTopColors, stops, t)
        val currentBottom = sampleColor(skyBottomColors, stops, t)

        // 1. Sky Gradient
        drawRect(
            brush = Brush.verticalGradient(
                colors = listOf(currentTop, currentBottom)
            )
        )

        // Night visibility factor (70..99)
        val nightAlpha = when {
            clamped < 70 -> 0f
            clamped < 78 -> (clamped - 70) / 8f
            clamped > 94 -> (99 - clamped) / 5f
            else -> 1f
        }

        // 2. Stars at Night
        if (nightAlpha > 0f) {
            val starCoords = listOf(
                Offset(0.12f, 0.14f),
                Offset(0.25f, 0.24f),
                Offset(0.38f, 0.10f),
                Offset(0.52f, 0.20f),
                Offset(0.68f, 0.12f),
                Offset(0.84f, 0.22f),
                Offset(0.18f, 0.36f),
                Offset(0.76f, 0.34f)
            )
            starCoords.forEachIndexed { index, pos ->
                val twinkle = 0.6f + 0.4f * sin((clamped * 0.5) + index).toFloat()
                drawCircle(
                    color = Color.White.copy(alpha = nightAlpha * 0.85f),
                    radius = (if (index % 2 == 0) 2.2.dp.toPx() else 1.5.dp.toPx()) * twinkle,
                    center = Offset(pos.x * w, pos.y * h)
                )
            }
        }

        // 3. Shooting Meteors (middle of the night: progress 80..94)
        if (clamped in 80..94) {
            drawMeteor(
                localProgress = (clamped - 80) / 10f,
                start = Offset(w * 0.78f, h * 0.08f),
                end = Offset(w * 0.32f, h * 0.42f)
            )
            drawMeteor(
                localProgress = (clamped - 84) / 10f,
                start = Offset(w * 0.92f, h * 0.16f),
                end = Offset(w * 0.48f, h * 0.48f)
            )
        }

        // 4. Sun Arc (progress 0..74)
        if (clamped <= 74) {
            val sunNorm = clamped / 74f
            val sunX = w * (0.12f + sunNorm * 0.76f)
            val sunY = h * (0.68f - sin(sunNorm * PI).toFloat() * 0.50f)

            drawCircle(
                color = Color(0xFFFFEB3B).copy(alpha = 0.25f),
                radius = 34.dp.toPx(),
                center = Offset(sunX, sunY)
            )
            drawCircle(
                color = Color(0xFFFFD54F),
                radius = 20.dp.toPx(),
                center = Offset(sunX, sunY)
            )
        }

        // 5. Crescent Moon Arc (progress 70..99)
        if (clamped >= 70) {
            val moonNorm = (clamped - 70) / 29f
            val moonX = w * (0.18f + moonNorm * 0.64f)
            val moonY = h * (0.62f - sin(moonNorm * PI).toFloat() * 0.44f)

            drawCircle(
                color = Color(0xFFF4F6F0),
                radius = 17.dp.toPx(),
                center = Offset(moonX, moonY)
            )
            drawCircle(
                color = currentTop,
                radius = 14.dp.toPx(),
                center = Offset(moonX + 6.dp.toPx(), moonY - 4.dp.toPx())
            )
        }

        // 6. Flat Drifting Clouds
        val cloudAlpha = (1f - nightAlpha * 0.75f).coerceIn(0.2f, 1f) * 0.85f
        val cloudColor = Color.White.copy(alpha = cloudAlpha)
        val cloudShift1 = ((t * w * 0.6f) % (w + 120f)) - 60f
        val cloudShift2 = (((t * w * 0.4f) + w * 0.5f) % (w + 120f)) - 60f
        drawFlatCloud(Offset(cloudShift1, h * 0.22f), 1.0f, cloudColor)
        drawFlatCloud(Offset(cloudShift2, h * 0.33f), 0.75f, cloudColor)

        // 7. Back 2D Flat Hill Layer
        val backHillPath = Path().apply {
            moveTo(0f, h)
            lineTo(0f, h * 0.66f)
            quadraticTo(w * 0.28f, h * 0.52f, w * 0.58f, h * 0.65f)
            quadraticTo(w * 0.82f, h * 0.75f, w, h * 0.60f)
            lineTo(w, h)
            close()
        }
        drawPath(backHillPath, color = sampleColor(backHillColors, stops, t))

        // 8. Front 2D Flat Hill Layer
        val frontHillPath = Path().apply {
            moveTo(0f, h)
            lineTo(0f, h * 0.76f)
            quadraticTo(w * 0.35f, h * 0.84f, w * 0.68f, h * 0.70f)
            quadraticTo(w * 0.88f, h * 0.63f, w, h * 0.74f)
            lineTo(w, h)
            close()
        }
        drawPath(frontHillPath, color = sampleColor(frontHillColors, stops, t))
    }
}

private fun sampleColor(colors: List<Color>, stops: List<Float>, u: Float): Color {
    for (i in 0 until stops.size - 1) {
        if (u in stops[i]..stops[i + 1]) {
            val localT = (u - stops[i]) / (stops[i + 1] - stops[i])
            return lerp(colors[i], colors[i + 1], localT)
        }
    }
    return colors.first()
}

private fun DrawScope.drawMeteor(
    localProgress: Float,
    start: Offset,
    end: Offset
) {
    if (localProgress !in 0f..1f) return

    val head = Offset(
        x = start.x + (end.x - start.x) * localProgress,
        y = start.y + (end.y - start.y) * localProgress
    )
    val tailT = (localProgress - 0.28f).coerceIn(0f, 1f)
    val tail = Offset(
        x = start.x + (end.x - start.x) * tailT,
        y = start.y + (end.y - start.y) * tailT
    )
    val opacity = sin(localProgress * PI).toFloat().coerceIn(0f, 1f)

    drawLine(
        brush = Brush.linearGradient(
            colors = listOf(
                Color.White.copy(alpha = 0f),
                Color(0xFF80DEEA).copy(alpha = opacity * 0.9f),
                Color.White.copy(alpha = opacity)
            ),
            start = tail,
            end = head
        ),
        start = tail,
        end = head,
        strokeWidth = 2.5.dp.toPx(),
        cap = StrokeCap.Round
    )
    drawCircle(
        color = Color.White.copy(alpha = opacity),
        radius = 2.4.dp.toPx(),
        center = head
    )
}

private fun DrawScope.drawFlatCloud(pos: Offset, scale: Float, color: Color) {
    val w = 64.dp.toPx() * scale
    val h = 18.dp.toPx() * scale
    drawRoundRect(
        color = color,
        topLeft = Offset(pos.x - w / 2f, pos.y - h / 2f),
        size = Size(w, h),
        cornerRadius = CornerRadius(9.dp.toPx() * scale)
    )
    drawCircle(
        color = color,
        radius = 12.dp.toPx() * scale,
        center = Offset(pos.x - 10.dp.toPx() * scale, pos.y - 7.dp.toPx() * scale)
    )
    drawCircle(
        color = color,
        radius = 10.dp.toPx() * scale,
        center = Offset(pos.x + 8.dp.toPx() * scale, pos.y - 5.dp.toPx() * scale)
    )
}
