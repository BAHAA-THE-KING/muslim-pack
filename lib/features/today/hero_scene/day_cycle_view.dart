import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Linear day-cycle progress from local clock time.
///
/// `00:00:00` maps to `0` (Midnight) and `23:59:59` maps to `99` (Night).
int dayCycleProgress([DateTime? now]) {
  final local = (now ?? DateTime.now()).toLocal();
  final seconds = local.hour * 3600 + local.minute * 60 + local.second;
  return ((seconds * 100) ~/ 86400).clamp(0, 99);
}

/// Text/icon colour for content overlaid on the sky portion of the scene.
Color dayCycleForeground(int progress) => Colors.white;

/// Soft dual drop shadow so white text stays crisp over sky, clouds, or snow
/// without tinting or washing out the underlying scene colours.
const List<Shadow> dayCycleTextShadows = [
  Shadow(
    color: Color(0xA6000000),
    blurRadius: 8,
    offset: Offset(0, 1.5),
  ),
  Shadow(
    color: Color(0x59000000),
    blurRadius: 2,
    offset: Offset(0, 0.5),
  ),
];

/// All 8 named phases of the day mapped to exact 0–99 step ranges (0 = Midnight).
enum DayPhase {
  midnight('Midnight', 0, 6, 0),
  lateNight('Late Night', 7, 15, 11),
  dawn('Dawn', 16, 29, 20),
  morning('Morning', 30, 44, 36),
  afternoon('Afternoon', 45, 62, 52),
  lateAfternoon('Late Afternoon', 63, 74, 68),
  sunsetEvening('Sunset / Evening', 75, 83, 78),
  night('Night', 84, 99, 90);

  final String label;
  final int start;
  final int end;
  final int sampleStep;

  const DayPhase(this.label, this.start, this.end, this.sampleStep);

  static DayPhase fromStep(int progress) {
    final step = ((progress % 100) + 100) % 100;
    for (final phase in DayPhase.values) {
      if (step >= phase.start && step <= phase.end) {
        return phase;
      }
    }
    return DayPhase.midnight;
  }
}

class DayCycleView extends StatefulWidget {
  /// Time of day from 0 (Midnight) to 99 (23:59).
  final int progress;
  final BorderRadiusGeometry borderRadius;
  final bool animated;

  const DayCycleView({
    super.key,
    required this.progress,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.animated = true,
  });

  @override
  State<DayCycleView> createState() => _DayCycleViewState();
}

class _DayCycleViewState extends State<DayCycleView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _elapsedSec = ValueNotifier(0.0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _elapsedSec.value = elapsed.inMicroseconds / 1000000.0;
    });
  }

  void _syncTicker() {
    final shouldAnimate =
        widget.animated && !MediaQuery.disableAnimationsOf(context);
    if (shouldAnimate) {
      if (!_ticker.isActive) {
        _ticker.start();
      }
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant DayCycleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animated != widget.animated) {
      _syncTicker();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _elapsedSec.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = ((widget.progress % 100) + 100) % 100;
    final dayT = step / 100.0;

    Widget scene = RepaintBoundary(
      child: CustomPaint(
        painter: DayCyclePainter(
          dayT: dayT,
          step: step,
          elapsed: _elapsedSec,
        ),
        size: Size.infinite,
      ),
    );

    if (widget.borderRadius != BorderRadius.zero) {
      scene = ClipRRect(
        borderRadius: widget.borderRadius,
        child: scene,
      );
    }

    return SizedBox.expand(child: scene);
  }
}

enum _PropKind { pine, cypress, oak, golden, tent1, tent2, fire }

class _SceneProp {
  final _PropKind kind;
  final double x;
  final double y;
  final double scale;

  const _SceneProp(this.kind, this.x, this.y, this.scale);
}

class DayCyclePainter extends CustomPainter {
  final double dayT;
  final int step;
  final ValueNotifier<double>? elapsed;
  final double _elapsedSec;

  DayCyclePainter({
    required this.dayT,
    required this.step,
    double elapsedSec = 0.0,
    this.elapsed,
  }) : _elapsedSec = elapsedSec,
       super(repaint: elapsed);

  double get elapsedSec => elapsed?.value ?? _elapsedSec;

  // Seamless 0..99 color stops anchored at 0 = Midnight (0.0 and 1.0 are identical)
  static const List<double> _stops = [0.0, 0.16, 0.46, 0.78, 1.0];

