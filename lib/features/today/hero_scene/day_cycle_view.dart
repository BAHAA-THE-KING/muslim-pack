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

class DayCycleView extends StatelessWidget {
  /// Linear cycle progress from 0 to 99:
  /// 0-24: Morning | 25-49: Afternoon | 50-74: Evening | 75-99: Night (meteors at 80-95)
  final int progress;

  const DayCycleView({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0, 99);
    final t = clamped / 99.0;
    return CustomPaint(
      painter: DayCyclePainter(t: t, rawProgress: clamped),
      size: Size.infinite,
    );
  }
}

class DayCyclePainter extends CustomPainter {
  final double t;
  final int rawProgress;

  DayCyclePainter({required this.t, required this.rawProgress});

  // Keyframes at t = 0.0 (Morning), 0.33 (Afternoon), 0.66 (Evening), 0.88 (Night), 1.0 (Dawn)
  static const List<double> _stops = [0.0, 0.33, 0.66, 0.85, 1.0];

  static const List<Color> _skyTopColors = [
    Color(0xFF4A90E2), // Morning top
    Color(0xFF1E88E5), // Afternoon top
    Color(0xFF2C1E4A), // Evening top
    Color(0xFF090D1A), // Night top
    Color(0xFF4A90E2), // Wrap to Morning
  ];

  static const List<Color> _skyBottomColors = [
    Color(0xFFFFB787), // Morning horizon
    Color(0xFF81D4FA), // Afternoon horizon
    Color(0xFFFF7043), // Evening horizon
    Color(0xFF1A2342), // Night horizon
    Color(0xFFFFB787), // Wrap to Morning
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

    // 1. Sky Gradient
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _sampleColor(_skyTopColors, t),
          _sampleColor(_skyBottomColors, t),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    // Night factor (0 during day, 1 during deep night 75..96)
    double nightAlpha = 0.0;
    if (rawProgress >= 70 && rawProgress <= 99) {
      if (rawProgress < 78) {
        nightAlpha = (rawProgress - 70) / 8.0;
      } else if (rawProgress > 94) {
        nightAlpha = (99 - rawProgress) / 5.0;
      } else {
        nightAlpha = 1.0;
      }
    }

    // 2. Stars (visible at night)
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
        final twinkle = 0.6 + 0.4 * math.sin((rawProgress * 0.5) + i);
        canvas.drawCircle(
          Offset(starCoords[i].dx * w, starCoords[i].dy * h),
          (i % 2 == 0 ? 2.2 : 1.5) * twinkle,
          starPaint,
        );
      }
    }

    // 3. Shooting Meteors (middle of the night: progress 80 to 94)
    if (rawProgress >= 80 && rawProgress <= 94) {
      _drawMeteor(
        canvas: canvas,
        size: size,
        localProgress: (rawProgress - 80) / 10.0, // Meteor 1: 80..90
        start: Offset(w * 0.78, h * 0.08),
        end: Offset(w * 0.32, h * 0.42),
      );
      _drawMeteor(
        canvas: canvas,
        size: size,
        localProgress: (rawProgress - 84) / 10.0, // Meteor 2: 84..94
        start: Offset(w * 0.92, h * 0.16),
        end: Offset(w * 0.48, h * 0.48),
      );
    }

    // 4. Sun Arc (active during progress 0..72)
    if (rawProgress <= 74) {
      final sunNorm = rawProgress / 74.0; // 0 = left horizon, 0.5 = noon peak, 1 = right horizon
      final sunX = w * (0.12 + sunNorm * 0.76);
      final sunY = h * (0.68 - math.sin(sunNorm * math.pi) * 0.50);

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

    // 5. Moon Arc (active during progress 70..99)
    if (rawProgress >= 70) {
      final moonNorm = (rawProgress - 70) / 29.0;
      final moonX = w * (0.18 + moonNorm * 0.64);
      final moonY = h * (0.62 - math.sin(moonNorm * math.pi) * 0.44);

      final moonPaint = Paint()..color = const Color(0xFFF4F6F0);
      canvas.drawCircle(Offset(moonX, moonY), 17, moonPaint);
      canvas.drawCircle(
        Offset(moonX + 6, moonY - 4),
        14,
        Paint()..color = _sampleColor(_skyTopColors, t),
      );
    }

    // 6. Flat Drifting Clouds (linearly tied to progress)
    final cloudAlpha = (1.0 - nightAlpha * 0.75).clamp(0.2, 1.0);
    final cloudPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85 * cloudAlpha);
    final cloudShift1 = ((t * w * 0.6) % (w + 120)) - 60;
    final cloudShift2 = (((t * w * 0.4) + w * 0.5) % (w + 120)) - 60;
    _drawFlatCloud(canvas, Offset(cloudShift1, h * 0.22), 1.0, cloudPaint);
    _drawFlatCloud(canvas, Offset(cloudShift2, h * 0.33), 0.75, cloudPaint);

    // 7. Back 2D Flat Hill Layer
    final backHill = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.66)
      ..quadraticBezierTo(w * 0.28, h * 0.52, w * 0.58, h * 0.65)
      ..quadraticBezierTo(w * 0.82, h * 0.75, w, h * 0.60)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(backHill, Paint()..color = _sampleColor(_backHillColors, t));

    // 8. Front 2D Flat Hill Layer
    final frontHill = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.76)
      ..quadraticBezierTo(w * 0.35, h * 0.84, w * 0.68, h * 0.70)
      ..quadraticBezierTo(w * 0.88, h * 0.63, w, h * 0.74)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(frontHill, Paint()..color = _sampleColor(_frontHillColors, t));
  }

  void _drawMeteor({
    required Canvas canvas,
    required Size size,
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
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: pos, width: 64 * scale, height: 18 * scale),
        Radius.circular(9 * scale),
      ),
      paint,
    );
    canvas.drawCircle(
      Offset(pos.dx - 10 * scale, pos.dy - 7 * scale),
      12 * scale,
      paint,
    );
    canvas.drawCircle(
      Offset(pos.dx + 8 * scale, pos.dy - 5 * scale),
      10 * scale,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant DayCyclePainter oldDelegate) =>
      oldDelegate.rawProgress != rawProgress;
}
