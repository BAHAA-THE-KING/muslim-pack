import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Linear day-cycle progress from local clock time.
///
/// `00:00:00` maps to `0` and `23:59:59` maps to `99`.
int dayCycleProgress([DateTime? now]) {
  final local = (now ?? DateTime.now()).toLocal();
  final seconds = local.hour * 3600 + local.minute * 60 + local.second;
  return ((seconds * 100) ~/ 86400).clamp(0, 99);
}

/// Text colour that stays readable on the day-cycle sky.
Color dayCycleForeground(int progress) {
  return progress >= 50 ? Colors.white : const Color(0xFF102033);
}

/// Scrim painted between the illustration and the card content.
Color dayCycleScrim(int progress) {
  return progress >= 50
      ? Colors.black.withValues(alpha: 0.30)
      : Colors.white.withValues(alpha: 0.22);
}

class DayCycleView extends StatefulWidget {
  /// Seamless 100-step cycle: 0..99 where 99 -> 0 wraps smoothly via (i++) % 100
  final int progress;

  const DayCycleView({super.key, required this.progress});

  @override
  State<DayCycleView> createState() => _DayCycleViewState();
}

class _DayCycleViewState extends State<DayCycleView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4500),
    )..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _motion.stop();
      _motion.value = 0;
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = ((widget.progress % 100) + 100) % 100;
    final t = step / 100.0;
    return SizedBox.expand(
      child: AnimatedBuilder(
        animation: _motion,
        builder: (context, _) {
          return CustomPaint(
            painter: DayCyclePainter(
              t: t,
              step: step,
              motion: _motion.value,
            ),
          );
        },
      ),
    );
  }
}

class DayCyclePainter extends CustomPainter {
  final double t;
  final int step;
  final double motion;

  DayCyclePainter({
    required this.t,
    required this.step,
    this.motion = 0,
  });

  // t = 0.0 and t = 1.0 share identical values for seamless wrap-around
  static const List<double> _stops = [0.0, 0.30, 0.62, 0.84, 1.0];

  static const List<Color> _skyTopColors = [
    Color(0xFF4A90E2), // Morning (0)
    Color(0xFF1E88E5), // Afternoon (30)
    Color(0xFF2C1E4A), // Evening (62)
    Color(0xFF090D1A), // Night (84)
    Color(0xFF4A90E2), // Wraps to Morning (100 -> 0)
  ];

  static const List<Color> _skyBottomColors = [
    Color(0xFFFFB787),
    Color(0xFF81D4FA),
    Color(0xFFFF7043),
    Color(0xFF1A2342),
    Color(0xFFFFB787),
  ];

  static const List<Color> _backHillColors = [
    Color(0xFF5C8D76),
    Color(0xFF4CAF50),
    Color(0xFF4A354F),
    Color(0xFF162038),
    Color(0xFF5C8D76),
  ];

  static const List<Color> _frontHillColors = [
    Color(0xFF2E5A44),
    Color(0xFF2E7D32),
    Color(0xFF281B30),
    Color(0xFF0D1324),
    Color(0xFF2E5A44),
  ];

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
    final topColor = _sampleColor(_skyTopColors, t);

    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, _sampleColor(_skyBottomColors, t)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    double nightAlpha = 0.0;
    if (step >= 68 && step <= 99) {
      if (step < 76) {
        nightAlpha = (step - 68) / 8.0;
      } else if (step > 92) {
        nightAlpha = (100 - step) / 8.0;
      } else {
        nightAlpha = 1.0;
      }
    }

    if (nightAlpha > 0) {
      final starPaint = Paint()
        ..color = Colors.white.withValues(alpha: nightAlpha * 0.85);
      const starCoords = [
        Offset(0.12, 0.14),
        Offset(0.25, 0.24),
        Offset(0.38, 0.10),
        Offset(0.52, 0.20),
        Offset(0.68, 0.12),
        Offset(0.84, 0.22),
        Offset(0.18, 0.36),
        Offset(0.76, 0.34),
      ];
      for (int i = 0; i < starCoords.length; i++) {
        final twinkle = 0.65 + 0.35 * math.sin((motion * 2 * math.pi * 6) + i);
        canvas.drawCircle(
          Offset(starCoords[i].dx * w, starCoords[i].dy * h),
          (i % 2 == 0 ? 2.2 : 1.5) * twinkle,
          starPaint,
        );
      }
    }

