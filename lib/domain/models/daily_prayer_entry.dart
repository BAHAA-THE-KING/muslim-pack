import 'enums.dart';

/// A persisted prayer record for a single `(date_key, prayer)` pair.
class DailyPrayerEntry {
  const DailyPrayerEntry({
    required this.dateKey,
    required this.prayer,
    required this.status,
    required this.scheduledAt,
    required this.windowEndAt,
    required this.updatedAt,
    this.completedAt,
  });

  final String dateKey;
  final PrayerType prayer;
  final PrayerStatus status;
  final DateTime scheduledAt;
  final DateTime windowEndAt;
  final DateTime? completedAt;
  final DateTime updatedAt;

  DailyPrayerEntry copyWith({
    PrayerStatus? status,
    DateTime? scheduledAt,
    DateTime? windowEndAt,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DateTime? updatedAt,
  }) {
    return DailyPrayerEntry(
      dateKey: dateKey,
      prayer: prayer,
      status: status ?? this.status,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      windowEndAt: windowEndAt ?? this.windowEndAt,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'date_key': dateKey,
      'prayer': prayer.dbKey,
      'status': status.dbKey,
      'scheduled_at': scheduledAt.toIso8601String(),
      'window_end_at': windowEndAt.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory DailyPrayerEntry.fromMap(Map<String, Object?> map) {
    return DailyPrayerEntry(
      dateKey: map['date_key'] as String,
      prayer: PrayerType.fromDbKey(map['prayer'] as String),
      status: PrayerStatus.fromDbKey(map['status'] as String),
      scheduledAt: DateTime.parse(map['scheduled_at'] as String),
      windowEndAt: DateTime.parse(map['window_end_at'] as String),
      completedAt: map['completed_at'] == null
          ? null
          : DateTime.parse(map['completed_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}

/// An in-memory computed window for a prayer. Isha windows intentionally extend
/// into the next calendar day (until tomorrow's Fajr / Islamic midnight).
class ComputedPrayerWindow {
  const ComputedPrayerWindow({
    required this.dateKey,
    required this.prayer,
    required this.startAt,
    required this.nagCutoffAt,
    required this.missedCutoffAt,
    required this.sunrise,
  });

  final String dateKey;
  final PrayerType prayer;
  final DateTime startAt;
  final DateTime nagCutoffAt;
  final DateTime missedCutoffAt;
  final DateTime sunrise;

  bool contains(DateTime instant) =>
      !instant.isBefore(startAt) && instant.isBefore(missedCutoffAt);

  bool isNagActive(DateTime instant) =>
      !instant.isBefore(startAt) && instant.isBefore(nagCutoffAt);

  bool isPastSunrise(DateTime instant) => instant.isAfter(sunrise);

  @override
  String toString() =>
      'ComputedPrayerWindow($dateKey, ${prayer.dbKey}, start=$startAt, '
      'nag=$nagCutoffAt, missed=$missedCutoffAt)';
}
