import 'package:flutter/material.dart';

import '../../../domain/models/day_timespan.dart';

/// Colour recipe for one hero-card time-of-day scene.
class HeroScenePalette {
  const HeroScenePalette({
    required this.skyColors,
    required this.sunColor,
    required this.moonColor,
    required this.cloudColor,
    required this.starColor,
    required this.silhouetteColor,
    required this.windowColor,
    required this.foregroundColor,
    required this.scrimColor,
  });

  final List<Color> skyColors;
  final Color sunColor;
  final Color moonColor;
  final Color cloudColor;
  final Color starColor;
  final Color silhouetteColor;
  final Color windowColor;

  /// Text/icon colour guaranteed to contrast with [scrimColor].
  final Color foregroundColor;

  /// Semi-transparent scrim painted between the illustration and the content.
  final Color scrimColor;
}

class HeroScenePalettes {
  const HeroScenePalettes._();

  static HeroScenePalette of(DayTimespan timespan, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    switch (timespan) {
      case DayTimespan.preDawn:
        return HeroScenePalette(
          skyColors: const [
            Color(0xFF0B1026),
            Color(0xFF16213E),
            Color(0xFF1E3A5F),
          ],
          sunColor: const Color(0xFFFDE68A),
          moonColor: const Color(0xFFE2E8F0),
          cloudColor: const Color(0xFF334155),
          starColor: Colors.white,
          silhouetteColor: const Color(0xFF060913),
          windowColor: const Color(0xFFFBBF24),
          foregroundColor: Colors.white,
          scrimColor: Colors.black.withValues(alpha: 0.30),
        );
      case DayTimespan.sunrise:
        return HeroScenePalette(
          skyColors: const [
            Color(0xFFFDE68A),
            Color(0xFFF59E0B),
            Color(0xFFFB7185),
          ],
          sunColor: const Color(0xFFFFF7ED),
          moonColor: const Color(0xFFE2E8F0),
          cloudColor: Colors.white.withValues(alpha: 0.65),
          starColor: Colors.white,
          silhouetteColor: const Color(0xFF7C2D12),
          windowColor: const Color(0xFFFDE68A),
          foregroundColor: dark ? Colors.white : const Color(0xFF3B1F0B),
          scrimColor: dark
              ? Colors.black.withValues(alpha: 0.34)
              : Colors.white.withValues(alpha: 0.26),
        );
      case DayTimespan.morningDuha:
        return HeroScenePalette(
          skyColors: const [
            Color(0xFFBAE6FD),
            Color(0xFF7DD3FC),
            Color(0xFFFDE68A),
          ],
          sunColor: const Color(0xFFFFFBEB),
          moonColor: const Color(0xFFE2E8F0),
          cloudColor: Colors.white.withValues(alpha: 0.80),
          starColor: Colors.white,
          silhouetteColor: const Color(0xFF0E7490),
          windowColor: const Color(0xFFFDE68A),
          foregroundColor: dark ? Colors.white : const Color(0xFF0C4A6E),
          scrimColor: dark
              ? Colors.black.withValues(alpha: 0.30)
              : Colors.white.withValues(alpha: 0.24),
        );
      case DayTimespan.midday:
        return HeroScenePalette(
          skyColors: const [
            Color(0xFF38BDF8),
            Color(0xFF0EA5E9),
            Color(0xFFE0F2FE),
          ],
          sunColor: const Color(0xFFFFFBEB),
          moonColor: const Color(0xFFE2E8F0),
          cloudColor: Colors.white.withValues(alpha: 0.90),
          starColor: Colors.white,
          silhouetteColor: const Color(0xFF075985),
          windowColor: const Color(0xFFFDE68A),
          foregroundColor: dark ? Colors.white : const Color(0xFF082F49),
          scrimColor: dark
              ? Colors.black.withValues(alpha: 0.30)
              : Colors.white.withValues(alpha: 0.20),
        );
      case DayTimespan.afternoon:
        return HeroScenePalette(
          skyColors: const [
            Color(0xFFFCD34D),
            Color(0xFFF59E0B),
            Color(0xFFB45309),
          ],
          sunColor: const Color(0xFFFFF7ED),
          moonColor: const Color(0xFFE2E8F0),
          cloudColor: Colors.white.withValues(alpha: 0.55),
          starColor: Colors.white,
          silhouetteColor: const Color(0xFF451A03),
          windowColor: const Color(0xFFFDE68A),
          foregroundColor: dark ? Colors.white : const Color(0xFF431407),
          scrimColor: dark
              ? Colors.black.withValues(alpha: 0.34)
              : Colors.white.withValues(alpha: 0.24),
        );
      case DayTimespan.sunset:
        return HeroScenePalette(
          skyColors: const [
            Color(0xFFFDBA74),
            Color(0xFFFB7185),
            Color(0xFF7C3AED),
          ],
          sunColor: const Color(0xFFFFF7ED),
          moonColor: const Color(0xFFE2E8F0),
          cloudColor: Colors.white.withValues(alpha: 0.42),
          starColor: Colors.white,
          silhouetteColor: const Color(0xFF2E1065),
          windowColor: const Color(0xFFFBBF24),
          foregroundColor: Colors.white,
          scrimColor: Colors.black.withValues(alpha: 0.32),
        );
      case DayTimespan.night:
        return HeroScenePalette(
          skyColors: const [
            Color(0xFF1E1B4B),
            Color(0xFF0F172A),
            Color(0xFF020617),
          ],
          sunColor: const Color(0xFFFDE68A),
          moonColor: const Color(0xFFF8FAFC),
          cloudColor: const Color(0xFF334155),
          starColor: Colors.white,
          silhouetteColor: const Color(0xFF020617),
          windowColor: const Color(0xFFFBBF24),
          foregroundColor: Colors.white,
          scrimColor: Colors.black.withValues(alpha: 0.28),
        );
      case DayTimespan.lateNight:
        return HeroScenePalette(
          skyColors: const [
            Color(0xFF0B1026),
            Color(0xFF111827),
            Color(0xFF020617),
          ],
          sunColor: const Color(0xFFFDE68A),
          moonColor: const Color(0xFFE2E8F0),
          cloudColor: const Color(0xFF1E293B),
          starColor: Colors.white,
          silhouetteColor: const Color(0xFF010409),
          windowColor: const Color(0xFFF59E0B),
          foregroundColor: Colors.white,
          scrimColor: Colors.black.withValues(alpha: 0.32),
        );
    }
  }
}
