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
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.sin

/** All 8 named phases of the day mapped to exact 0–99 step ranges (0 = Midnight). */
enum class DayPhase(
    val label: String,
    val start: Int,
    val end: Int,
    val sampleStep: Int,
) {
    MIDNIGHT("Midnight", 0, 6, 0),
    LATE_NIGHT("Late Night", 7, 15, 11),
    DAWN("Dawn", 16, 29, 20),
    MORNING("Morning", 30, 44, 36),
    AFTERNOON("Afternoon", 45, 62, 52),
    LATE_AFTERNOON("Late Afternoon", 63, 74, 68),
    SUNSET_EVENING("Sunset / Evening", 75, 83, 78),
    NIGHT("Night", 84, 99, 90),
    ;

    companion object {
        fun fromStep(progress: Int): DayPhase {
            val step = ((progress % 100) + 100) % 100
            return entries.firstOrNull { step in it.start..it.end } ?: MIDNIGHT
        }
    }
}

/**
 * Pixel-accurate Android Canvas port of `DayCycleView.kt`.
 *
 * No full-frame tint/scrim is applied so every sky, mountain, snow cap, lake,
 * shore, tree, tent, lantern, meteor, and campfire colour matches the Flutter
 * home-screen scene 1-for-1.
 */
object PrayerWidgetSceneRenderer {
    const val LOOP_SECONDS = 4.8f

    private enum class PropKind { PINE, CYPRESS, OAK, GOLDEN, TENT1, TENT2, FIRE }

    private data class SceneProp(
        val kind: PropKind,
        val x: Float,
        val y: Float,
        val scale: Float,
    )

    private data class Peak(
        val peakX: Float,
        val peakY: Float,
        val leftX: Float,
        val rightX: Float,
        val hasSnow: Boolean,
    )

    // Seamless 0..99 color stops anchored at 0 = Midnight (0.0 and 1.0 are identical)
    private val stops = floatArrayOf(0f, 0.16f, 0.46f, 0.78f, 1f)

    private val skyTopColors = intArrayOf(
        c("#090D1A"), // Step 0:  MIDNIGHT
        c("#4A90E2"), // Step 16: DAWN
        c("#1E88E5"), // Step 46: AFTERNOON
        c("#2C1E4A"), // Step 78: SUNSET_EVENING
        c("#090D1A"), // Step 100 -> 0: MIDNIGHT
    )
    private val skyBottomColors = intArrayOf(
        c("#1A2342"),
        c("#FFB787"),
        c("#81D4FA"),
        c("#FF7043"),
        c("#1A2342"),
    )
    private val mountainFarColors = intArrayOf(
        c("#141D36"),
        c("#7B8FB2"),
        c("#6495C4"),
        c("#583866"),
        c("#141D36"),
    )
    private val mountainNearColors = intArrayOf(
        c("#0F162B"),
        c("#5C7398"),
        c("#4A7AA8"),
        c("#442A54"),
        c("#0F162B"),
    )
    private val snowCapColors = intArrayOf(
        c("#7D91B9"),
        c("#FFF3EC"),
        c("#FFFFFF"),
        c("#EBB9C3"),
        c("#7D91B9"),
    )
    private val frontHillColors = intArrayOf(
        c("#0D1324"),
        c("#2E5A44"),
        c("#2E7D32"),
        c("#281B30"),
        c("#0D1324"),
    )
    private val waterColors = intArrayOf(
        c("#0F1B33"),
        c("#4FC3F7"),
        c("#039BE5"),
        c("#5E356B"),
        c("#0F1B33"),
    )
    private val tentPrimaryColors = intArrayOf(
        c("#483038"),
        c("#EE8252"),
        c("#F5915C"),
        c("#A8564A"),
        c("#483038"),
    )
    private val tentSecondaryColors = intArrayOf(
        c("#4C484C"),
        c("#EBDAB2"),
        c("#F8EAC6"),
        c("#AC9884"),
        c("#4C484C"),
    )
    private val pineColors = intArrayOf(
        c("#070B14"),
        c("#1E4231"),
        c("#1B5E20"),
        c("#1C1224"),
        c("#070B14"),
    )
    private val cypressColors = intArrayOf(
        c("#0A101C"),
        c("#2A5842"),
        c("#267648"),
        c("#241A30"),
        c("#0A101C"),
    )
    private val oakColors = intArrayOf(
        c("#0E1620"),
        c("#447A44"),
        c("#4C9C44"),
        c("#382634"),
        c("#0E1620"),
    )
    private val goldenTreeColors = intArrayOf(
        c("#221A20"),
        c("#B28A3E"),
        c("#CC9A3A"),
        c("#764234"),
        c("#221A20"),
    )
    private val trunkColors = intArrayOf(
        c("#100C10"),
        c("#3E2723"),
        c("#482D26"),
        c("#2C1A1C"),
        c("#100C10"),
    )

