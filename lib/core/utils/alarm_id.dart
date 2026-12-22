import '../../domain/models/enums.dart';
import 'date_keys.dart';

/// Deterministic, collision-resistant 32-bit positive IDs for both
/// `zonedSchedule` notifications and full-screen `Alarm` entries.
///
/// Layout:
/// - Fard slots: `1_000_000 + dayOffset * 1000 + prayer.index * 100 + slotIndex`.
///   `slotIndex` is limited to 0..90 for periodic nag slots, and 99 is reserved
///   for the optional pre-adhan reminder.
/// - Sunnah follow-up: `3_000_000 + dayOffset * 10 + prayer.index`.
/// - Timed Nafl: `3_100_000 + dayOffset * 10 + timedIndex` (0..3).
class AlarmId {
  const AlarmId._();

  static const int maxPeriodicSlots = 90;
  static const int preReminderSlot = 99;
  static const int base = 1000000;
  static const int followupBase = 3000000;
  static const int timedNaflBase = 3100000;
  static const int maxValue = 2147483647;

  static final DateTime _epoch = DateTime.utc(2025, 1, 1);

  static int _dayOffset(String dateKey) {
    final date = DateKeys.fromDateKey(dateKey);
    return DateTime.utc(date.year, date.month, date.day)
            .difference(_epoch)
            .inDays
            .abs() %
        2000;
  }

  static int build(String dateKey, PrayerType prayer, int slotIndex) {
    final dayOffset = _dayOffset(dateKey);
    final id = base + (dayOffset * 1000) + (prayer.index * 100) + slotIndex;
    return id % maxValue;
  }

  /// Notification id for the post-fard Sunnah follow-up of a prayer.
  static int followup(String dateKey, PrayerType prayer) {
    final dayOffset = _dayOffset(dateKey);
    return followupBase + (dayOffset * 10) + prayer.index;
  }

  /// Notification id for a one-shot timed Nafl reminder.
  /// Index 0 was Ishraq and is left unused so Duha stays on index 1.
  static int timedNafl(String dateKey, int timedIndex) {
    final dayOffset = _dayOffset(dateKey);
    return timedNaflBase + (dayOffset * 10) + timedIndex;
  }

  /// Upper bound (inclusive) of the periodic slot space for a prayer.
  static int maxSlotFor(PrayerType prayer) => maxPeriodicSlots;
}
