import 'package:flutter/material.dart';

import '../../domain/models/enums.dart';
import '../../domain/models/sunnah_models.dart';

/// Deterministic star layout for one logged Sunnah on a calendar day.
///
/// Positions stay fixed for a given [SunnahType] so the same Sunnah always
/// lands in the same place. Linked Sunnahs sit near their prayer's side of
/// the cell, with a hashed offset so the field does not form a neat grid.
class CalendarSunnahStarLayout {
  const CalendarSunnahStarLayout({
    required this.type,
    required this.x,
    required this.y,
    required this.size,
  });

  final SunnahType type;

  /// Horizontal center as a fraction of the day cell, 0 = left, 1 = right.
  final double x;

  /// Vertical center as a fraction of the day cell, 0 = top, 1 = bottom.
  final double y;

  final double size;

  static const double minSize = 5.4;
  static const double maxSize = 10.6;

  /// Safe band that keeps stars off the day number and the prayer bars.
  static const double minY = 0.30;
  static const double maxY = 0.74;

  static CalendarSunnahStarLayout forType(
    SunnahType type, {
    required bool rtl,
  }) {
    final hash = _stableHash(
      '${type.linkedPrayer?.dbKey ?? 'nafl'}:${type.dbKey}',
    );
    final sizeT = ((hash >> 16) & 0xff) / 255;
    final size = minSize + sizeT * (maxSize - minSize);
    final yT = ((hash >> 8) & 0xff) / 255;
    final y = minY + yT * (maxY - minY);

    final jitter = (((hash & 0xff) / 255) - 0.5) * 0.16;
    final double x;
    final prayer = type.linkedPrayer;
    if (prayer != null) {
      x = (_prayerBandCenter(prayer, rtl: rtl) + jitter).clamp(0.12, 0.88);
    } else {
      final scatter =
          ((type.index * 0.6180339887) + ((hash >> 4) & 0x3f) / 255) % 1.0;
      x = (0.14 + scatter * 0.72 + jitter * 0.35).clamp(0.12, 0.88);
    }

    return CalendarSunnahStarLayout(type: type, x: x, y: y, size: size);
  }

  static double _prayerBandCenter(PrayerType prayer, {required bool rtl}) {
    final slot = rtl
        ? (PrayerType.values.length - 1 - prayer.index)
        : prayer.index;
    return (slot + 0.5) / PrayerType.values.length;
  }

  static int _stableHash(String key) {
    var hash = 2166136261;
    for (final unit in key.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0x7fffffff;
    }
    return hash;
  }
}

/// Scattered stars for the Sunnahs logged on one calendar day.
class CalendarSunnahStars extends StatelessWidget {
  const CalendarSunnahStars({
    super.key,
    required this.dateKey,
    required this.sunnahs,
  });

  final String dateKey;
  final Iterable<SunnahType> sunnahs;

  static Key starKey(String dateKey, SunnahType type) =>
      ValueKey<String>('calendar-sunnah-star-$dateKey-${type.dbKey}');

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final types = [
      for (final type in SunnahType.values)
        if (sunnahs.contains(type)) type,
    ];
    if (types.isEmpty) return const SizedBox.shrink();

    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              for (final type in types)
                _star(
                  layout: CalendarSunnahStarLayout.forType(type, rtl: rtl),
                  width: width,
                  height: height,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _star({
    required CalendarSunnahStarLayout layout,
    required double width,
    required double height,
  }) {
    final size = layout.size;
    return Positioned(
      left: (layout.x * width) - (size / 2),
      top: (layout.y * height) - (size / 2),
      child: Icon(
        Icons.star_rounded,
        key: starKey(dateKey, layout.type),
        size: size,
        color: const Color(0xFFF5C542),
        shadows: const [Shadow(color: Color(0x66000000), blurRadius: 1.4)],
      ),
    );
  }
}