    private val starCoords = arrayOf(
        floatArrayOf(0.08f, 0.12f),
        floatArrayOf(0.24f, 0.20f),
        floatArrayOf(0.36f, 0.09f),
        floatArrayOf(0.54f, 0.16f),
        floatArrayOf(0.68f, 0.10f),
        floatArrayOf(0.88f, 0.18f),
        floatArrayOf(0.18f, 0.28f),
        floatArrayOf(0.76f, 0.24f),
    )

    private val oakPuffs = arrayOf(
        floatArrayOf(-7.5f, 2f, 8.5f),
        floatArrayOf(7.5f, 2f, 8.5f),
        floatArrayOf(0f, -6f, 10.5f),
        floatArrayOf(-4.5f, -2f, 8f),
        floatArrayOf(4.5f, -2f, 8f),
    )

    private val cloudPuffs = arrayOf(
        floatArrayOf(-24f, 2f, 11f),
        floatArrayOf(-12f, -5f, 15f),
        floatArrayOf(2f, -9f, 18f),
        floatArrayOf(16f, -4f, 14f),
        floatArrayOf(26f, 3f, 10f),
    )

    private val unitOakPath: Path by lazy {
        val oakPath = Path()
        oakPuffs.forEachIndexed { index, puff ->
            if (index == 0) {
                oakPath.addCircle(puff[0], puff[1], puff[2], Path.Direction.CW)
            } else {
                val bubble = Path().apply {
                    addCircle(puff[0], puff[1], puff[2], Path.Direction.CW)
                }
                oakPath.op(bubble, Path.Op.UNION)
            }
        }
        oakPath
    }

    private val unitCloudPath: Path by lazy {
        val cloudPath = Path().apply {
            addRoundRect(
                RectF(1f - 26f, 6f - 7f, 1f + 26f, 6f + 7f),
                7f,
                7f,
                Path.Direction.CW,
            )
        }
        for (puff in cloudPuffs) {
            val bubblePath = Path().apply {
                addCircle(puff[0], puff[1], puff[2], Path.Direction.CW)
            }
            cloudPath.op(bubblePath, Path.Op.UNION)
        }
        cloudPath
    }

    private val sceneProps = listOf(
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
        SceneProp(PropKind.GOLDEN, 0.93f, 0.915f, 0.78f),
    ).sortedBy { it.y }

    /** `00:00:00` -> 0 (Midnight), `23:59:59` -> 99 (Night). */
    fun progressNow(now: Calendar = Calendar.getInstance()): Int {
        val seconds = now.get(Calendar.HOUR_OF_DAY) * 3600 +
            now.get(Calendar.MINUTE) * 60 +
            now.get(Calendar.SECOND)
        return ((seconds * 100) / 86400).coerceIn(0, 99)
    }