  static const List<Color> _skyTopColors = [
    Color(0xFF090D1A), // Step 0:  MIDNIGHT
    Color(0xFF4A90E2), // Step 16: DAWN
    Color(0xFF1E88E5), // Step 46: AFTERNOON
    Color(0xFF2C1E4A), // Step 78: SUNSET_EVENING
    Color(0xFF090D1A), // Step 100 -> 0: MIDNIGHT
  ];

  static const List<Color> _skyBottomColors = [
    Color(0xFF1A2342),
    Color(0xFFFFB787),
    Color(0xFF81D4FA),
    Color(0xFFFF7043),
    Color(0xFF1A2342),
  ];

  static const List<Color> _mountainFarColors = [
    Color(0xFF141D36),
    Color(0xFF7B8FB2),
    Color(0xFF6495C4),
    Color(0xFF583866),
    Color(0xFF141D36),
  ];

  static const List<Color> _mountainNearColors = [
    Color(0xFF0F162B),
    Color(0xFF5C7398),
    Color(0xFF4A7AA8),
    Color(0xFF442A54),
    Color(0xFF0F162B),
  ];

  static const List<Color> _snowCapColors = [
    Color(0xFF7D91B9),
    Color(0xFFFFF3EC),
    Color(0xFFFFFFFF),
    Color(0xFFEBB9C3),
    Color(0xFF7D91B9),
  ];

  static const List<Color> _frontHillColors = [
    Color(0xFF0D1324),
    Color(0xFF2E5A44),
    Color(0xFF2E7D32),
    Color(0xFF281B30),
    Color(0xFF0D1324),
  ];

  static const List<Color> _waterColors = [
    Color(0xFF0F1B33),
    Color(0xFF4FC3F7),
    Color(0xFF039BE5),
    Color(0xFF5E356B),
    Color(0xFF0F1B33),
  ];

  static const List<Color> _tentPrimaryColors = [
    Color(0xFF483038),
    Color(0xFFEE8252),
    Color(0xFFF5915C),
    Color(0xFFA8564A),
    Color(0xFF483038),
  ];

  static const List<Color> _tentSecondaryColors = [
    Color(0xFF4C484C),
    Color(0xFFEBDAB2),
    Color(0xFFF8EAC6),
    Color(0xFFAC9884),
    Color(0xFF4C484C),
  ];

  static const List<Color> _pineColors = [
    Color(0xFF070B14),
    Color(0xFF1E4231),
    Color(0xFF1B5E20),
    Color(0xFF1C1224),
    Color(0xFF070B14),
  ];

  static const List<Color> _cypressColors = [
    Color(0xFF0A101C),
    Color(0xFF2A5842),
    Color(0xFF267648),
    Color(0xFF241A30),
    Color(0xFF0A101C),
  ];

  static const List<Color> _oakColors = [
    Color(0xFF0E1620),
    Color(0xFF447A44),
    Color(0xFF4C9C44),
    Color(0xFF382634),
    Color(0xFF0E1620),
  ];

  static const List<Color> _goldenTreeColors = [
    Color(0xFF221A20),
    Color(0xFFB28A3E),
    Color(0xFFCC9A3A),
    Color(0xFF764234),
    Color(0xFF221A20),
  ];

  static const List<Color> _trunkColors = [
    Color(0xFF100C10),
    Color(0xFF3E2723),
    Color(0xFF482D26),
    Color(0xFF2C1A1C),
    Color(0xFF100C10),
  ];

