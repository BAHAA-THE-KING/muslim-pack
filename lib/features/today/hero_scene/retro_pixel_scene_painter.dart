import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/models/day_timespan.dart';
import 'hero_scene_palettes.dart';

/// Authentic low-resolution "old Nokia" style pixel-art scene.
class RetroPixelScenePainter extends CustomPainter {
  RetroPixelScenePainter({
    required this.timespan,
    required this.progress,
    required this.phase,
    required this.palette,
  });

  final DayTimespan timespan;
  final double progress;
  final double phase;
  final HeroScenePalette palette;

  static const int _cols = 72;
  static const int _rows = 40;

  bool get _isNight =>
      timespan == DayTimespan.preDawn ||
      timespan == DayTimespan.night ||
      timespan == DayTimespan.lateNight;

  @override
  void paint(Canvas canvas, Size size) {
    final cellW = size.width / _cols;
    final cellH = size.height / _rows;
    final quant = (phase * 24).floor();

    void px(double x, double y, double w, double h, Color color) {
      final left = (x * cellW).floorToDouble();
      final top = (y * cellH).floorToDouble();
      final width = (w * cellW).ceilToDouble();
      final height = (h * cellH).ceilToDouble();
      final paint = Paint()
        ..color = color
        ..isAntiAlias = false;
      canvas.drawRect(Rect.fromLTWH(left, top, width, height), paint);
    }

    // Sky gradient.
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette.skyColors,
        ).createShader(rect),
    );

    // Chunky dithering bands.
    final dither = palette.skyColors.first.withValues(alpha: 0.06);
    for (var y = 0; y < _rows * 0.6; y += 2) {
      for (var x = 0; x < _cols; x += 2) {
        if ((x + y + quant) % 4 == 0) px(x.toDouble(), y.toDouble(), 1, 1, dither);
      }
    }

    // Celestial body along a stepped arc.
    final bodyX = (4 + progress * (_cols - 12));
    final bodyY = (22 - math.sin(progress * math.pi) * 15);
    if (_isNight) {
      _drawMoon(px, bodyX, bodyY, quant);
    } else {
      _drawSun(px, bodyX, bodyY, quant);
    }

    // Stars.
    if (_isNight) {
      for (var i = 0; i < 22; i++) {
        final x = ((i * 37) % 70) + 1.0;
        final y = ((i * 13) % 18) + 1.0;
        final bright = (quant + i * 5) % 4 == 0;
        px(x, y, 1, 1, palette.starColor.withValues(alpha: bright ? 0.95 : 0.45));
        if (bright && i % 3 == 0) {
          px(x - 1, y, 1, 1, palette.starColor.withValues(alpha: 0.55));
          px(x + 1, y, 1, 1, palette.starColor.withValues(alpha: 0.55));
          px(x, y - 1, 1, 1, palette.starColor.withValues(alpha: 0.55));
          px(x, y + 1, 1, 1, palette.starColor.withValues(alpha: 0.55));
        }
      }
    }

    // Drifting pixel clouds.
    if (!_isNight) {
      for (var i = 0; i < 3; i++) {
        final drift = ((quant * 0.8) + i * 26) % 96;
        final x = drift - 14;
        final y = 4.0 + i * 3;
        px(x, y + 1, 10, 2, palette.cloudColor);
        px(x + 2, y, 12, 2, palette.cloudColor);
        px(x + 4, y + 2, 8, 1, palette.cloudColor.withValues(alpha: 0.75));
      }
    }

    // Gliding pixel birds.
    if (timespan == DayTimespan.sunrise || timespan == DayTimespan.afternoon) {
      for (var i = 0; i < 2; i++) {
        final x = 16.0 + i * 14 + (quant % 3);
        final y = 8.0 + i * 2;
        final bird = palette.silhouetteColor.withValues(alpha: 0.9);
        px(x, y + 1, 1, 1, bird);
        px(x + 1, y, 1, 1, bird);
        px(x + 2, y + 1, 1, 1, bird);
      }
    }

    // Shooting star on late nights.
    if (timespan == DayTimespan.lateNight) {
      final cycle = quant % 24;
      if (cycle >= 17 && cycle <= 20) {
        final offset = cycle - 17;
        for (var i = 0; i < 4; i++) {
          px(
            52 + i + offset.toDouble(),
            4 + i.toDouble(),
            1,
            1,
            palette.starColor.withValues(alpha: 0.9 - i * 0.15),
          );
        }
      }
    }

    _drawMosque(px, quant);
  }

  void _drawSun(
    void Function(double, double, double, double, Color) px,
    double cx,
    double cy,
    int quant,
  ) {
    const radius = 3;
    for (var y = -radius; y <= radius; y++) {
      for (var x = -radius; x <= radius; x++) {
        if (x * x + y * y <= radius * radius + 1) {
          px(cx + x, cy + y, 1, 1, palette.sunColor);
        }
      }
    }
    // Alternating stepped rays.
    final ray = palette.sunColor.withValues(alpha: 0.85);
    final long = quant % 2 == 0;
    final extent = long ? 5.0 : 4.0;
    for (var i = 1; i <= extent; i++) {
      px(cx + i, cy, 1, 1, ray);
      px(cx - i, cy, 1, 1, ray);
      px(cx, cy + i, 1, 1, ray);
      px(cx, cy - i, 1, 1, ray);
    }
    if (long) {
      px(cx + 3, cy + 3, 1, 1, ray);
      px(cx - 3, cy + 3, 1, 1, ray);
      px(cx + 3, cy - 3, 1, 1, ray);
      px(cx - 3, cy - 3, 1, 1, ray);
    }
  }

  void _drawMoon(
    void Function(double, double, double, double, Color) px,
    double cx,
    double cy,
    int quant,
  ) {
    const radius = 3;
    for (var y = -radius; y <= radius; y++) {
      for (var x = -radius; x <= radius; x++) {
        if (x * x + y * y <= radius * radius + 1) {
          px(cx + x, cy + y, 1, 1, palette.moonColor);
        }
      }
    }
    // Bite out the crescent with the top sky colour.
    for (var y = -radius; y <= radius; y++) {
      for (var x = -radius; x <= radius; x++) {
        final dx = x - 1.6;
        if (dx * dx + y * y <= (radius - 1.2) * (radius - 1.2)) {
          px(cx + x, cy + y, 1, 1, palette.skyColors.first);
        }
      }
    }
    if (quant % 3 == 0) {
      px(cx + 4, cy - 2, 1, 1, palette.starColor);
      px(cx + 5, cy - 2, 1, 1, palette.starColor.withValues(alpha: 0.6));
    }
  }

  void _drawMosque(
    void Function(double, double, double, double, Color) px,
    int quant,
  ) {
    final silhouette = palette.silhouetteColor;
    // Horizon ground.
    px(0, 33, _cols.toDouble(), (_rows - 33).toDouble(), silhouette);
    // Main prayer hall.
    px(25, 34, 22, 6, silhouette);
    // Central dome.
    px(31, 32, 10, 2, silhouette);
    px(33, 31, 6, 1, silhouette);
    px(35, 30, 2, 1, silhouette);
    // Crescent finial.
    px(35.5, 29, 1, 1, palette.windowColor);
    px(36.5, 28, 1, 1, palette.windowColor);
    // Twin minarets.
    for (final x in [21.0, 49.0]) {
      px(x, 27, 2, 13, silhouette);
      px(x + 0.5, 26, 1, 1, silhouette);
      px(x + 0.5, 25, 1, 1, silhouette);
      px(x + 0.5, 24, 1, 1, palette.windowColor);
    }
    // Side low hills.
    px(2, 35, 18, 5, silhouette.withValues(alpha: 0.9));
    px(52, 35, 18, 5, silhouette.withValues(alpha: 0.9));

    // Warm windows at dusk / night.
    final showWindows =
        timespan == DayTimespan.sunset ||
        timespan == DayTimespan.night ||
        timespan == DayTimespan.lateNight ||
        timespan == DayTimespan.preDawn;
    if (showWindows) {
      for (var i = 0; i < 5; i++) {
        final flicker = (quant + i * 3) % 6 == 0;
        final color = palette.windowColor.withValues(
          alpha: flicker ? 1 : 0.65,
        );
        px(27 + i * 4, 36, 1, 2, color);
        if (i.isEven) px(27 + i * 4, 39, 1, 1, color.withValues(alpha: 0.5));
      }
      // Dome lantern.
      px(35.5, 33, 1, 1, palette.windowColor);
    }
  }

  @override
  bool shouldRepaint(covariant RetroPixelScenePainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.timespan != timespan ||
        oldDelegate.progress != progress ||
        oldDelegate.palette != palette;
  }
}