    /**
     * Renders one frame of the day-cycle scene.
     *
     * When [loopPhase] is provided (`0f..1f`), periodic ambient motions wrap
     * seamlessly at `loopPhase == 1f == 0f` for the widget's `ViewFlipper`
     * while [elapsedSec] still advances the long cloud track across minutes.
     * When [loopPhase] is `null`, raw [elapsedSec] formulas from `DayCycleView.kt`
     * are evaluated directly.
     */
    fun render(
        width: Int,
        height: Int,
        density: Float,
        progress: Int = progressNow(),
        elapsedSec: Float = 0f,
        loopPhase: Float? = null,
    ): Bitmap {
        val w = max(1, width)
        val h = max(1, height)
        val dp = density.coerceAtLeast(1f)
        val step = ((progress % 100) + 100) % 100
        val dayT = step / 100f
        val u = loopPhase?.let { ((it % 1f) + 1f) % 1f }
        val twoPi = (2.0 * PI).toFloat()

        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val wf = w.toFloat()
        val hf = h.toFloat()
        val lakeHorizonY = hf * 0.62f

        val topColor = sampleColor(skyTopColors, dayT)
        val bottomColor = sampleColor(skyBottomColors, dayT)

        // 1. Sky Gradient
        canvas.drawRect(
            0f,
            0f,
            wf,
            hf,
            fillPaint().apply {
                shader = LinearGradient(0f, 0f, 0f, hf, topColor, bottomColor, Shader.TileMode.CLAMP)
            },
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
            val starPaint = fillPaint()
            starCoords.forEachIndexed { i, pos ->
                val phaseAngle = if (u != null) {
                    (u * twoPi * 2f) + i * 1.7f
                } else {
                    elapsedSec * 3.2f + i * 1.7f
                }
                val twinkle = 0.55f + 0.45f * sin(phaseAngle.toDouble()).toFloat()
                val radius = (if (i % 2 == 0) 2.3f * dp else 1.6f * dp) * (0.8f + 0.2f * twinkle)
                starPaint.color = withAlpha(Color.WHITE, starAlpha * twinkle)
                canvas.drawCircle(pos[0] * wf, pos[1] * hf, radius, starPaint)
            }
        }

        // 3. Shooting Meteors (86..99 and 0..6)
        if (u != null) {
            drawMeteorCycle(
                canvas = canvas,
                cyclePos = (u + 0.08f) % 1f,
                activeFraction = 0.26f,
                meteorVisibility = meteorVisibility,
                startX = wf * 0.78f,
                startY = hf * 0.07f,
                endX = wf * 0.32f,
                endY = hf * 0.36f,
                dp = dp,
            )
            drawMeteorCycle(
                canvas = canvas,
                cyclePos = (u + 0.54f) % 1f,
                activeFraction = 0.24f,
                meteorVisibility = meteorVisibility,
                startX = wf * 0.92f,
                startY = hf * 0.12f,
                endX = wf * 0.48f,
                endY = hf * 0.40f,
                dp = dp,
            )
        } else {
            drawContinuousMeteor(
                canvas = canvas,
                elapsedSec = elapsedSec,
                periodSec = 4.2f,
                activeFraction = 0.26f,
                timeOffsetSec = 0.4f,
                meteorVisibility = meteorVisibility,
                startX = wf * 0.78f,
                startY = hf * 0.07f,
                endX = wf * 0.32f,
                endY = hf * 0.36f,
                dp = dp,
            )
            drawContinuousMeteor(
                canvas = canvas,
                elapsedSec = elapsedSec,
                periodSec = 5.5f,
                activeFraction = 0.22f,
                timeOffsetSec = 2.3f,
                meteorVisibility = meteorVisibility,
                startX = wf * 0.92f,
                startY = hf * 0.12f,
                endX = wf * 0.48f,
                endY = hf * 0.40f,
                dp = dp,
            )
        }

        var reflectionX: Float? = null
        var reflectionColor: Int? = null

        // 4. Sun Arc (DAWN 16 -> SUNSET 86)
        if (step in 16..86) {
            val sunNorm = (step - 16) / 70f
            val sunX = wf * (0.12f + sunNorm * 0.76f)
            val sunY = hf * (0.64f - sin(sunNorm * PI).toFloat() * 0.48f)
            reflectionX = sunX
            reflectionColor = withAlpha(c("#FFEB3B"), 0.45f)

            canvas.drawCircle(
                sunX,
                sunY,
                34f * dp,
                fillPaint(withAlpha(c("#FFEB3B"), 0.25f)),
            )
            canvas.drawCircle(
                sunX,
                sunY,
                20f * dp,
                fillPaint(c("#FFD54F")),
            )
        }

        // 5. Crescent Moon Arc (NIGHT 84 -> MIDNIGHT 0 -> DAWN 16)
        if (step >= 84 || step <= 16) {
            val moonStep = if (step >= 84) (step - 84) else (step + 16)
            val moonNorm = moonStep / 32f
            val moonX = wf * (0.18f + moonNorm * 0.64f)
            val moonY = hf * (0.64f - sin(moonNorm * PI).toFloat() * 0.46f)
            reflectionX = moonX
            reflectionColor = withAlpha(Color.WHITE, 0.35f)

            canvas.drawCircle(
                moonX,
                moonY,
                17f * dp,
                fillPaint(c("#F4F6F0")),
            )
            canvas.drawCircle(
                moonX + 6f * dp,
                moonY - 4f * dp,
                14f * dp,
                fillPaint(topColor),
            )
        }

        // 6. Continuously Drifting Bubbly Flat Clouds
        val cloudAlpha = cloudVisibility * 0.88f
        if (cloudAlpha > 0.01f) {
            val cloudColor = withAlpha(Color.WHITE, cloudAlpha)
            val cloudTrack = wf + 160f * dp
            val cloudShift1: Float
            val cloudShift2: Float
            if (u != null) {
                val baseTrack1 = (elapsedSec * 15f * dp) % cloudTrack
                val baseTrack2 = (baseTrack1 + cloudTrack * 0.52f) % cloudTrack
                cloudShift1 = baseTrack1 - 80f * dp + sin((u * twoPi).toDouble()).toFloat() * 12f * dp
                cloudShift2 = baseTrack2 - 80f * dp + sin((u * twoPi + 1.4f).toDouble()).toFloat() * 9f * dp
            } else {
                cloudShift1 = ((elapsedSec * 18f * dp) % cloudTrack) - 80f * dp
                cloudShift2 = (((elapsedSec * 13f * dp) + cloudTrack * 0.52f) % cloudTrack) - 80f * dp
            }
            drawFlatCloud(canvas, cloudShift1, hf * 0.18f, 1.0f, cloudColor, dp)
            drawFlatCloud(canvas, cloudShift2, hf * 0.27f, 0.75f, cloudColor, dp)
        }

        // 7. Mountains Beyond the Lake (only tallest peaks have snow)
        drawBackgroundMountains(
            canvas = canvas,
            w = wf,
            lakeHorizonY = lakeHorizonY,
            h = hf,
            dp = dp,
            farColor = sampleColor(mountainFarColors, dayT),
            nearColor = sampleColor(mountainNearColors, dayT),
            snowColor = sampleColor(snowCapColors, dayT),
        )

        // 8. Lake / River Basin
        canvas.drawRect(
            0f,
            lakeHorizonY,
            wf,
            hf,
            fillPaint(sampleColor(waterColors, dayT)),
        )

        // 9. Continuously Shimmering Sun/Moon Reflection & Ripples on the Lake
        if (reflectionX != null && reflectionColor != null) {
            val shimmerPaint = strokePaint(reflectionColor, 3f * dp)
            val ripples = arrayOf(
                floatArrayOf(0.67f, 18f * dp, 0.0f),
                floatArrayOf(0.71f, 26f * dp, 1.5f),
                floatArrayOf(0.75f, 14f * dp, 3.1f),
                floatArrayOf(0.79f, 22f * dp, 4.7f),
            )
            val baseAngle = if (u != null) u * twoPi * 2f else elapsedSec * 2.4f
            for (r in ripples) {
                val angle = (baseAngle + r[2]).toDouble()
                val sway = sin(angle).toFloat() * 4.5f * dp
                val pulse = 0.82f + 0.18f * cos(angle).toFloat()
                val y = hf * r[0]
                canvas.drawLine(
                    reflectionX - r[1] * pulse + sway,
                    y,
                    reflectionX + r[1] * pulse + sway,
                    y,
                    shimmerPaint,
                )
            }
        }

        val rippleAngle = if (u != null) (u * twoPi).toDouble() else (elapsedSec * 1.5f).toDouble()
        val drift = sin(rippleAngle).toFloat() * 9f * dp
        val ambientRipplePaint = strokePaint(withAlpha(Color.WHITE, 0.16f), 2f * dp)
        canvas.drawLine(wf * 0.52f + drift, hf * 0.70f, wf * 0.60f + drift, hf * 0.70f, ambientRipplePaint)
        canvas.drawLine(wf * 0.68f - drift, hf * 0.77f, wf * 0.77f - drift, hf * 0.77f, ambientRipplePaint)

        // 10. Foreground Left Peninsula / Shore
        val frontShore = Path().apply {
            moveTo(0f, hf)
            lineTo(0f, hf * 0.69f)
            quadTo(wf * 0.25f, hf * 0.67f, wf * 0.42f, hf * 0.77f)
            quadTo(wf * 0.56f, hf * 0.85f, wf * 0.74f, hf * 0.87f)
            quadTo(wf * 0.90f, hf * 0.89f, wf, hf * 0.84f)
            lineTo(wf, hf)
            close()
        }
        canvas.drawPath(frontShore, fillPaint(sampleColor(frontHillColors, dayT)))

        // 11. Depth-Sorted Distributed Woodland, Tents & Night Campfire
        val tentPrimary = sampleColor(tentPrimaryColors, dayT)
        val tentSecondary = sampleColor(tentSecondaryColors, dayT)
        val pineCol = sampleColor(pineColors, dayT)
        val cypressCol = sampleColor(cypressColors, dayT)
        val oakCol = sampleColor(oakColors, dayT)
        val goldenCol = sampleColor(goldenTreeColors, dayT)
        val trunkCol = sampleColor(trunkColors, dayT)

        val fireElapsed = if (u != null) u * LOOP_SECONDS else elapsedSec
        val fireFlickerAngle = if (u != null) u * twoPi * 9f else elapsedSec * 12f

        for (p in sceneProps) {
            val px = wf * p.x
            val py = hf * p.y
            when (p.kind) {
                PropKind.PINE -> drawPineTree(canvas, px, py, p.scale, pineCol, trunkCol, dp)
                PropKind.CYPRESS -> drawCypressTree(canvas, px, py, p.scale, cypressCol, trunkCol, dp)
                PropKind.OAK -> drawOakTree(canvas, px, py, p.scale, oakCol, trunkCol, dp)
                PropKind.GOLDEN -> drawBroadleafTree(canvas, px, py, p.scale, goldenCol, trunkCol, dp)
                PropKind.TENT1 -> drawSimpleTent(canvas, px, py, p.scale, tentPrimary, tentGlow, dp)
                PropKind.TENT2 -> drawSimpleTent(canvas, px, py, p.scale, tentSecondary, tentGlow, dp)
                PropKind.FIRE -> drawCampfire(
                    canvas = canvas,
                    posX = px,
                    posY = py,
                    scale = p.scale,
                    nightAlpha = nightAlpha,
                    smokeElapsedSec = fireElapsed,
                    flickerAngleRad = fireFlickerAngle,
                    dp = dp,
                )
            }
        }

        return bmp
    }