  static const List<_SceneProp> _sceneProps = [
    // Upper shoreline band
    _SceneProp(_PropKind.cypress, 0.03, 0.705, 0.82),
    _SceneProp(_PropKind.oak, 0.11, 0.700, 0.76),
    _SceneProp(_PropKind.pine, 0.22, 0.708, 0.75),
    _SceneProp(_PropKind.golden, 0.31, 0.725, 0.72),
    _SceneProp(_PropKind.cypress, 0.39, 0.758, 0.72),

    // Upper-mid meadow & Tents
    _SceneProp(_PropKind.tent1, 0.15, 0.755, 1.12),
    _SceneProp(_PropKind.oak, 0.25, 0.752, 0.80),
    _SceneProp(_PropKind.tent2, 0.33, 0.782, 0.92),
    _SceneProp(_PropKind.pine, 0.47, 0.808, 0.74),

    // Campfire & Center meadow dispersion
    _SceneProp(_PropKind.fire, 0.235, 0.805, 0.95),
    _SceneProp(_PropKind.pine, 0.06, 0.815, 0.95),
    _SceneProp(_PropKind.golden, 0.14, 0.845, 0.88),
    _SceneProp(_PropKind.cypress, 0.39, 0.842, 0.86),
    _SceneProp(_PropKind.oak, 0.56, 0.858, 0.76),

    // Deep lower foreground meadow
    _SceneProp(_PropKind.oak, 0.03, 0.920, 1.05),
    _SceneProp(_PropKind.cypress, 0.10, 0.955, 1.00),
    _SceneProp(_PropKind.pine, 0.21, 0.915, 1.02),
    _SceneProp(_PropKind.golden, 0.29, 0.950, 0.96),
    _SceneProp(_PropKind.oak, 0.36, 0.910, 0.92),
    _SceneProp(_PropKind.pine, 0.46, 0.945, 0.95),
    _SceneProp(_PropKind.golden, 0.55, 0.925, 0.85),
    _SceneProp(_PropKind.cypress, 0.65, 0.915, 0.82),
    _SceneProp(_PropKind.pine, 0.74, 0.940, 0.84),
    _SceneProp(_PropKind.oak, 0.84, 0.925, 0.80),
    _SceneProp(_PropKind.golden, 0.93, 0.915, 0.78),
  ];

  static final List<_SceneProp> _sortedProps = List<_SceneProp>.unmodifiable(
    List<_SceneProp>.of(_sceneProps)..sort((a, b) => a.y.compareTo(b.y)),
  );

  Color _sampleColor(List<Color> colors, double u) {
    for (int i = 0; i < _stops.length - 1; i++) {
      if (u >= _stops[i] && u <= _stops[i + 1]) {
        final localT = (u - _stops[i]) / (_stops[i + 1] - _stops[i]);
        return Color.lerp(colors[i], colors[i + 1], localT)!;
      }
    }
    return colors.first;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final lakeHorizonY = h * 0.62;

    final topColor = _sampleColor(_skyTopColors, dayT);
    final bottomColor = _sampleColor(_skyBottomColors, dayT);

    // 1. Sky Gradient
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, bottomColor],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    // Night factor: NIGHT (84..99) -> MIDNIGHT (0..6) -> LATE_NIGHT (7..15)
    double nightAlpha = 0.0;
    if (step >= 84 || step <= 15) {
      if (step >= 84 && step < 92) {
        nightAlpha = (step - 84) / 8.0;
      } else if (step > 8 && step <= 15) {
        nightAlpha = (16 - step) / 8.0;
      } else {
        nightAlpha = 1.0;
      }
    }

    // Stars: NIGHT (84..99) and MIDNIGHT (0..6), disappear in LATE_NIGHT (after 6)
    double starAlpha = 0.0;
    if (step >= 84 || step <= 6) {
      if (step >= 84 && step < 89) {
        starAlpha = (step - 84) / 5.0;
      } else if (step > 3 && step <= 6) {
        starAlpha = (6 - step) / 3.0;
      } else {
        starAlpha = 1.0;
      }
    }

    // Meteors: NIGHT (86..99) and MIDNIGHT (0..6)
    double meteorVisibility = 0.0;
    if (step >= 86 || step <= 6) {
      if (step >= 86 && step < 89) {
        meteorVisibility = (step - 86) / 3.0;
      } else if (step > 3 && step <= 6) {
        meteorVisibility = (6 - step) / 3.0;
      } else {
        meteorVisibility = 1.0;
      }
    }

    // Clouds: hidden from 76..99 through 0..6, visible 11..71
    double cloudVisibility = 1.0;
    if (step >= 76 || step <= 6) {
      cloudVisibility = 0.0;
    } else if (step > 71 && step < 76) {
      cloudVisibility = (76 - step) / 5.0;
    } else if (step > 6 && step < 11) {
      cloudVisibility = (step - 6) / 5.0;
    }

    // Tent Lantern Glow: active 72..99 and 0..14
    double tentGlow = 0.0;
    if (step >= 72 || step <= 14) {
      if (step >= 72 && step < 80) {
        tentGlow = (step - 72) / 8.0;
      } else if (step > 8 && step <= 14) {
        tentGlow = (14 - step) / 6.0;
      } else {
        tentGlow = 1.0;
      }
    }

