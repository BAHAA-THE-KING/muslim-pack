import 'package:flutter/material.dart';

/// Semantic status colors shared by the Today timeline and the calendar grid.
@immutable
class PrayerStatusColors extends ThemeExtension<PrayerStatusColors> {
  const PrayerStatusColors({
    required this.doneOnTime,
    required this.qadaDone,
    required this.qadaDoneBorder,
    required this.missed,
    required this.activePending,
    required this.upcoming,
  });

  final Color doneOnTime;
  final Color qadaDone;
  final Color qadaDoneBorder;
  final Color missed;
  final Color activePending;
  final Color upcoming;

  static const light = PrayerStatusColors(
    doneOnTime: Color(0xFF16A34A),
    qadaDone: Color(0xFF0D9488),
    qadaDoneBorder: Color(0xFFD97706),
    missed: Color(0xFFDC2626),
    activePending: Color(0xFFD97706),
    upcoming: Color(0xFF94A3B8),
  );

  static const dark = PrayerStatusColors(
    doneOnTime: Color(0xFF22C55E),
    qadaDone: Color(0xFF14B8A6),
    qadaDoneBorder: Color(0xFFF59E0B),
    missed: Color(0xFFEF4444),
    activePending: Color(0xFFF59E0B),
    upcoming: Color(0xFF64748B),
  );

  @override
  PrayerStatusColors copyWith({
    Color? doneOnTime,
    Color? qadaDone,
    Color? qadaDoneBorder,
    Color? missed,
    Color? activePending,
    Color? upcoming,
  }) {
    return PrayerStatusColors(
      doneOnTime: doneOnTime ?? this.doneOnTime,
      qadaDone: qadaDone ?? this.qadaDone,
      qadaDoneBorder: qadaDoneBorder ?? this.qadaDoneBorder,
      missed: missed ?? this.missed,
      activePending: activePending ?? this.activePending,
      upcoming: upcoming ?? this.upcoming,
    );
  }

  @override
  PrayerStatusColors lerp(ThemeExtension<PrayerStatusColors>? other, double t) {
    if (other is! PrayerStatusColors) return this;
    return PrayerStatusColors(
      doneOnTime: Color.lerp(doneOnTime, other.doneOnTime, t)!,
      qadaDone: Color.lerp(qadaDone, other.qadaDone, t)!,
      qadaDoneBorder: Color.lerp(qadaDoneBorder, other.qadaDoneBorder, t)!,
      missed: Color.lerp(missed, other.missed, t)!,
      activePending: Color.lerp(activePending, other.activePending, t)!,
      upcoming: Color.lerp(upcoming, other.upcoming, t)!,
    );
  }
}

extension PrayerStatusColorsContext on BuildContext {
  PrayerStatusColors get prayerStatusColors {
    final theme = Theme.of(this);
    return theme.extension<PrayerStatusColors>() ??
        (theme.brightness == Brightness.dark
            ? PrayerStatusColors.dark
            : PrayerStatusColors.light);
  }
}