    private fun drawBackgroundMountains(
        canvas: Canvas,
        w: Float,
        lakeHorizonY: Float,
        h: Float,
        dp: Float,
        farColor: Int,
        nearColor: Int,
        snowColor: Int,
    ) {
        val baseLineY = lakeHorizonY + 2f * dp
        val farPaint = fillPaint(farColor)
        val snowPaint = fillPaint(snowColor)
        val nearPaint = fillPaint(nearColor)

        val farPeaks = arrayOf(
            Peak(w * 0.14f, h * 0.36f, -w * 0.08f, w * 0.38f, false),
            Peak(w * 0.48f, h * 0.27f, w * 0.22f, w * 0.74f, true),
            Peak(w * 0.84f, h * 0.31f, w * 0.58f, w * 1.08f, true),
        )

        for (pk in farPeaks) {
            val path = Path().apply {
                moveTo(pk.leftX, baseLineY)
                lineTo(pk.peakX, pk.peakY)
                lineTo(pk.rightX, baseLineY)
                close()
            }
            canvas.drawPath(path, farPaint)

            if (pk.hasSnow) {
                val snowRatio = 0.29f
                val slX = pk.peakX + (pk.leftX - pk.peakX) * snowRatio
                val slY = pk.peakY + (baseLineY - pk.peakY) * snowRatio
                val srX = pk.peakX + (pk.rightX - pk.peakX) * snowRatio
                val srY = pk.peakY + (baseLineY - pk.peakY) * snowRatio

                val snowPath = Path().apply {
                    moveTo(pk.peakX, pk.peakY)
                    lineTo(slX, slY)
                    lineTo(slX + (srX - slX) * 0.28f, slY - 4f * dp)
                    lineTo(slX + (srX - slX) * 0.52f, slY + 3f * dp)
                    lineTo(slX + (srX - slX) * 0.76f, slY - 3f * dp)
                    lineTo(srX, srY)
                    close()
                }
                canvas.drawPath(snowPath, snowPaint)
            }
        }

        val nearPeaks = arrayOf(
            Peak(w * 0.31f, h * 0.40f, w * 0.08f, w * 0.54f, false),
            Peak(w * 0.67f, h * 0.38f, w * 0.44f, w * 0.92f, false),
        )

        for (pk in nearPeaks) {
            val path = Path().apply {
                moveTo(pk.leftX, baseLineY)
                lineTo(pk.peakX, pk.peakY)
                lineTo(pk.rightX, baseLineY)
                close()
            }
            canvas.drawPath(path, nearPaint)
        }
    }