    // 2. Continuously Twinkling Stars
    if (starAlpha > 0) {
      const starCoords = [
        Offset(0.08, 0.12),
        Offset(0.24, 0.20),
        Offset(0.36, 0.09),
        Offset(0.54, 0.16),
        Offset(0.68, 0.10),
        Offset(0.88, 0.18),
        Offset(0.18, 0.28),
        Offset(0.76, 0.24),
      ];
      for (int i = 0; i < starCoords.length; i++) {
        final twinkle = 0.55 + 0.45 * math.sin(elapsedSec * 3.2 + i * 1.7);
        final radius = (i % 2 == 0 ? 2.3 : 1.6) * (0.8 + 0.2 * twinkle);
        canvas.drawCircle(
          Offset(starCoords[i].dx * w, starCoords[i].dy * h),
          radius,
          Paint()..color = Colors.white.withValues(alpha: starAlpha * twinkle),
        );
      }
    }

    // 3. Shooting Meteors (86..99 and 0..6)
    _drawContinuousMeteor(
      canvas: canvas,
      periodSec: 4.2,
      activeFraction: 0.26,
      timeOffsetSec: 0.4,
      meteorVisibility: meteorVisibility,
      start: Offset(w * 0.78, h * 0.07),
      end: Offset(w * 0.32, h * 0.36),
    );
    _drawContinuousMeteor(
      canvas: canvas,
      periodSec: 5.5,
      activeFraction: 0.22,
      timeOffsetSec: 2.3,
      meteorVisibility: meteorVisibility,
      start: Offset(w * 0.92, h * 0.12),
      end: Offset(w * 0.48, h * 0.40),
    );

    double? reflectionX;
    Color? reflectionColor;

    // 4. Sun Arc (DAWN 16 -> SUNSET 86)
    if (step >= 16 && step <= 86) {
      final sunNorm = (step - 16) / 70.0;
      final sunX = w * (0.12 + sunNorm * 0.76);
      final sunY = h * (0.64 - math.sin(sunNorm * math.pi) * 0.48);
      reflectionX = sunX;
      reflectionColor = const Color(0xFFFFEB3B).withValues(alpha: 0.45);

      canvas.drawCircle(
        Offset(sunX, sunY),
        34,
        Paint()..color = const Color(0xFFFFEB3B).withValues(alpha: 0.25),
      );
      canvas.drawCircle(
        Offset(sunX, sunY),
        20,
        Paint()..color = const Color(0xFFFFD54F),
      );
    }

    // 5. Crescent Moon Arc (NIGHT 84 -> MIDNIGHT 0 -> DAWN 16)
    if (step >= 84 || step <= 16) {
      final moonStep = step >= 84 ? (step - 84) : (step + 16);
      final moonNorm = moonStep / 32.0;
      final moonX = w * (0.18 + moonNorm * 0.64);
      final moonY = h * (0.64 - math.sin(moonNorm * math.pi) * 0.46);
      reflectionX = moonX;
      reflectionColor = Colors.white.withValues(alpha: 0.35);

      canvas.drawCircle(
        Offset(moonX, moonY),
        17,
        Paint()..color = const Color(0xFFF4F6F0),
      );
      canvas.drawCircle(
        Offset(moonX + 6, moonY - 4),
        14,
        Paint()..color = topColor,
      );
    }

    // 6. Continuously Drifting Bubbly Flat Clouds
    final cloudAlpha = cloudVisibility * 0.88;
    if (cloudAlpha > 0.01) {
      final cloudPaint = Paint()
        ..color = Colors.white.withValues(alpha: cloudAlpha);
      final cloudTrack = w + 160.0;
      final cloudShift1 = ((elapsedSec * 18.0) % cloudTrack) - 80.0;
      final cloudShift2 =
          (((elapsedSec * 13.0) + cloudTrack * 0.52) % cloudTrack) - 80.0;
      _drawFlatCloud(canvas, Offset(cloudShift1, h * 0.18), 1.0, cloudPaint);
      _drawFlatCloud(canvas, Offset(cloudShift2, h * 0.27), 0.75, cloudPaint);
    }

    // 7. Mountains Beyond the Lake (only tallest peaks have snow)
    _drawBackgroundMountains(canvas, w, lakeHorizonY, h);

    // 8. Lake / River Basin
    canvas.drawRect(
      Rect.fromLTWH(0, lakeHorizonY, w, h - lakeHorizonY),
      Paint()..color = _sampleColor(_waterColors, dayT),
    );