    if (step >= 78 && step <= 92) {
      _drawMeteor(
        canvas: canvas,
        localProgress: (step - 78) / 10.0,
        start: Offset(w * 0.78, h * 0.08),
        end: Offset(w * 0.32, h * 0.42),
      );
      _drawMeteor(
        canvas: canvas,
        localProgress: (step - 82) / 10.0,
        start: Offset(w * 0.92, h * 0.16),
        end: Offset(w * 0.48, h * 0.48),
      );
    }

    if (step <= 70) {
      final sunNorm = step / 70.0;
      final sunX = w * (0.12 + sunNorm * 0.76);
      final sunY = h * (0.60 - math.sin(sunNorm * math.pi) * 0.42);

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

    if (step >= 68) {
      final moonNorm = (step - 68) / 32.0;
      final moonX = w * (0.18 + moonNorm * 0.64);
      final moonY = h * (0.60 - math.sin(moonNorm * math.pi) * 0.40);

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

    final cloudAlpha = (1.0 - nightAlpha * 0.75).clamp(0.2, 1.0);
    final cloudPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.88 * cloudAlpha);
    final cloudTrack = w + 160.0;
    final drift = t + motion;
    final cloudShift1 = ((drift * cloudTrack) % cloudTrack) - 80.0;
    final cloudShift2 =
        (((drift * cloudTrack) + cloudTrack * 0.5) % cloudTrack) - 80.0;
    _drawFlatCloud(canvas, Offset(cloudShift1, h * 0.16), 1.0, cloudPaint);
    _drawFlatCloud(canvas, Offset(cloudShift2, h * 0.26), 0.75, cloudPaint);

    // Solid full-width ground so the land always reaches the bottom edge.
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.54, w, h * 0.46),
      Paint()..color = _sampleColor(_frontHillColors, t),
    );

    final backHill = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.50)
      ..quadraticBezierTo(w * 0.28, h * 0.36, w * 0.58, h * 0.49)
      ..quadraticBezierTo(w * 0.82, h * 0.59, w, h * 0.44)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(backHill, Paint()..color = _sampleColor(_backHillColors, t));

    final frontHill = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.60)
      ..quadraticBezierTo(w * 0.35, h * 0.68, w * 0.68, h * 0.54)
      ..quadraticBezierTo(w * 0.88, h * 0.47, w, h * 0.58)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      frontHill,
      Paint()..color = _sampleColor(_frontHillColors, t),
    );
  }

  void _drawMeteor({
    required Canvas canvas,
    required double localProgress,
    required Offset start,
    required Offset end,
  }) {
    if (localProgress < 0.0 || localProgress > 1.0) return;

    final head = Offset.lerp(start, end, localProgress)!;
    final tailT = (localProgress - 0.28).clamp(0.0, 1.0);
    final tail = Offset.lerp(start, end, tailT)!;
    final opacity = math.sin(localProgress * math.pi).clamp(0.0, 1.0);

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
            center: Offset(pos.dx + 1.0 * scale, pos.dy + 6.0 * scale),
            width: 52.0 * scale,
            height: 14.0 * scale,
          ),
          Radius.circular(7.0 * scale),
        ),
      );

    for (final puff in puffs) {
      final bubble = Path()
        ..addOval(
          Rect.fromCircle(
            center: Offset(pos.dx + puff.dx * scale, pos.dy + puff.dy * scale),
            radius: puff.r * scale,
          ),
        );
      cloudPath = Path.combine(PathOperation.union, cloudPath, bubble);
    }

    canvas.drawPath(cloudPath, paint);
  }

  @override
  bool shouldRepaint(covariant DayCyclePainter oldDelegate) =>
      oldDelegate.step != step ||
      oldDelegate.t != t ||
      oldDelegate.motion != motion;
}