    private fun drawPineTree(
        canvas: Canvas,
        baseX: Float,
        baseY: Float,
        scale: Float,
        foliageColor: Int,
        trunkColor: Int,
        dp: Float,
    ) {
        val unit = scale * dp
        val trunkW = 4f * unit
        val trunkH = 7f * unit
        canvas.drawRect(
            baseX - trunkW / 2f,
            baseY - trunkH,
            baseX + trunkW / 2f,
            baseY,
            fillPaint(trunkColor),
        )

        val foliagePaint = fillPaint(foliageColor)
        val tiers = arrayOf(
            floatArrayOf(baseY - trunkH + 1f * unit, 13f * unit, 14f * unit),
            floatArrayOf(baseY - trunkH - 7f * unit, 10.5f * unit, 13f * unit),
            floatArrayOf(baseY - trunkH - 15f * unit, 7.5f * unit, 11f * unit),
        )
        for (tier in tiers) {
            val yBottom = tier[0]
            val halfW = tier[1]
            val tierH = tier[2]
            val path = Path().apply {
                moveTo(baseX - halfW, yBottom)
                lineTo(baseX, yBottom - tierH)
                lineTo(baseX + halfW, yBottom)
                close()
            }
            canvas.drawPath(path, foliagePaint)
        }
    }