    // 9. Continuously Shimmering Sun/Moon Reflection & Ripples on the Lake
    if (reflectionX != null && reflectionColor != null) {
      final shimmerPaint = Paint()
        ..color = reflectionColor
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round;

      const ripples = [
        (dy: 0.67, halfW: 18.0, phase: 0.0),
        (dy: 0.71, halfW: 26.0, phase: 1.5),
        (dy: 0.75, halfW: 14.0, phase: 3.1),
        (dy: 0.79, halfW: 22.0, phase: 4.7),
      ];

      for (final r in ripples) {
        final sway = math.sin(elapsedSec * 2.4 + r.phase) * 4.5;
        final pulse = 0.82 + 0.18 * math.cos(elapsedSec * 2.4 + r.phase);
        canvas.drawLine(
          Offset(reflectionX - r.halfW * pulse + sway, h * r.dy),
          Offset(reflectionX + r.halfW * pulse + sway, h * r.dy),
          shimmerPaint,
        );
      }
    }

    final drift = math.sin(elapsedSec * 1.5) * 9.0;
    final ambientRipplePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.52 + drift, h * 0.70),
      Offset(w * 0.60 + drift, h * 0.70),
      ambientRipplePaint,
    );
    canvas.drawLine(
      Offset(w * 0.68 - drift, h * 0.77),
      Offset(w * 0.77 - drift, h * 0.77),
      ambientRipplePaint,
    );

    // 10. Foreground Left Peninsula / Shore
    final frontShore = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.69)
      ..quadraticBezierTo(w * 0.25, h * 0.67, w * 0.42, h * 0.77)
      ..quadraticBezierTo(w * 0.56, h * 0.85, w * 0.74, h * 0.87)
      ..quadraticBezierTo(w * 0.90, h * 0.89, w, h * 0.84)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      frontShore,
      Paint()..color = _sampleColor(_frontHillColors, dayT),
    );

    // 11. Depth-Sorted Distributed Woodland, Tents & Night Campfire
    final tentPrimary = _sampleColor(_tentPrimaryColors, dayT);
    final tentSecondary = _sampleColor(_tentSecondaryColors, dayT);
    final pineCol = _sampleColor(_pineColors, dayT);
    final cypressCol = _sampleColor(_cypressColors, dayT);
    final oakCol = _sampleColor(_oakColors, dayT);
    final goldenCol = _sampleColor(_goldenTreeColors, dayT);
    final trunkCol = _sampleColor(_trunkColors, dayT);

    for (final p in _sortedProps) {
      final pos = Offset(w * p.x, h * p.y);
      switch (p.kind) {
        case _PropKind.pine:
          _drawPineTree(canvas, pos, p.scale, pineCol, trunkCol);
        case _PropKind.cypress:
          _drawCypressTree(canvas, pos, p.scale, cypressCol, trunkCol);
        case _PropKind.oak:
          _drawOakTree(canvas, pos, p.scale, oakCol, trunkCol);
        case _PropKind.golden:
          _drawBroadleafTree(canvas, pos, p.scale, goldenCol, trunkCol);
        case _PropKind.tent1:
          _drawSimpleTent(canvas, pos, p.scale, tentPrimary, tentGlow);
        case _PropKind.tent2:
          _drawSimpleTent(canvas, pos, p.scale, tentSecondary, tentGlow);
        case _PropKind.fire:
          _drawCampfire(canvas, pos, p.scale, nightAlpha);
      }
    }
  }

  void _drawBackgroundMountains(
    Canvas canvas,
    double w,
    double lakeHorizonY,
    double h,
  ) {
    final farColor = _sampleColor(_mountainFarColors, dayT);
    final nearColor = _sampleColor(_mountainNearColors, dayT);
    final snowColor = _sampleColor(_snowCapColors, dayT);
    final baseLineY = lakeHorizonY + 2.0;

    final farPeaks = [
      (
        peakX: w * 0.14,
        peakY: h * 0.36,
        leftX: -w * 0.08,
        rightX: w * 0.38,
        hasSnow: false,
      ),
      (
        peakX: w * 0.48,
        peakY: h * 0.27,
        leftX: w * 0.22,
        rightX: w * 0.74,
        hasSnow: true,
      ),
      (
        peakX: w * 0.84,
        peakY: h * 0.31,
        leftX: w * 0.58,
        rightX: w * 1.08,
        hasSnow: true,
      ),
    ];

    for (final pk in farPeaks) {
      final mountainPath = Path()
        ..moveTo(pk.leftX, baseLineY)
        ..lineTo(pk.peakX, pk.peakY)
        ..lineTo(pk.rightX, baseLineY)
        ..close();
      canvas.drawPath(mountainPath, Paint()..color = farColor);

      if (pk.hasSnow) {
        const snowRatio = 0.29;
        final slX = pk.peakX + (pk.leftX - pk.peakX) * snowRatio;
        final slY = pk.peakY + (baseLineY - pk.peakY) * snowRatio;
        final srX = pk.peakX + (pk.rightX - pk.peakX) * snowRatio;
        final srY = pk.peakY + (baseLineY - pk.peakY) * snowRatio;

        final snowPath = Path()
          ..moveTo(pk.peakX, pk.peakY)
          ..lineTo(slX, slY)
          ..lineTo(slX + (srX - slX) * 0.28, slY - 4)
          ..lineTo(slX + (srX - slX) * 0.52, slY + 3)
          ..lineTo(slX + (srX - slX) * 0.76, slY - 3)
          ..lineTo(srX, srY)
          ..close();
        canvas.drawPath(snowPath, Paint()..color = snowColor);
      }
    }

    final nearPeaks = [
      (peakX: w * 0.31, peakY: h * 0.40, leftX: w * 0.08, rightX: w * 0.54),
      (peakX: w * 0.67, peakY: h * 0.38, leftX: w * 0.44, rightX: w * 0.92),
    ];

    for (final pk in nearPeaks) {
      final path = Path()
        ..moveTo(pk.leftX, baseLineY)
        ..lineTo(pk.peakX, pk.peakY)
        ..lineTo(pk.rightX, baseLineY)
        ..close();
      canvas.drawPath(path, Paint()..color = nearColor);
    }
  }

  void _drawPineTree(
    Canvas canvas,
    Offset base,
    double scale,
    Color foliageColor,
    Color trunkColor,
  ) {
    final trunkW = 4.0 * scale;
    final trunkH = 7.0 * scale;
    canvas.drawRect(
      Rect.fromLTWH(base.dx - trunkW / 2, base.dy - trunkH, trunkW, trunkH),
      Paint()..color = trunkColor,
    );

    final paint = Paint()..color = foliageColor;
    final tiers = [
      (
        yBottom: base.dy - trunkH + 1 * scale,
        halfW: 13.0 * scale,
        h: 14.0 * scale,
      ),
      (
        yBottom: base.dy - trunkH - 7 * scale,
        halfW: 10.5 * scale,
        h: 13.0 * scale,
      ),
      (
        yBottom: base.dy - trunkH - 15 * scale,
        halfW: 7.5 * scale,
        h: 11.0 * scale,
      ),
    ];
    for (final t in tiers) {
      final path = Path()
        ..moveTo(base.dx - t.halfW, t.yBottom)
        ..lineTo(base.dx, t.yBottom - t.h)
        ..lineTo(base.dx + t.halfW, t.yBottom)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  void _drawCypressTree(
    Canvas canvas,
    Offset base,
    double scale,
    Color foliageColor,
    Color trunkColor,
  ) {
    final trunkW = 3.2 * scale;
    final trunkH = 6.0 * scale;
    final bodyBottom = base.dy - trunkH + 2 * scale;
    final bodyTop = bodyBottom - 36 * scale;
    final halfW = 7.5 * scale;

    canvas.drawRect(
      Rect.fromLTWH(base.dx - trunkW / 2, base.dy - trunkH, trunkW, trunkH),
      Paint()..color = trunkColor,
    );

    final path = Path()
      ..moveTo(base.dx, bodyTop)
      ..quadraticBezierTo(
        base.dx + halfW * 1.25,
        bodyBottom - 10 * scale,
        base.dx + halfW * 0.75,
        bodyBottom,
      )
      ..lineTo(base.dx - halfW * 0.75, bodyBottom)
      ..quadraticBezierTo(
        base.dx - halfW * 1.25,
        bodyBottom - 10 * scale,
        base.dx,
        bodyTop,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = foliageColor);
  }

  void _drawOakTree(
    Canvas canvas,
    Offset base,
    double scale,
    Color foliageColor,
    Color trunkColor,
  ) {
    final trunkW = 4.2 * scale;
    final trunkH = 10.0 * scale;
    canvas.drawRect(
      Rect.fromLTWH(base.dx - trunkW / 2, base.dy - trunkH, trunkW, trunkH),
      Paint()..color = trunkColor,
    );

    final canopyY = base.dy - trunkH - 7 * scale;
    canvas.save();
    canvas.translate(base.dx, canopyY);
    canvas.scale(scale);
    canvas.drawPath(_unitOakPath, Paint()..color = foliageColor);
    canvas.restore();
  }

  void _drawBroadleafTree(
    Canvas canvas,
    Offset base,
    double scale,
    Color foliageColor,
    Color trunkColor,
  ) {
    final trunkW = 3.6 * scale;
    final trunkH = 11.0 * scale;
    canvas.drawRect(
      Rect.fromLTWH(base.dx - trunkW / 2, base.dy - trunkH, trunkW, trunkH),
      Paint()..color = trunkColor,
    );

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(base.dx, base.dy - trunkH - 9 * scale),
        width: 21.0 * scale,
        height: 27.0 * scale,
      ),
      Paint()..color = foliageColor,
    );
  }

  void _drawSimpleTent(
    Canvas canvas,
    Offset base,
    double scale,
    Color tentColor,
    double tentGlow,
  ) {
    final halfW = 15.0 * scale;
    final tentH = 21.0 * scale;
    final peakY = base.dy - tentH;

    final polePaint = Paint()
      ..color = const Color(0xFF5D4037)
      ..strokeWidth = 1.6 * scale
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(base.dx - 3 * scale, peakY - 3.5 * scale),
      Offset(base.dx + 2 * scale, peakY + 2 * scale),
      polePaint,
    );
    canvas.drawLine(
      Offset(base.dx + 3 * scale, peakY - 3.5 * scale),
      Offset(base.dx - 2 * scale, peakY + 2 * scale),
      polePaint,
    );

    final tentPath = Path()
      ..moveTo(base.dx - halfW, base.dy)
      ..lineTo(base.dx, peakY)
      ..lineTo(base.dx + halfW, base.dy)
      ..close();
    canvas.drawPath(tentPath, Paint()..color = tentColor);

    if (tentGlow > 0.1) {
      canvas.drawCircle(
        Offset(base.dx, base.dy - tentH * 0.32),
        11.0 * scale,
        Paint()
          ..color = const Color(0xFFFFCA28).withValues(alpha: 0.22 * tentGlow),
      );
    }

    final flapColor = Color.lerp(
      const Color(0xFF261C1A),
      const Color(0xFFFFD54F),
      tentGlow,
    )!;
    final flapPath = Path()
      ..moveTo(base.dx - halfW * 0.34, base.dy)
      ..lineTo(base.dx, base.dy - tentH * 0.56)
      ..lineTo(base.dx + halfW * 0.34, base.dy)
      ..close();
    canvas.drawPath(flapPath, Paint()..color = flapColor);
  }

  void _drawCampfire(
    Canvas canvas,
    Offset pos,
    double scale,
    double nightAlpha,
  ) {
    // Night-only smoke puffs
    if (nightAlpha > 0) {
      const int puffsCount = 4;
      const double cycleDuration = 3.2;
      for (int i = 0; i < puffsCount; i++) {
        final life =
            ((elapsedSec / cycleDuration) + 0.2 + (i / puffsCount)) % 1.0;
        final rise = life * 28.0 * scale;
        final driftX =
            math.sin(life * math.pi * 2 + 1.2) * 4.0 * scale +
            (life * 6.0 * scale);
        final radius = (2.0 + life * 4.0) * scale;
        final alpha =
            math.sin(life * math.pi).clamp(0.0, 1.0) * 0.45 * nightAlpha;

        canvas.drawCircle(
          Offset(pos.dx + driftX, pos.dy - 4 * scale - rise),
          radius,
          Paint()..color = Colors.white.withValues(alpha: alpha),
        );
      }
    }

    final logPaint = Paint()
      ..color = const Color(0xFF4E342E)
      ..strokeWidth = 2.4 * scale
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(pos.dx - 6 * scale, pos.dy + 1 * scale),
      Offset(pos.dx + 6 * scale, pos.dy - 2 * scale),
      logPaint,
    );
    canvas.drawLine(
      Offset(pos.dx - 6 * scale, pos.dy - 2 * scale),
      Offset(pos.dx + 6 * scale, pos.dy + 1 * scale),
      logPaint,
    );

    if (nightAlpha > 0.05) {
      final flicker = 0.85 + 0.15 * math.sin(elapsedSec * 12.0);
      canvas.drawCircle(
        Offset(pos.dx, pos.dy - 4 * scale),
        10.0 * scale * flicker,
        Paint()
          ..color = const Color(0xFFFFA726).withValues(alpha: 0.28 * nightAlpha),
      );

      final flamePath = Path()
        ..moveTo(pos.dx - 3.5 * scale, pos.dy - 1 * scale)
        ..quadraticBezierTo(
          pos.dx,
          pos.dy - 11.0 * scale * flicker,
          pos.dx + 3.5 * scale,
          pos.dy - 1 * scale,
        )
        ..close();
      canvas.drawPath(
        flamePath,
        Paint()..color = const Color(0xFFFF7043).withValues(alpha: nightAlpha),
      );
    }
  }

  void _drawContinuousMeteor({
    required Canvas canvas,
    required double periodSec,
    required double activeFraction,
    required double timeOffsetSec,
    required double meteorVisibility,
    required Offset start,
    required Offset end,
  }) {
    if (meteorVisibility <= 0.01) return;

    final cyclePos = ((elapsedSec + timeOffsetSec) % periodSec) / periodSec;
    if (cyclePos > activeFraction) return;

    final localProgress = cyclePos / activeFraction;
    final opacity =
        math.sin(localProgress * math.pi).clamp(0.0, 1.0) * meteorVisibility;
    if (opacity <= 0.001) return;

    final head = Offset.lerp(start, end, localProgress)!;
    final tailT = (localProgress - 0.30).clamp(0.0, 1.0);
    final tail = Offset.lerp(start, end, tailT)!;

    final streakPaint = Paint()
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0.0),
          const Color(0xFF80DEEA).withValues(alpha: opacity * 0.9),
          Colors.white.withValues(alpha: opacity),
        ],
      ).createShader(Rect.fromPoints(tail, head));

    canvas.drawLine(tail, head, streakPaint);
    canvas.drawCircle(
      head,
      2.4,
      Paint()..color = Colors.white.withValues(alpha: opacity),
    );
  }

  void _drawFlatCloud(Canvas canvas, Offset pos, double scale, Paint paint) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(scale);
    canvas.drawPath(_unitCloudPath, paint);
    canvas.restore();
  }

  static final Path _unitOakPath = _buildUnitOakPath();
  static final Path _unitCloudPath = _buildUnitCloudPath();

  static Path _buildUnitOakPath() {
    const puffs = [
      (dx: -7.5, dy: 2.0, r: 8.5),
      (dx: 7.5, dy: 2.0, r: 8.5),
      (dx: 0.0, dy: -6.0, r: 10.5),
      (dx: -4.5, dy: -2.0, r: 8.0),
      (dx: 4.5, dy: -2.0, r: 8.0),
    ];
    var oakPath = Path();
    for (final p in puffs) {
      final bubble = Path()
        ..addOval(
          Rect.fromCircle(
            center: Offset(p.dx, p.dy),
            radius: p.r,
          ),
        );
      oakPath = Path.combine(PathOperation.union, oakPath, bubble);
    }
    return oakPath;
  }

  static Path _buildUnitCloudPath() {
    const puffs = [
      (dx: -24.0, dy: 2.0, r: 11.0),
      (dx: -12.0, dy: -5.0, r: 15.0),
      (dx: 2.0, dy: -9.0, r: 18.0),
      (dx: 16.0, dy: -4.0, r: 14.0),
      (dx: 26.0, dy: 3.0, r: 10.0),
    ];

    var cloudPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: const Offset(1.0, 6.0),
            width: 52.0,
            height: 14.0,
          ),
          const Radius.circular(7.0),
        ),
      );

    for (final puff in puffs) {
      final bubble = Path()
        ..addOval(
          Rect.fromCircle(
            center: Offset(puff.dx, puff.dy),
            radius: puff.r,
          ),
        );
      cloudPath = Path.combine(PathOperation.union, cloudPath, bubble);
    }
    return cloudPath;
  }

  @override
  bool shouldRepaint(covariant DayCyclePainter oldDelegate) =>
      oldDelegate.step != step ||
      oldDelegate.dayT != dayT ||
      (elapsed == null && oldDelegate.elapsedSec != elapsedSec);
}
