import 'package:flutter/material.dart';

/// A selectable seed color for the Material 3 theme.
class ThemePreset {
  const ThemePreset({
    required this.id,
    required this.nameAr,
    required this.seedColor,
  });

  final String id;
  final String nameAr;
  final Color seedColor;
}

class ThemePresets {
  const ThemePresets._();

  static const String customId = 'custom';

  static const List<ThemePreset> all = [
    ThemePreset(id: 'emerald', nameAr: 'زمردي', seedColor: Color(0xFF0F766E)),
    ThemePreset(id: 'olive', nameAr: 'زيتوني', seedColor: Color(0xFF4D7C0F)),
    ThemePreset(
      id: 'royal_teal',
      nameAr: 'فيروزي ملكي',
      seedColor: Color(0xFF0E7490),
    ),
    ThemePreset(
      id: 'night_indigo',
      nameAr: 'كحلي ليلي',
      seedColor: Color(0xFF3730A3),
    ),
    ThemePreset(
      id: 'desert_gold',
      nameAr: 'ذهبي صحراوي',
      seedColor: Color(0xFFB45309),
    ),
    ThemePreset(
      id: 'terracotta',
      nameAr: 'طيني دافئ',
      seedColor: Color(0xFF9A3412),
    ),
    ThemePreset(id: 'sapphire', nameAr: 'ياقوتي', seedColor: Color(0xFF1D4ED8)),
    ThemePreset(id: 'plum', nameAr: 'بنفسجي هادئ', seedColor: Color(0xFF6D28D9)),
  ];

  static ThemePreset byId(String id) {
    return all.firstWhere(
      (preset) => preset.id == id,
      orElse: () => all.first,
    );
  }

  /// Serializes a color as `#AARRGGBB` (no alpha when fully opaque).
  static String colorToHex(Color color) {
    final argb = color.toARGB32();
    final alpha = (argb >> 24) & 0xFF;
    final rgb = argb & 0xFFFFFF;
    if (alpha == 0xFF) {
      return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
    }
    return '#${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}';
  }

  static Color hexToColor(String value, {Color fallback = const Color(0xFF0F766E)}) {
    var hex = value.trim();
    if (hex.isEmpty) return fallback;
    if (hex.startsWith('#')) hex = hex.substring(1);
    if (hex.length == 6) hex = 'FF$hex';
    if (hex.length != 8) return fallback;
    final parsed = int.tryParse(hex, radix: 16);
    return parsed == null ? fallback : Color(parsed);
  }
}