    private fun drawCypressTree(
        canvas: Canvas,
        baseX: Float,
        baseY: Float,
        scale: Float,
        foliageColor: Int,
        trunkColor: Int,
        dp: Float,
    ) {
        val unit = scale * dp
        val trunkW = 3.2f * unit
        val trunkH = 6f * unit
        val bodyBottom = baseY - trunkH + 2f * unit
        val bodyTop = bodyBottom - 36f * unit
        val halfW = 7.5f * unit

        canvas.drawRect(
            baseX - trunkW / 2f,
            baseY - trunkH,
            baseX + trunkW / 2f,
            baseY,
            fillPaint(trunkColor),
        )

        val path = Path().apply {
            moveTo(baseX, bodyTop)
            quadTo(baseX + halfW * 1.25f, bodyBottom - 10f * unit, baseX + halfW * 0.75f, bodyBottom)
            lineTo(baseX - halfW * 0.75f, bodyBottom)
            quadTo(baseX - halfW * 1.25f, bodyBottom - 10f * unit, baseX, bodyTop)
            close()
        }
        canvas.drawPath(path, fillPaint(foliageColor))
    }

    private fun drawOakTree(
        canvas: Canvas,
        baseX: Float,
        baseY: Float,
        scale: Float,
        foliageColor: Int,
        trunkColor: Int,
        dp: Float,
    ) {
        val unit = scale * dp
        val trunkW = 4.2f * unit
        val trunkH = 10f * unit
        canvas.drawRect(
            baseX - trunkW / 2f,
            baseY - trunkH,
            baseX + trunkW / 2f,
            baseY,
            fillPaint(trunkColor),
        )

        val canopyY = baseY - trunkH - 7f * unit
        canvas.save()
        canvas.translate(baseX, canopyY)
        canvas.scale(unit, unit)
        canvas.drawPath(unitOakPath, fillPaint(foliageColor))
        canvas.restore()
    }

