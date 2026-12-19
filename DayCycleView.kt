import androidx.compose.foundation.Canvas
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.unit.dp
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

/** All 8 named phases of the day mapped to exact 0–99 step ranges (0 = Midnight) */
enum class DayPhase(
    val label: String,
    val start: Int,
    val end: Int,
    val sampleStep: Int
) {
    MIDNIGHT("Midnight", 0, 6, 0),
    LATE_NIGHT("Late Night", 7, 15, 11),
    DAWN("Dawn", 16, 29, 20),
    MORNING("Morning", 30, 44, 36),
    AFTERNOON("Afternoon", 45, 62, 52),
    LATE_AFTERNOON("Late Afternoon", 63, 74, 68),
    SUNSET_EVENING("Sunset / Evening", 75, 83, 78),
    NIGHT("Night", 84, 99, 90);

    companion object {
        fun fromStep(progress: Int): DayPhase {
            val step = ((progress % 100) + 100) % 100
            return entries.firstOrNull { step in it.start..it.end } ?: MIDNIGHT
        }
    }
}

private enum class PropKind { PINE, CYPRESS, OAK, GOLDEN, TENT1, TENT2, FIRE }

private data class SceneProp(
    val kind: PropKind,
    val x: Float,
    val y: Float,
    val scale: Float
)

