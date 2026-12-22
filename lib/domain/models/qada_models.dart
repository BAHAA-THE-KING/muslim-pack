import 'daily_prayer_entry.dart';
import 'enums.dart';

class PrayerDebtItem {
  const PrayerDebtItem({
    required this.prayer,
    required this.customCount,
    required this.calendarMissedCount,
  });

  final PrayerType prayer;
  final int customCount;
  final int calendarMissedCount;

  int get totalCount => customCount + calendarMissedCount;

  bool get onlyCalendarDebt => customCount == 0 && calendarMissedCount > 0;

  PrayerDebtItem copyWith({int? customCount, int? calendarMissedCount}) {
    return PrayerDebtItem(
      prayer: prayer,
      customCount: customCount ?? this.customCount,
      calendarMissedCount: calendarMissedCount ?? this.calendarMissedCount,
    );
  }
}

class QadaGlobalSummary {
  QadaGlobalSummary({
    required this.items,
    required this.completedQadaLogs,
    required this.recentDailyPace,
    this.missedEntries = const [],
  });

  final List<PrayerDebtItem> items;
  final int completedQadaLogs;
  final int recentDailyPace;

  /// Missed calendar prayers, oldest date first and then prayer order.
  final List<DailyPrayerEntry> missedEntries;

  int get totalCustomCount =>
      items.fold(0, (sum, item) => sum + item.customCount);

  int get totalCalendarMissedCount =>
      items.fold(0, (sum, item) => sum + item.calendarMissedCount);

  int get totalRemaining => totalCustomCount + totalCalendarMissedCount;

  bool get hasDebt => totalRemaining > 0;

  double get progress {
    final total = completedQadaLogs + totalRemaining;
    if (total <= 0) return 1;
    return (completedQadaLogs / total).clamp(0, 1);
  }

  /// Estimated number of days at the recent pace. Returns null when the pace
  /// is zero and debt remains (i.e. cannot estimate yet).
  int? get estimatedDaysToClear {
    if (totalRemaining == 0) return 0;
    final pace = recentDailyPace <= 0 ? 1 : recentDailyPace;
    return (totalRemaining / pace).ceil();
  }

  PrayerDebtItem forPrayer(PrayerType prayer) {
    return items.firstWhere(
      (item) => item.prayer == prayer,
      orElse: () => PrayerDebtItem(
        prayer: prayer,
        customCount: 0,
        calendarMissedCount: 0,
      ),
    );
  }

  factory QadaGlobalSummary.empty() {
    return QadaGlobalSummary(
      items: [
        for (final prayer in PrayerType.values)
          PrayerDebtItem(
            prayer: prayer,
            customCount: 0,
            calendarMissedCount: 0,
          ),
      ],
      completedQadaLogs: 0,
      recentDailyPace: 0,
    );
  }
}

class QadaLogEntry {
  const QadaLogEntry({
    required this.id,
    required this.prayer,
    required this.resolvedSource,
    required this.createdAt,
    this.resolvedDateKey,
  });

  final int id;
  final PrayerType prayer;
  final QadaResolvedSource resolvedSource;
  final String? resolvedDateKey;
  final DateTime createdAt;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'prayer': prayer.dbKey,
      'resolved_source': resolvedSource.dbKey,
      'resolved_date_key': resolvedDateKey,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory QadaLogEntry.fromMap(Map<String, Object?> map) {
    return QadaLogEntry(
      id: map['id'] as int,
      prayer: PrayerType.fromDbKey(map['prayer'] as String),
      resolvedSource: QadaResolvedSource.fromDbKey(
        map['resolved_source'] as String,
      ),
      resolvedDateKey: map['resolved_date_key'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

class QadaPayResult {
  const QadaPayResult({
    required this.prayer,
    required this.source,
    required this.remainingTotal,
    this.healedDateKey,
  });

  final PrayerType prayer;
  final QadaResolvedSource? source;
  final int remainingTotal;
  final String? healedDateKey;

  bool get paid => source != null;

  static QadaPayResult noneRemaining(PrayerType prayer) => QadaPayResult(
    prayer: prayer,
    source: null,
    remainingTotal: 0,
  );
}