    private fun drawBroadleafTree(
        canvas: Canvas,
        baseX: Float,
        baseY: Float,
        scale: Float,
        foliageColor: Int,
        trunkColor: Int,
        dp: Float,
    ) {
        val unit = scale * dp
        val trunkW = 3.6f * unit
        val trunkH = 11f * unit
        canvas.drawRect(
            baseX - trunkW / 2f,
            baseY - trunkH,
            baseX + trunkW / 2f,
            baseY,
            fillPaint(trunkColor),
        )

        val ovalW = 21f * unit
        val ovalH = 27f * unit
        val centerY = baseY - trunkH - 9f * unit
        canvas.drawOval(
            RectF(
                baseX - ovalW / 2f,
                centerY - ovalH / 2f,
                baseX + ovalW / 2f,
                centerY + ovalH / 2f,
            ),
            fillPaint(foliageColor),
        )
    }

    private fun drawSimpleTent(
        canvas: Canvas,
        baseX: Float,
        baseY: Float,
        scale: Float,
        tentColor: Int,
        tentGlow: Float,
        dp: Float,
    ) {
        val unit = scale * dp
        val halfW = 15f * unit
        val tentH = 21f * unit
        val peakY = baseY - tentH

        val polePaint = strokePaint(c("#5D4037"), 1.6f * unit)
        canvas.drawLine(
            baseX - 3f * unit,
            peakY - 3.5f * unit,
            baseX + 2f * unit,
            peakY + 2f * unit,
            polePaint,
        )
        canvas.drawLine(
            baseX + 3f * unit,
            peakY - 3.5f * unit,
            baseX - 2f * unit,
            peakY + 2f * unit,
            polePaint,
        )

        val tentPath = Path().apply {
            moveTo(baseX - halfW, baseY)
            lineTo(baseX, peakY)
            lineTo(baseX + halfW, baseY)
            close()
        }
        canvas.drawPath(tentPath, fillPaint(tentColor))

        if (tentGlow > 0.1f) {
            canvas.drawCircle(
                baseX,
                baseY - tentH * 0.32f,
                11f * unit,
                fillPaint(withAlpha(c("#FFCA28"), 0.22f * tentGlow)),
            )
        }

        val flapColor = lerpColor(c("#261C1A"), c("#FFD54F"), tentGlow)
        val flapPath = Path().apply {
            moveTo(baseX - halfW * 0.34f, baseY)
            lineTo(baseX, baseY - tentH * 0.56f)
            lineTo(baseX + halfW * 0.34f, baseY)
            close()
        }
        canvas.drawPath(flapPath, fillPaint(flapColor))
    }

    private fun drawCampfire(
        canvas: Canvas,
        posX: Float,
        posY: Float,
        scale: Float,
        nightAlpha: Float,
        smokeElapsedSec: Float,
        flickerAngleRad: Float,
        dp: Float,
    ) {
        val unit = scale * dp

        // Night-only smoke puffs
        if (nightAlpha > 0f) {
            val puffsCount = 4
            val cycleDuration = 3.2f
            val smokePaint = fillPaint()
            for (i in 0 until puffsCount) {
                val life = (((smokeElapsedSec / cycleDuration) + 0.2f + (i.toFloat() / puffsCount)) % 1f + 1f) % 1f
                val rise = life * 28f * unit
                val driftX = sin(life * PI * 2.0 + 1.2).toFloat() * 4f * unit + (life * 6f * unit)
                val radius = (2f + life * 4f) * unit
                val alpha = sin(life * PI).toFloat().coerceIn(0f, 1f) * 0.45f * nightAlpha
                smokePaint.color = withAlpha(Color.WHITE, alpha)
                canvas.drawCircle(posX + driftX, posY - 4f * unit - rise, radius, smokePaint)
            }
        }

        val logPaint = strokePaint(c("#4E342E"), 2.4f * unit)
        canvas.drawLine(posX - 6f * unit, posY + 1f * unit, posX + 6f * unit, posY - 2f * unit, logPaint)
        canvas.drawLine(posX - 6f * unit, posY - 2f * unit, posX + 6f * unit, posY + 1f * unit, logPaint)

        if (nightAlpha > 0.05f) {
            val flicker = 0.85f + 0.15f * sin(flickerAngleRad.toDouble()).toFloat()
            canvas.drawCircle(
                posX,
                posY - 4f * unit,
                10f * unit * flicker,
                fillPaint(withAlpha(c("#FFA726"), 0.28f * nightAlpha)),
            )

            val flamePath = Path().apply {
                moveTo(posX - 3.5f * unit, posY - 1f * unit)
                quadTo(
                    posX,
                    posY - 11f * unit * flicker,
                    posX + 3.5f * unit,
                    posY - 1f * unit,
                )
                close()
            }
            canvas.drawPath(flamePath, fillPaint(withAlpha(c("#FF7043"), nightAlpha)))
        }
    }