@Composable
fun DayCycleView(
    progress: Int,
    modifier: Modifier = Modifier
) {
    val step = ((progress % 100) + 100) % 100 // 0 = Midnight .. 99 = 23:59
    val dayT = step / 100f

    // Continuous real-time ambient clock (runs smoothly even when progress is paused)
    var elapsedSec by remember { mutableFloatStateOf(0f) }
    LaunchedEffect(Unit) {
        val startNanos = withFrameNanos { it }
        while (true) {
            withFrameNanos { frameNanos ->
                elapsedSec = (frameNanos - startNanos) / 1_000_000_000f
            }
        }
    }

    // Seamless 0..99 color stops anchored at 0 = Midnight (0.0 and 1.0 are identical)
    val stops = listOf(0f, 0.16f, 0.46f, 0.78f, 1f)

    val skyTopColors = listOf(
        Color(0xFF090D1A), // Step 0:  MIDNIGHT
        Color(0xFF4A90E2), // Step 16: DAWN
        Color(0xFF1E88E5), // Step 46: AFTERNOON
        Color(0xFF2C1E4A), // Step 78: SUNSET_EVENING
        Color(0xFF090D1A)  // Step 100 -> 0: MIDNIGHT
    )
    val skyBottomColors = listOf(
        Color(0xFF1A2342),
        Color(0xFFFFB787),
        Color(0xFF81D4FA),
        Color(0xFFFF7043),
        Color(0xFF1A2342)
    )
    val mountainFarColors = listOf(
        Color(0xFF141D36),
        Color(0xFF7B8FB2),
        Color(0xFF6495C4),
        Color(0xFF583866),
        Color(0xFF141D36)
    )
    val mountainNearColors = listOf(
        Color(0xFF0F162B),
        Color(0xFF5C7398),
        Color(0xFF4A7AA8),
        Color(0xFF442A54),
        Color(0xFF0F162B)
    )
    val snowCapColors = listOf(
        Color(0xFF7D91B9),
        Color(0xFFFFF3EC),
        Color(0xFFFFFFFF),
        Color(0xFFEBB9C3),
        Color(0xFF7D91B9)
    )
    val frontHillColors = listOf(
        Color(0xFF0D1324),
        Color(0xFF2E5A44),
        Color(0xFF2E7D32),
        Color(0xFF281B30),
        Color(0xFF0D1324)
    )
    val waterColors = listOf(
        Color(0xFF0F1B33),
        Color(0xFF4FC3F7),
        Color(0xFF039BE5),
        Color(0xFF5E356B),
        Color(0xFF0F1B33)
    )
    val tentPrimaryColors = listOf(
        Color(0xFF483038),
        Color(0xFFEE8252),
        Color(0xFFF5915C),
        Color(0xFFA8564A),
        Color(0xFF483038)
    )
    val tentSecondaryColors = listOf(
        Color(0xFF4C484C),
        Color(0xFFEBDAB2),
        Color(0xFFF8EAC6),
        Color(0xFFAC9884),
        Color(0xFF4C484C)
    )
    val pineColors = listOf(
        Color(0xFF070B14),
        Color(0xFF1E4231),
        Color(0xFF1B5E20),
        Color(0xFF1C1224),
        Color(0xFF070B14)
    )
    val cypressColors = listOf(
        Color(0xFF0A101C),
        Color(0xFF2A5842),
        Color(0xFF267648),
        Color(0xFF241A30),
        Color(0xFF0A101C)
    )
    val oakColors = listOf(
        Color(0xFF0E1620),
        Color(0xFF447A44),
        Color(0xFF4C9C44),
        Color(0xFF382634),
        Color(0xFF0E1620)
    )
    val goldenTreeColors = listOf(
        Color(0xFF221A20),
        Color(0xFFB28A3E),
        Color(0xFFCC9A3A),
        Color(0xFF764234),
        Color(0xFF221A20)
    )
    val trunkColors = listOf(
        Color(0xFF100C10),
        Color(0xFF3E2723),
        Color(0xFF482D26),
        Color(0xFF2C1A1C),
        Color(0xFF100C10)
    )

    val sceneProps = remember {
        listOf(
            // Upper shoreline band
            SceneProp(PropKind.CYPRESS, 0.03f, 0.705f, 0.82f),
            SceneProp(PropKind.OAK, 0.11f, 0.700f, 0.76f),
            SceneProp(PropKind.PINE, 0.22f, 0.708f, 0.75f),
            SceneProp(PropKind.GOLDEN, 0.31f, 0.725f, 0.72f),
            SceneProp(PropKind.CYPRESS, 0.39f, 0.758f, 0.72f),

            // Upper-mid meadow & Tents
            SceneProp(PropKind.TENT1, 0.15f, 0.755f, 1.12f),
            SceneProp(PropKind.OAK, 0.25f, 0.752f, 0.80f),
            SceneProp(PropKind.TENT2, 0.33f, 0.782f, 0.92f),
            SceneProp(PropKind.PINE, 0.47f, 0.808f, 0.74f),

            // Campfire & Center meadow dispersion
            SceneProp(PropKind.FIRE, 0.235f, 0.805f, 0.95f),
            SceneProp(PropKind.PINE, 0.06f, 0.815f, 0.95f),
            SceneProp(PropKind.GOLDEN, 0.14f, 0.845f, 0.88f),
            SceneProp(PropKind.CYPRESS, 0.39f, 0.842f, 0.86f),
            SceneProp(PropKind.OAK, 0.56f, 0.858f, 0.76f),

            // Deep lower foreground meadow
            SceneProp(PropKind.OAK, 0.03f, 0.920f, 1.05f),
            SceneProp(PropKind.CYPRESS, 0.10f, 0.955f, 1.00f),
            SceneProp(PropKind.PINE, 0.21f, 0.915f, 1.02f),
            SceneProp(PropKind.GOLDEN, 0.29f, 0.950f, 0.96f),
            SceneProp(PropKind.OAK, 0.36f, 0.910f, 0.92f),
            SceneProp(PropKind.PINE, 0.46f, 0.945f, 0.95f),
            SceneProp(PropKind.GOLDEN, 0.55f, 0.925f, 0.85f),
            SceneProp(PropKind.CYPRESS, 0.65f, 0.915f, 0.82f),
            SceneProp(PropKind.PINE, 0.74f, 0.940f, 0.84f),
            SceneProp(PropKind.OAK, 0.84f, 0.925f, 0.80f),
            SceneProp(PropKind.GOLDEN, 0.93f, 0.915f, 0.78f)
        ).sortedBy { it.y }
    }

    Canvas(
        modifier = modifier.clip(RoundedCornerShape(16.dp))
    ) {
        val w = size.width
        val h = size.height
        val lakeHorizonY = h * 0.62f

        val topColor = sampleColor(skyTopColors, stops, dayT)
        val bottomColor = sampleColor(skyBottomColors, stops, dayT)

        // 1. Sky Gradient
        drawRect(
            brush = Brush.verticalGradient(colors = listOf(topColor, bottomColor))
        )

        // Night factor: NIGHT (84..99) -> MIDNIGHT (0..6) -> LATE_NIGHT (7..15)
        val nightAlpha = when {
            step in 84..91 -> (step - 84) / 8f
            step in 9..15 -> (16 - step) / 8f
            step >= 92 || step <= 8 -> 1f
            else -> 0f
        }

        // Stars: NIGHT (84..99) and MIDNIGHT (0..6), disappear in LATE_NIGHT (after 6)
        val starAlpha = when {
            step in 84..88 -> (step - 84) / 5f
            step in 4..6 -> (6 - step) / 3f
            step >= 89 || step <= 3 -> 1f
            else -> 0f
        }

        // Meteors: NIGHT (86..99) and MIDNIGHT (0..6)
        val meteorVisibility = when {
            step in 86..88 -> (step - 86) / 3f
            step in 4..6 -> (6 - step) / 3f
            step >= 89 || step <= 3 -> 1f
            else -> 0f
        }

        // Clouds: hidden from 76..99 through 0..6, visible 11..71
        val cloudVisibility = when {
            step >= 76 || step <= 6 -> 0f
            step in 72..75 -> (76 - step) / 5f
            step in 7..10 -> (step - 6) / 5f
            else -> 1f
        }

        // Tent Lantern Glow: active 72..99 and 0..14
        val tentGlow = when {
            step in 72..79 -> (step - 72) / 8f
            step in 9..14 -> (14 - step) / 6f
            step >= 80 || step <= 8 -> 1f
            else -> 0f
        }

        // 2. Continuously Twinkling Stars
        if (starAlpha > 0f) {
            val starCoords = listOf(
                Offset(0.08f, 0.12f),
                Offset(0.24f, 0.20f),
                Offset(0.36f, 0.09f),
                Offset(0.54f, 0.16f),
                Offset(0.68f, 0.10f),
                Offset(0.88f, 0.18f),
                Offset(0.18f, 0.28f),
                Offset(0.76f, 0.24f)
            )
            starCoords.forEachIndexed { i, pos ->
                val twinkle = 0.55f + 0.45f * sin(elapsedSec * 3.2 + i * 1.7).toFloat()
                val radius = (if (i % 2 == 0) 2.3.dp.toPx() else 1.6.dp.toPx()) * (0.8f + 0.2f * twinkle)
                drawCircle(
                    color = Color.White.copy(alpha = starAlpha * twinkle),
                    radius = radius,
                    center = Offset(pos.x * w, pos.y * h)
                )
            }
        }

        // 3. Shooting Meteors (86..99 and 0..6)
        drawContinuousMeteor(
            elapsedSec = elapsedSec,
            periodSec = 4.2f,
            activeFraction = 0.26f,
            timeOffsetSec = 0.4f,
            meteorVisibility = meteorVisibility,
            start = Offset(w * 0.78f, h * 0.07f),
            end = Offset(w * 0.32f, h * 0.36f)
        )
        drawContinuousMeteor(
            elapsedSec = elapsedSec,
            periodSec = 5.5f,
            activeFraction = 0.22f,
            timeOffsetSec = 2.3f,
            meteorVisibility = meteorVisibility,
            start = Offset(w * 0.92f, h * 0.12f),
            end = Offset(w * 0.48f, h * 0.40f)
        )

        var reflectionX: Float? = null
        var reflectionColor: Color? = null

        // 4. Sun Arc (DAWN 16 -> SUNSET 86)
        if (step in 16..86) {
            val sunNorm = (step - 16) / 70f
            val sunX = w * (0.12f + sunNorm * 0.76f)
            val sunY = h * (0.64f - sin(sunNorm * PI).toFloat() * 0.48f)
            reflectionX = sunX
            reflectionColor = Color(0xFFFFEB3B).copy(alpha = 0.45f)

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

        // 5. Crescent Moon Arc (NIGHT 84 -> MIDNIGHT 0 -> DAWN 16)
        if (step >= 84 || step <= 16) {
            val moonStep = if (step >= 84) (step - 84) else (step + 16)
            val moonNorm = moonStep / 32f
            val moonX = w * (0.18f + moonNorm * 0.64f)
            val moonY = h * (0.64f - sin(moonNorm * PI).toFloat() * 0.46f)
            reflectionX = moonX
            reflectionColor = Color.White.copy(alpha = 0.35f)

            drawCircle(
                color = Color(0xFFF4F6F0),
                radius = 17.dp.toPx(),
                center = Offset(moonX, moonY)
            )
            drawCircle(
                color = topColor,
                radius = 14.dp.toPx(),
                center = Offset(moonX + 6.dp.toPx(), moonY - 4.dp.toPx())
            )
        }

        // 6. Continuously Drifting Bubbly Flat Clouds
        val cloudAlpha = cloudVisibility * 0.88f
        if (cloudAlpha > 0.01f) {
            val cloudColor = Color.White.copy(alpha = cloudAlpha)
            val cloudTrack = w + 160.dp.toPx()
            val cloudShift1 = ((elapsedSec * 18.dp.toPx()) % cloudTrack) - 80.dp.toPx()
            val cloudShift2 = (((elapsedSec * 13.dp.toPx()) + cloudTrack * 0.52f) % cloudTrack) - 80.dp.toPx()
            drawFlatCloud(Offset(cloudShift1, h * 0.18f), 1.0f, cloudColor)
            drawFlatCloud(Offset(cloudShift2, h * 0.27f), 0.75f, cloudColor)
        }

        // 7. Mountains Beyond the Lake (only tallest peaks have snow)
        drawBackgroundMountains(
            w = w,
            lakeHorizonY = lakeHorizonY,
            h = h,
            farColor = sampleColor(mountainFarColors, stops, dayT),
            nearColor = sampleColor(mountainNearColors, stops, dayT),
            snowColor = sampleColor(snowCapColors, stops, dayT)
        )

        // 8. Lake / River Basin
        drawRect(
            color = sampleColor(waterColors, stops, dayT),
            topLeft = Offset(0f, lakeHorizonY),
            size = Size(w, h - lakeHorizonY)
        )

        // 9. Continuously Shimmering Sun/Moon Reflection & Ripples on the Lake
        if (reflectionX != null && reflectionColor != null) {
            val ripples = listOf(
                Triple(0.67f, 18.dp.toPx(), 0.0),
                Triple(0.71f, 26.dp.toPx(), 1.5),
                Triple(0.75f, 14.dp.toPx(), 3.1),
                Triple(0.79f, 22.dp.toPx(), 4.7)
            )
            ripples.forEach { (dy, halfW, phase) ->
                val sway = sin(elapsedSec * 2.4 + phase).toFloat() * 4.5.dp.toPx()
                val pulse = 0.82f + 0.18f * cos(elapsedSec * 2.4 + phase).toFloat()
                drawLine(
                    color = reflectionColor,
                    start = Offset(reflectionX - halfW * pulse + sway, h * dy),
                    end = Offset(reflectionX + halfW * pulse + sway, h * dy),
                    strokeWidth = 3.dp.toPx(),
                    cap = StrokeCap.Round
                )
            }
        }

        val drift = sin(elapsedSec * 1.5).toFloat() * 9.dp.toPx()
        val rippleColor = Color.White.copy(alpha = 0.16f)
        drawLine(
            color = rippleColor,
            start = Offset(w * 0.52f + drift, h * 0.70f),
            end = Offset(w * 0.60f + drift, h * 0.70f),
            strokeWidth = 2.dp.toPx(),
            cap = StrokeCap.Round
        )
        drawLine(
            color = rippleColor,
            start = Offset(w * 0.68f - drift, h * 0.77f),
            end = Offset(w * 0.77f - drift, h * 0.77f),
            strokeWidth = 2.dp.toPx(),
            cap = StrokeCap.Round
        )

        // 10. Foreground Left Peninsula / Shore
        val frontShore = Path().apply {
            moveTo(0f, h)
            lineTo(0f, h * 0.69f)
            quadraticTo(w * 0.25f, h * 0.67f, w * 0.42f, h * 0.77f)
            quadraticTo(w * 0.56f, h * 0.85f, w * 0.74f, h * 0.87f)
            quadraticTo(w * 0.90f, h * 0.89f, w, h * 0.84f)
            lineTo(w, h)
            close()
        }
        drawPath(frontShore, color = sampleColor(frontHillColors, stops, dayT))

        // 11. Depth-Sorted Distributed Woodland, Tents & Night Campfire
        val tentPrimary = sampleColor(tentPrimaryColors, stops, dayT)
        val tentSecondary = sampleColor(tentSecondaryColors, stops, dayT)
        val pineCol = sampleColor(pineColors, stops, dayT)
        val cypressCol = sampleColor(cypressColors, stops, dayT)
        val oakCol = sampleColor(oakColors, stops, dayT)
        val goldenCol = sampleColor(goldenTreeColors, stops, dayT)
        val trunkCol = sampleColor(trunkColors, stops, dayT)

        sceneProps.forEach { p ->
            val pos = Offset(w * p.x, h * p.y)
            when (p.kind) {
                PropKind.PINE -> drawPineTree(pos, p.scale, pineCol, trunkCol)
                PropKind.CYPRESS -> drawCypressTree(pos, p.scale, cypressCol, trunkCol)
                PropKind.OAK -> drawOakTree(pos, p.scale, oakCol, trunkCol)
                PropKind.GOLDEN -> drawBroadleafTree(pos, p.scale, goldenCol, trunkCol)
                PropKind.TENT1 -> drawSimpleTent(pos, p.scale, tentPrimary, tentGlow)
                PropKind.TENT2 -> drawSimpleTent(pos, p.scale, tentSecondary, tentGlow)
                PropKind.FIRE -> drawCampfire(pos, p.scale, nightAlpha, elapsedSec)
            }
        }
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

private fun DrawScope.drawBackgroundMountains(
    w: Float,
    lakeHorizonY: Float,
    h: Float,
    farColor: Color,
    nearColor: Color,
    snowColor: Color
) {
    val baseLineY = lakeHorizonY + 2.dp.toPx()

    data class Peak(val peakX: Float, val peakY: Float, val leftX: Float, val rightX: Float, val hasSnow: Boolean)

    val farPeaks = listOf(
        Peak(w * 0.14f, h * 0.36f, -w * 0.08f, w * 0.38f, false),
        Peak(w * 0.48f, h * 0.27f, w * 0.22f, w * 0.74f, true),
        Peak(w * 0.84f, h * 0.31f, w * 0.58f, w * 1.08f, true)
    )

    farPeaks.forEach { pk ->
        val path = Path().apply {
            moveTo(pk.leftX, baseLineY)
            lineTo(pk.peakX, pk.peakY)
            lineTo(pk.rightX, baseLineY)
            close()
        }
        drawPath(path, color = farColor)

        if (pk.hasSnow) {
            val snowRatio = 0.29f
            val slX = pk.peakX + (pk.leftX - pk.peakX) * snowRatio
            val slY = pk.peakY + (baseLineY - pk.peakY) * snowRatio
            val srX = pk.peakX + (pk.rightX - pk.peakX) * snowRatio
            val srY = pk.peakY + (baseLineY - pk.peakY) * snowRatio

            val snowPath = Path().apply {
                moveTo(pk.peakX, pk.peakY)
                lineTo(slX, slY)
                lineTo(slX + (srX - slX) * 0.28f, slY - 4.dp.toPx())
                lineTo(slX + (srX - slX) * 0.52f, slY + 3.dp.toPx())
                lineTo(slX + (srX - slX) * 0.76f, slY - 3.dp.toPx())
                lineTo(srX, srY)
                close()
            }
            drawPath(snowPath, color = snowColor)
        }
    }

    val nearPeaks = listOf(
        Peak(w * 0.31f, h * 0.40f, w * 0.08f, w * 0.54f, false),
        Peak(w * 0.67f, h * 0.38f, w * 0.44f, w * 0.92f, false)
    )

    nearPeaks.forEach { pk ->
        val path = Path().apply {
            moveTo(pk.leftX, baseLineY)
            lineTo(pk.peakX, pk.peakY)
            lineTo(pk.rightX, baseLineY)
            close()
        }
        drawPath(path, color = nearColor)
    }
}

private fun DrawScope.drawPineTree(
    base: Offset,
    scale: Float,
    foliageColor: Color,
    trunkColor: Color
) {
    val trunkW = 4.dp.toPx() * scale
    val trunkH = 7.dp.toPx() * scale
    drawRect(
        color = trunkColor,
        topLeft = Offset(base.x - trunkW / 2f, base.y - trunkH),
        size = Size(trunkW, trunkH)
    )

    val tiers = listOf(
        Triple(base.y - trunkH + 1.dp.toPx() * scale, 13.dp.toPx() * scale, 14.dp.toPx() * scale),
        Triple(base.y - trunkH - 7.dp.toPx() * scale, 10.5.dp.toPx() * scale, 13.dp.toPx() * scale),
        Triple(base.y - trunkH - 15.dp.toPx() * scale, 7.5.dp.toPx() * scale, 11.dp.toPx() * scale)
    )
    tiers.forEach { (yBottom, halfW, tierH) ->
        val path = Path().apply {
            moveTo(base.x - halfW, yBottom)
            lineTo(base.x, yBottom - tierH)
            lineTo(base.x + halfW, yBottom)
            close()
        }
        drawPath(path, color = foliageColor)
    }
}

private fun DrawScope.drawCypressTree(
    base: Offset,
    scale: Float,
    foliageColor: Color,
    trunkColor: Color
) {
    val trunkW = 3.2.dp.toPx() * scale
    val trunkH = 6.dp.toPx() * scale
    val bodyBottom = base.y - trunkH + 2.dp.toPx() * scale
    val bodyTop = bodyBottom - 36.dp.toPx() * scale
    val halfW = 7.5.dp.toPx() * scale

    drawRect(
        color = trunkColor,
        topLeft = Offset(base.x - trunkW / 2f, base.y - trunkH),
        size = Size(trunkW, trunkH)
    )

    val path = Path().apply {
        moveTo(base.x, bodyTop)
        quadraticTo(base.x + halfW * 1.25f, bodyBottom - 10.dp.toPx() * scale, base.x + halfW * 0.75f, bodyBottom)
        lineTo(base.x - halfW * 0.75f, bodyBottom)
        quadraticTo(base.x - halfW * 1.25f, bodyBottom - 10.dp.toPx() * scale, base.x, bodyTop)
        close()
    }
    drawPath(path, color = foliageColor)
}

private fun DrawScope.drawOakTree(
    base: Offset,
    scale: Float,
    foliageColor: Color,
    trunkColor: Color
) {
    val trunkW = 4.2.dp.toPx() * scale
    val trunkH = 10.dp.toPx() * scale
    drawRect(
        color = trunkColor,
        topLeft = Offset(base.x - trunkW / 2f, base.y - trunkH),
        size = Size(trunkW, trunkH)
    )

    val canopyY = base.y - trunkH - 7.dp.toPx() * scale
    val puffs = listOf(
        Triple(-7.5f, 2f, 8.5f),
        Triple(7.5f, 2f, 8.5f),
        Triple(0f, -6f, 10.5f),
        Triple(-4.5f, -2f, 8f),
        Triple(4.5f, -2f, 8f)
    )

    val oakPath = Path()
    puffs.forEach { (dx, dy, r) ->
        val cx = base.x + dx.dp.toPx() * scale
        val cy = canopyY + dy.dp.toPx() * scale
        val rad = r.dp.toPx() * scale
        val bubble = Path().apply {
            addOval(Rect(cx - rad, cy - rad, cx + rad, cy + rad))
        }
        oakPath.op(oakPath, bubble, PathOperation.Union)
    }
    drawPath(oakPath, color = foliageColor)
}

private fun DrawScope.drawBroadleafTree(
    base: Offset,
    scale: Float,
    foliageColor: Color,
    trunkColor: Color
) {
    val trunkW = 3.6.dp.toPx() * scale
    val trunkH = 11.dp.toPx() * scale
    drawRect(
        color = trunkColor,
        topLeft = Offset(base.x - trunkW / 2f, base.y - trunkH),
        size = Size(trunkW, trunkH)
    )

    val ovalW = 21.dp.toPx() * scale
    val ovalH = 27.dp.toPx() * scale
    val centerY = base.y - trunkH - 9.dp.toPx() * scale
    drawOval(
        color = foliageColor,
        topLeft = Offset(base.x - ovalW / 2f, centerY - ovalH / 2f),
        size = Size(ovalW, ovalH)
    )
}

private fun DrawScope.drawSimpleTent(
    base: Offset,
    scale: Float,
    tentColor: Color,
    tentGlow: Float
) {
    val halfW = 15.dp.toPx() * scale
    val tentH = 21.dp.toPx() * scale
    val peakY = base.y - tentH

    val poleColor = Color(0xFF5D4037)
    val poleStroke = 1.6.dp.toPx() * scale
    drawLine(
        color = poleColor,
        start = Offset(base.x - 3.dp.toPx() * scale, peakY - 3.5.dp.toPx() * scale),
        end = Offset(base.x + 2.dp.toPx() * scale, peakY + 2.dp.toPx() * scale),
        strokeWidth = poleStroke,
        cap = StrokeCap.Round
    )
    drawLine(
        color = poleColor,
        start = Offset(base.x + 3.dp.toPx() * scale, peakY - 3.5.dp.toPx() * scale),
        end = Offset(base.x - 2.dp.toPx() * scale, peakY + 2.dp.toPx() * scale),
        strokeWidth = poleStroke,
        cap = StrokeCap.Round
    )

    val tentPath = Path().apply {
        moveTo(base.x - halfW, base.y)
        lineTo(base.x, peakY)
        lineTo(base.x + halfW, base.y)
        close()
    }
    drawPath(tentPath, color = tentColor)

    if (tentGlow > 0.1f) {
        drawCircle(
            color = Color(0xFFFFCA28).copy(alpha = 0.22f * tentGlow),
            radius = 11.dp.toPx() * scale,
            center = Offset(base.x, base.y - tentH * 0.32f)
        )
    }

    val flapColor = lerp(Color(0xFF261C1A), Color(0xFFFFD54F), tentGlow)
    val flapPath = Path().apply {
        moveTo(base.x - halfW * 0.34f, base.y)
        lineTo(base.x, base.y - tentH * 0.56f)
        lineTo(base.x + halfW * 0.34f, base.y)
        close()
    }
    drawPath(flapPath, color = flapColor)
}

private fun DrawScope.drawCampfire(
    pos: Offset,
    scale: Float,
    nightAlpha: Float,
    elapsedSec: Float
) {
    // Night-only smoke puffs
    if (nightAlpha > 0f) {
        val puffsCount = 4
        val cycleDuration = 3.2f
        for (i in 0 until puffsCount) {
            val life = ((elapsedSec / cycleDuration) + 0.2f + (i.toFloat() / puffsCount)) % 1f
            val rise = life * 28.dp.toPx() * scale
            val driftX = sin(life * PI * 2.0 + 1.2).toFloat() * 4.dp.toPx() * scale + (life * 6.dp.toPx() * scale)
            val radius = (2.0f + life * 4.0f).dp.toPx() * scale
            val alpha = sin(life * PI).toFloat().coerceIn(0f, 1f) * 0.45f * nightAlpha

            drawCircle(
                color = Color.White.copy(alpha = alpha),
                radius = radius,
                center = Offset(pos.x + driftX, pos.y - 4.dp.toPx() * scale - rise)
            )
        }
    }

    val logColor = Color(0xFF4E342E)
    val logStroke = 2.4.dp.toPx() * scale
    drawLine(
        color = logColor,
        start = Offset(pos.x - 6.dp.toPx() * scale, pos.y + 1.dp.toPx() * scale),
        end = Offset(pos.x + 6.dp.toPx() * scale, pos.y - 2.dp.toPx() * scale),
        strokeWidth = logStroke,
        cap = StrokeCap.Round
    )
    drawLine(
        color = logColor,
        start = Offset(pos.x - 6.dp.toPx() * scale, pos.y - 2.dp.toPx() * scale),
        end = Offset(pos.x + 6.dp.toPx() * scale, pos.y + 1.dp.toPx() * scale),
        strokeWidth = logStroke,
        cap = StrokeCap.Round
    )

    if (nightAlpha > 0.05f) {
        val flicker = 0.85f + 0.15f * sin(elapsedSec * 12.0).toFloat()
        drawCircle(
            color = Color(0xFFFFA726).copy(alpha = 0.28f * nightAlpha),
            radius = 10.dp.toPx() * scale * flicker,
            center = Offset(pos.x, pos.y - 4.dp.toPx() * scale)
        )

        val flamePath = Path().apply {
            moveTo(pos.x - 3.5.dp.toPx() * scale, pos.y - 1.dp.toPx() * scale)
            quadraticTo(
                pos.x,
                pos.y - 11.dp.toPx() * scale * flicker,
                pos.x + 3.5.dp.toPx() * scale,
                pos.y - 1.dp.toPx() * scale
            )
            close()
        }
        drawPath(flamePath, color = Color(0xFFFF7043).copy(alpha = nightAlpha))
    }
}

private fun DrawScope.drawContinuousMeteor(
    elapsedSec: Float,
    periodSec: Float,
    activeFraction: Float,
    timeOffsetSec: Float,
    meteorVisibility: Float,
    start: Offset,
    end: Offset
) {
    if (meteorVisibility <= 0.01f) return

    val cyclePos = ((elapsedSec + timeOffsetSec) % periodSec) / periodSec
    if (cyclePos > activeFraction) return

    val localProgress = cyclePos / activeFraction
    val head = Offset(
        x = start.x + (end.x - start.x) * localProgress,
        y = start.y + (end.y - start.y) * localProgress
    )
    val tailT = (localProgress - 0.30f).coerceIn(0f, 1f)
    val tail = Offset(
        x = start.x + (end.x - start.x) * tailT,
        y = start.y + (end.y - start.y) * tailT
    )
    val opacity = sin(localProgress * PI).toFloat().coerceIn(0f, 1f) * meteorVisibility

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
            addOval(Rect(cx - radiusPx, cy - radiusPx, cx + radiusPx, cy + radiusPx))
        }
        cloudPath.op(cloudPath, bubblePath, PathOperation.Union)
    }

    drawPath(path = cloudPath, color = color)
}
