import androidx.compose.animation.core.*
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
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
    val step = ((progress % 100) + 100) % 100 // Safe 0..99
    val t = step / 100f // 0.00 to 0.99; 1.00 == 0.00 seamlessly

    val stops = listOf(0f, 0.30f, 0.62f, 0.84f, 1f)
    val skyTopColors = listOf(
        Color(0xFF4A90E2), // Morning (0)
        Color(0xFF1E88E5), // Afternoon (30)
        Color(0xFF2C1E4A), // Evening (62)
        Color(0xFF090D1A), // Night (84)
        Color(0xFF4A90E2)  // Wraps to Morning (100 -> 0)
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

        // Night visibility factor (0 at step 68 and 0 at step 100/0)
        val nightAlpha = when {
            step < 68 -> 0f
            step < 76 -> (step - 68) / 8f
            step > 92 -> (100 - step) / 8f
            else -> 1f
        }

        // 2. Twinkling Stars (periodic over 2π so t=0 and t=1 match)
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
                val twinkle = 0.65f + 0.35f * sin((t * 2.0 * PI * 6.0) + index).toFloat()
                drawCircle(
                    color = Color.White.copy(alpha = nightAlpha * 0.85f),
                    radius = (if (index % 2 == 0) 2.2.dp.toPx() else 1.5.dp.toPx()) * twinkle,
                    center = Offset(pos.x * w, pos.y * h)
                )
            }
        }

        // 3. Shooting Meteors (middle of the night: step 78..92)
        if (step in 78..92) {
            drawMeteor(
                localProgress = (step - 78) / 10f,
                start = Offset(w * 0.78f, h * 0.08f),
                end = Offset(w * 0.32f, h * 0.42f)
            )
            drawMeteor(
                localProgress = (step - 82) / 10f,
                start = Offset(w * 0.92f, h * 0.16f),
                end = Offset(w * 0.48f, h * 0.48f)
            )
        }

        // 4. Sun Arc (step 0..70, starts & ends below horizon)
        if (step <= 70) {
            val sunNorm = step / 70f
            val sunX = w * (0.12f + sunNorm * 0.76f)
            val sunY = h * (0.76f - sin(sunNorm * PI).toFloat() * 0.58f)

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

        // 5. Crescent Moon Arc (step 68..100, starts & ends below horizon)
        if (step >= 68) {
            val moonNorm = (step - 68) / 32f
            val moonX = w * (0.18f + moonNorm * 0.64f)
            val moonY = h * (0.76f - sin(moonNorm * PI).toFloat() * 0.56f)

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

        // 6. Seamless Bubbly Flat Clouds
        val cloudAlpha = (1f - nightAlpha * 0.75f).coerceIn(0.2f, 1f) * 0.88f
        val cloudColor = Color.White.copy(alpha = cloudAlpha)
        val cloudTrack = w + 160f
        val cloudShift1 = ((t * cloudTrack * 1f) % cloudTrack) - 80f
        val cloudShift2 = (((t * cloudTrack * 1f) + cloudTrack * 0.5f) % cloudTrack) - 80f
        drawFlatCloud(Offset(cloudShift1, h * 0.22f), 1.0f, cloudColor)
        drawFlatCloud(Offset(cloudShift2, h * 0.34f), 0.75f, cloudColor)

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
    val puffs = listOf(
        Triple(-24f, 2f, 11f),
        Triple(-12f, -5f, 15f),
        Triple(2f, -9f, 18f),
        Triple(16f, -4f, 14f),
        Triple(26f, 3f, 10f)
    )

    val baseW = 52.dp.toPx() * scale
    val baseH = 14.dp.toPx() * scale
    val baseCenterX = pos.x + 1.dp.toPx() * scale
    val baseCenterY = pos.y + 6.dp.toPx() * scale

    // Union all bubbles and rounded base into one path so semi-transparent night clouds have no seams
    val cloudPath = Path().apply {
        addRoundRect(
            RoundRect(
                rect = Rect(
                    left = baseCenterX - baseW / 2f,
                    top = baseCenterY - baseH / 2f,
                    right = baseCenterX + baseW / 2f,
                    bottom = baseCenterY + baseH / 2f
                ),
                cornerRadius = CornerRadius(7.dp.toPx() * scale)
            )
        )
    }

    puffs.forEach { (dx, dy, r) ->
        val radiusPx = r.dp.toPx() * scale
        val cx = pos.x + dx.dp.toPx() * scale
        val cy = pos.y + dy.dp.toPx() * scale
        val bubblePath = Path().apply {
            addOval(
                Rect(
                    left = cx - radiusPx,
                    top = cy - radiusPx,
                    right = cx + radiusPx,
                    bottom = cy + radiusPx
                )
            )
        }
        cloudPath.op(cloudPath, bubblePath, PathOperation.Union)
    }

    drawPath(path = cloudPath, color = color)
}