    private fun drawContinuousMeteor(
        canvas: Canvas,
        elapsedSec: Float,
        periodSec: Float,
        activeFraction: Float,
        timeOffsetSec: Float,
        meteorVisibility: Float,
        startX: Float,
        startY: Float,
        endX: Float,
        endY: Float,
        dp: Float,
    ) {
        if (meteorVisibility <= 0.01f) return
        val cyclePos = (((elapsedSec + timeOffsetSec) % periodSec) + periodSec) % periodSec / periodSec
        drawMeteorCycle(
            canvas = canvas,
            cyclePos = cyclePos,
            activeFraction = activeFraction,
            meteorVisibility = meteorVisibility,
            startX = startX,
            startY = startY,
            endX = endX,
            endY = endY,
            dp = dp,
        )
    }

    private fun drawMeteorCycle(
        canvas: Canvas,
        cyclePos: Float,
        activeFraction: Float,
        meteorVisibility: Float,
        startX: Float,
        startY: Float,
        endX: Float,
        endY: Float,
        dp: Float,
    ) {
        if (meteorVisibility <= 0.01f || cyclePos > activeFraction) return

        val localProgress = cyclePos / activeFraction
        val opacity = sin(localProgress * PI).toFloat().coerceIn(0f, 1f) * meteorVisibility
        if (opacity <= 0.001f) return

        val headX = startX + (endX - startX) * localProgress
        val headY = startY + (endY - startY) * localProgress
        val tailT = (localProgress - 0.30f).coerceIn(0f, 1f)
        val tailX = startX + (endX - startX) * tailT
        val tailY = startY + (endY - startY) * tailT

        val streakPaint = strokePaint(Color.WHITE, 2.5f * dp).apply {
            shader = LinearGradient(
                tailX,
                tailY,
                headX,
                headY,
                intArrayOf(
                    withAlpha(Color.WHITE, 0f),
                    withAlpha(c("#80DEEA"), opacity * 0.9f),
                    withAlpha(Color.WHITE, opacity),
                ),
                null,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawLine(tailX, tailY, headX, headY, streakPaint)
        canvas.drawCircle(headX, headY, 2.4f * dp, fillPaint(withAlpha(Color.WHITE, opacity)))
    }

    private fun drawFlatCloud(
        canvas: Canvas,
        posX: Float,
        posY: Float,
        scale: Float,
        color: Int,
        dp: Float,
    ) {
        val unit = scale * dp
        canvas.save()
        canvas.translate(posX, posY)
        canvas.scale(unit, unit)
        canvas.drawPath(unitCloudPath, fillPaint(color))
        canvas.restore()
    }

    private fun fillPaint(color: Int = Color.BLACK) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.FILL
        this.color = color
    }

    private fun strokePaint(color: Int, strokeWidthPx: Float) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
        strokeWidth = strokeWidthPx
        this.color = color
    }

    private fun withAlpha(color: Int, alphaFraction: Float): Int {
        val a = (alphaFraction.coerceIn(0f, 1f) * 255f + 0.5f).toInt().coerceIn(0, 255)
        return Color.argb(a, Color.red(color), Color.green(color), Color.blue(color))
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
        return Color.argb(
            (Color.alpha(a) + (Color.alpha(b) - Color.alpha(a)) * u + 0.5f).toInt().coerceIn(0, 255),
            (Color.red(a) + (Color.red(b) - Color.red(a)) * u + 0.5f).toInt().coerceIn(0, 255),
            (Color.green(a) + (Color.green(b) - Color.green(a)) * u + 0.5f).toInt().coerceIn(0, 255),
            (Color.blue(a) + (Color.blue(b) - Color.blue(a)) * u + 0.5f).toInt().coerceIn(0, 255),
        )
    }

    private fun c(hex: String): Int = Color.parseColor(hex)
}
