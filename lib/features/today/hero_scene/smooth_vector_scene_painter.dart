import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/models/day_timespan.dart';
import 'hero_scene_palettes.dart';

/// Modern, calm, anti-aliased Islamic horizon illustration.
class SmoothVectorScenePainter extends CustomPainter {
  SmoothVectorScenePainter({
    required this.timespan,
    required this.progress,
    required this.phase,
    required this.palette,
  });

  final DayTimespan timespan;
  final double progress;
  final double phase;
  final HeroScenePalette palette;

  bool get _isNight =>
      timespan == DayTimespan.preDawn ||
      timespan == DayTimespan.night ||
      timespan == DayTimespan.lateNight;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    // Sky.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette.skyColors,
        ).createShader(rect),
    );

    final bodyCenter = Offset(
      w * (0.12 + progress * 0.76),
      h * (0.52 - math.sin(progress * math.pi) * 0.38),
    );
    final bodyColor = _isNight ? palette.moonColor : palette.sunColor;

    // Soft radial halo.
    final haloRect = Rect.fromCircle(center: bodyCenter, radius: 74);
    canvas.drawCircle(
      bodyCenter,
      74,
      Paint()
        ..shader = RadialGradient(
          colors: [
            bodyColor.withValues(alpha: 0.45),
            bodyColor.withValues(alpha: 0.0),
          ],
        ).createShader(haloRect),
    );

    if (_isNight) {
      _drawMoon(canvas, bodyCenter);
      _drawStars(canvas, w, h);
    } else {
      _drawSun(canvas, bodyCenter, bodyColor);
    }

    _drawClouds(canvas, w, h);
    _drawHills(canvas, w, h);
    _drawMosque(canvas, w, h);
  }

  void _drawSun(Canvas canvas, Offset center, Color color) {
    final rayPaint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4 + phase * math.pi * 0.4;
      final start = center + Offset(math.cos(angle), math.sin(angle)) * 28;
      final end = center + Offset(math.cos(angle), math.sin(angle)) * 38;
      canvas.drawLine(start, end, rayPaint);
    }
    canvas.drawCircle(center, 19, Paint()..color = color);
    canvas.drawCircle(
      center,
      19,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.35),
    );
  }

  void _drawMoon(Canvas canvas, Offset center) {
    const radius = 18.0;
    final moon = Path()..addOval(Rect.fromCircle(center: center, radius: radius));
    final bite = Path()
      ..addOval(
        Rect.fromCircle(
          center: center + Offset(radius * 0.62, -radius * 0.18),
          radius: radius * 0.92,
        ),
      );
    final crescent = Path.combine(PathOperation.difference, moon, bite);
    canvas.drawPath(crescent, Paint()..color = palette.moonColor);
    canvas.drawCircle(
      center + Offset(-radius * 0.35, -radius * 0.25),
      3,
      Paint()..color = palette.starColor.withValues(alpha: 0.9),
    );
  }

  void _drawStars(Canvas canvas, double w, double h) {
    final paint = Paint();
    for (var i = 0; i < 20; i++) {
      final x = ((i * 37) % 97) / 97 * w;
      final y = ((i * 23) % 55) / 100 * h;
      final twinkle = 0.35 +
          0.55 * (0.5 + 0.5 * math.sin(phase * math.pi * 2 + i * 0.9));
      paint.color = palette.starColor.withValues(alpha: twinkle);
      canvas.drawCircle(Offset(x, y), i % 4 == 0 ? 1.7 : 1.0, paint);
    }
  }

  void _drawClouds(Canvas canvas, double w, double h) {
    if (_isNight) return;
    final paint = Paint()..color = palette.cloudColor;
    for (var i = 0; i < 3; i++) {
      final drift = ((phase + i * 0.33) % 1.3) - 0.15;
      final cx = w * drift;
      final cy = h * (0.16 + i * 0.10);
      final scale = 0.7 + i * 0.12;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, cy),
            width: 74 * scale,
            height: 20 * scale,
          ),
          Radius.circular(12 * scale),
        ),
        paint,
      );
      canvas.drawCircle(Offset(cx - 18 * scale, cy), 13 * scale, paint);
      canvas.drawCircle(Offset(cx + 20 * scale, cy), 15 * scale, paint);
    }
  }

  void _drawHills(Canvas canvas, double w, double h) {
    final far = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.76)
      ..quadraticBezierTo(w * 0.16, h * 0.66, w * 0.34, h * 0.75)
      ..quadraticBezierTo(w * 0.55, h * 0.84, w * 0.74, h * 0.73)
      ..quadraticBezierTo(w * 0.88, h * 0.66, w, h * 0.75)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      far,
      Paint()..color = palette.silhouetteColor.withValues(alpha: 0.45),
    );

    final near = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.85)
      ..quadraticBezierTo(w * 0.22, h * 0.76, w * 0.46, h * 0.85)
      ..quadraticBezierTo(w * 0.70, h * 0.93, w, h * 0.81)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      near,
      Paint()..color = palette.silhouetteColor.withValues(alpha: 0.68),
    );
  }

  void _drawMosque(Canvas canvas, double w, double h) {
    final ink = Paint()..color = palette.silhouetteColor;
    final baseY = h * 0.86;
    final buildingTop = h * 0.60;
    final left = w * 0.34;
    final right = w * 0.66;

    // Prayer hall.
    final building = Path()
      ..moveTo(left, baseY)
      ..lineTo(left, buildingTop)
      ..lineTo(right, buildingTop)
      ..lineTo(right, baseY)
      ..close();
    canvas.drawPath(building, ink);

    // Dome.
    final dome = Path()
      ..moveTo(w * 0.40, buildingTop)
      ..quadraticBezierTo(w * 0.50, h * 0.40, w * 0.60, buildingTop)
      ..close();
    canvas.drawPath(dome, ink);

    // Minarets.
    for (final x in [w * 0.295, w * 0.705]) {
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x - 5, h * 0.46, 10, baseY - h * 0.46),
        const Radius.circular(3),
      );
      canvas.drawRRect(rrect, ink);
      canvas.drawCircle(Offset(x, h * 0.46), 6, ink);
      canvas.drawLine(
        Offset(x, h * 0.415),
        Offset(x, h * 0.44),
        Paint()
          ..color = palette.windowColor
          ..strokeWidth = 2,
      );
    }

    // Crescent finial.
    final finialCenter = Offset(w * 0.50, h * 0.395);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: finialCenter, radius: 5)),
        Path()
          ..addOval(
            Rect.fromCircle(
              center: finialCenter + const Offset(2.4, -0.8),
              radius: 4.2,
            ),
          ),
      ),
      Paint()..color = palette.moonColor,
    );
    canvas.drawLine(
      Offset(w * 0.50, h * 0.37),
      Offset(w * 0.50, h * 0.395),
      Paint()
        ..color = palette.moonColor
        ..strokeWidth = 1.6,
    );

    // Warm windows.
    final showWindows =
        timespan == DayTimespan.sunset ||
        timespan == DayTimespan.night ||
        timespan == DayTimespan.lateNight ||
        timespan == DayTimespan.preDawn;
    if (!showWindows) return;
    final windowPaint = Paint()..color = palette.windowColor;
    for (var i = 0; i < 4; i++) {
      final glow = 0.55 + 0.45 * math.sin(phase * math.pi * 2 + i);
      windowPaint.color = palette.windowColor.withValues(alpha: glow);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * (0.40 + i * 0.05), h * 0.68, w * 0.025, h * 0.07),
        const Radius.circular(2),
      );
      canvas.drawRRect(rect, windowPaint);
    }
    // Dome lantern.
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.62),
      2.4,
      Paint()..color = palette.windowColor,
    );
  }

  @override
  bool shouldRepaint(covariant SmoothVectorScenePainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.timespan != timespan ||
        oldDelegate.progress != progress ||
        oldDelegate.palette != palette;
  }
}
