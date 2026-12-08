/// Pure date-key helpers. A date key always represents a local calendar day
/// in the form `YYYY-MM-DD`.
class DateKeys {
  const DateKeys._();

  static String toDateKey(DateTime date) {
    final local = date.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static DateTime fromDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid date key: $key');
    }
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final day = int.parse(parts[2]);
    return DateTime(year, month, day);
  }

  /// Normalizes any instant to midnight of its local day.
  static DateTime normalizeDay(DateTime date) {
    final local = date.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static String todayKey([DateTime? now]) => toDateKey(now ?? DateTime.now());

  static DateTime addDays(DateTime date, int days) =>
      normalizeDay(date).add(Duration(days: days));

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static int daysInMonth(int year, int month) =>
      DateTime(year, month + 1, 0).day;

  /// First day of the month containing [date].
  static DateTime firstDayOfMonth(DateTime date) =>
      DateTime(date.year, date.month, 1);

  /// Last day of the month containing [date].
  static DateTime lastDayOfMonth(DateTime date) =>
      DateTime(date.year, date.month + 1, 0);

  /// Inclusive list of day keys between [start] and [end].
  static List<String> keysBetween(DateTime start, DateTime end) {
    final result = <String>[];
    var cursor = normalizeDay(start);
    final last = normalizeDay(end);
    while (!cursor.isAfter(last)) {
      result.add(toDateKey(cursor));
      cursor = cursor.add(const Duration(days: 1));
    }
    return result;
  }
}
