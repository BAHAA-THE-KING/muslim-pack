import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../core/constants/arabic_strings.dart';
import '../core/utils/date_keys.dart';
import '../data/local/app_database.dart';
import '../data/repositories/prayer_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/daily_prayer_entry.dart';
import '../domain/models/enums.dart';
import 'prayer_time_service.dart';

/// Idempotently persists `missed` rows for any expired, unrecorded obligatory
/// prayer window between the tracking start date and today.
class PrayerReconciliationService {
  PrayerReconciliationService({
    AppDatabase? database,
    SettingsRepository? settingsRepository,
    PrayerRepository? prayerRepository,
  }) : _database = database ?? AppDatabase.instance,
       _settingsRepository = settingsRepository ?? SettingsRepository(),
       _prayerRepository = prayerRepository ?? PrayerRepository();

  final AppDatabase _database;
  final SettingsRepository _settingsRepository;
  final PrayerRepository _prayerRepository;

  Future<int> reconcile({DateTime? now, bool fullScan = false}) async {
    final instant = now ?? DateTime.now();
    final AppSettings settings = await _settingsRepository.getSettings();
    if (!settings.onboarded) return 0;

    final db = await _database.database;
    // Remove any bogus `missed` rows whose window has not actually ended yet.
    await db.delete(
      'daily_prayers',
      where: 'status = ? AND window_end_at > ?',
      whereArgs: [PrayerStatus.missed.dbKey, instant.toIso8601String()],
    );

    var start = DateKeys.normalizeDay(
      DateTime.tryParse(settings.trackingStartDate) ?? instant,
    );
    final today = DateKeys.normalizeDay(instant);
    if (start.isAfter(today)) start = today;

    if (!fullScan) {
      // Always include a small overlap window so a midnight-adjacent Isha is
      // healed without rescanning years of history.
      final overlap = today.subtract(const Duration(days: 2));
      if (overlap.isAfter(start)) start = overlap;
    }

    final startKey = DateKeys.toDateKey(start);
    final todayKey = DateKeys.toDateKey(today);
    final existing = await _prayerRepository.existingKeysBetween(
      startKey,
      todayKey,
    );
    final timeService = PrayerTimeService(settings);
    final missed = <DailyPrayerEntry>[];
    var cursor = start;

    while (!cursor.isAfter(today)) {
      final dateKey = DateKeys.toDateKey(cursor);
      final times = timeService.timesFor(cursor);
      for (final prayer in PrayerType.values) {
        final window = timeService.getWindow(dateKey, prayer);
        if (instant.isBefore(window.missedCutoffAt)) continue;
        final marker = '$dateKey|${prayer.dbKey}';
        if (existing.contains(marker)) continue;
        missed.add(
          DailyPrayerEntry(
            dateKey: dateKey,
            prayer: prayer,
            status: PrayerStatus.missed,
            scheduledAt: times.startOf(prayer),
            windowEndAt: window.missedCutoffAt,
            completedAt: null,
            updatedAt: instant,
          ),
        );
      }
      cursor = cursor.add(const Duration(days: 1));
    }

    if (missed.isNotEmpty) {
      final batch = db.batch();
      for (final entry in missed) {
        batch.insert(
          'daily_prayers',
          entry.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
    }
    return missed.length;
  }

  /// Used by the settings screen to seed a fresh install's tracking start.
  Future<void> resetTrackingStart(DateTime start) async {
    final settings = await _settingsRepository.getSettings();
    await _settingsRepository.saveSettings(
      settings.copyWith(trackingStartDate: DateKeys.toDateKey(start)),
    );
  }
}

/// Local alias so this file does not need to depend on sqflite directly.
String prayerPayload({
  required String dateKey,
  required PrayerType prayer,
  required int slot,
}) {
  return jsonEncode({
    'action': 'prayer_nag',
    'dateKey': dateKey,
    'prayer': prayer.dbKey,
    'slot': slot,
  });
}

String preReminderPayload({
  required String dateKey,
  required PrayerType prayer,
}) {
  return jsonEncode({
    'action': 'prayer_pre',
    'dateKey': dateKey,
    'prayer': prayer.dbKey,
  });
}

String alarmTitle(PrayerType prayer, {String? dateKey}) =>
    ArabicStrings.alarmTimeFor.replaceFirst(
      '%s',
      dateKey == null ? prayer.nameAr : prayer.nameForDateKey(dateKey),
    );
