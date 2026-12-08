import 'package:flutter/foundation.dart';

/// A zero-dependency tabular (Kuwaiti / Umm al-Qura approximation) Hijri date
/// converter. It is accurate enough for display purposes and accepts the
/// user-configurable [-2..+2] day offset used by the settings screen.
@immutable
class HijriDate {
  const HijriDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  static const List<String> monthNames = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  String get monthName => monthNames[(month - 1).clamp(0, 11)];

  String get formatted => '$day $monthName $year هـ';

  static HijriDate fromGregorian(DateTime date, {int offsetDays = 0}) {
    final normalized = DateTime(date.year, date.month, date.day)
        .add(Duration(days: offsetDays));
    final julianDay = _gregorianToJulianDay(
      normalized.year,
      normalized.month,
      normalized.day,
    );

    var l = julianDay - 1948440 + 10632;
    final n = ((l - 1) / 10631).floor();
    l = l - 10631 * n + 354;
    final j =
        ((10985 - l) / 5316).floor() * ((50 * l) / 17719).floor() +
        (l / 5670).floor() * ((43 * l) / 15238).floor();
    l =
        l -
        ((30 - j) / 15).floor() * ((17719 * j) / 50).floor() -
        (j / 16).floor() * ((15238 * j) / 43).floor() +
        29;
    final month = ((24 * l) / 709).floor();
    final day = l - ((709 * month) / 24).floor();
    final year = 30 * n + j - 30;

    if (year <= 0 || month < 1 || month > 12 || day < 1 || day > 30) {
      // Extremely defensive fallback. This should not happen for sane dates.
      return const HijriDate(1, 1, 1);
    }
    return HijriDate(year, month, day);
  }

  static int _gregorianToJulianDay(int year, int month, int day) {
    final a = ((14 - month) / 12).floor();
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day +
        ((153 * m + 2) / 5).floor() +
        365 * y +
        (y / 4).floor() -
        (y / 100).floor() +
        (y / 400).floor() -
        32045;
  }

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => formatted;
}
