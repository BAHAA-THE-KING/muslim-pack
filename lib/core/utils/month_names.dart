import 'package:intl/intl.dart';

/// Gregorian month display names.
///
/// The default `ar` locale from `package:intl` uses transliterated names such
/// as `ديسمبر`. When the user enables the Shami names setting, the familiar
/// Levantine names (`كانون الأول`, `تشرين الثاني`, ...) are used instead.
class GregorianMonthNames {
  const GregorianMonthNames._();

  /// Levantine month names, January through December.
  static const List<String> shami = [
    'كانون الثاني',
    'شباط',
    'آذار',
    'نيسان',
    'أيار',
    'حزيران',
    'تموز',
    'آب',
    'أيلول',
    'تشرين الأول',
    'تشرين الثاني',
    'كانون الأول',
  ];

  static String shamiName(int month) => shami[(month - 1).clamp(0, 11)];

  /// Month name for [month] (1-based) in the user's preferred style.
  static String name(int month, {required bool useShamiNames}) {
    if (useShamiNames) return shamiName(month);
    return DateFormat.MMMM('ar').format(DateTime(2024, month));
  }

  /// E.g. `كانون الأول 2026` (with locale digits).
  static String formatMonthYear(
    DateTime date, {
    required bool useShamiNames,
  }) {
    return '${name(date.month, useShamiNames: useShamiNames)} '
        '${DateFormat.y('ar').format(date)}';
  }

  /// E.g. `الخميس، 18 كانون الأول 2026` (with locale digits).
  static String formatFullDate(
    DateTime date, {
    required bool useShamiNames,
  }) {
    final weekday = DateFormat.EEEE('ar').format(date);
    final day = DateFormat.d('ar').format(date);
    final year = DateFormat.y('ar').format(date);
    return '$weekday، $day '
        '${name(date.month, useShamiNames: useShamiNames)} $year';
  }
}
