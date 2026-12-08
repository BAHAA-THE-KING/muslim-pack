import '../../domain/models/enums.dart';
import 'date_keys.dart';

/// Deterministic, collision-resistant 32-bit positive IDs for both
/// `zonedSchedule` notifications and full-screen `Alarm` entries.
///
/// Layout: `1_000_000 + dayOffset * 1000 + prayer.index * 100 + slotIndex`.
/// `slotIndex` is limited to 0..90 for periodic nag slots, and 99 is reserved
/// for the optional pre-adhan reminder.
class AlarmId {
  const AlarmId._();

  static const int maxPeriodicSlots = 90;
  static const int preReminderSlot = 99;
  static const int base = 1000000;
  static const int maxValue = 2147483647;

  static final DateTime _epoch = DateTime.utc(2025, 1, 1);

  static int build(String dateKey, PrayerType prayer, int slotIndex) {
    final date = DateKeys.fromDateKey(dateKey);
    final dayOffset =
        DateTime.utc(date.year, date.month, date.day)
            .difference(_epoch)
            .inDays
            .abs() %
        2000;
    final id = base + (dayOffset * 1000) + (prayer.index * 100) + slotIndex;
    return id % maxValue;
  }

  /// Upper bound (inclusive) of the periodic slot space for a prayer.
  static int maxSlotFor(PrayerType prayer) => maxPeriodicSlots;
}
