import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:muslim_pack/core/utils/date_keys.dart';
import 'package:muslim_pack/data/local/app_database.dart';
import 'package:muslim_pack/data/repositories/prayer_repository.dart';
import 'package:muslim_pack/data/repositories/qada_repository.dart';
import 'package:muslim_pack/data/repositories/settings_repository.dart';
import 'package:muslim_pack/domain/models/app_settings.dart';
import 'package:muslim_pack/domain/models/daily_prayer_entry.dart';
import 'package:muslim_pack/domain/models/enums.dart';
import 'package:muslim_pack/services/prayer_reconciliation_service.dart';
import 'package:muslim_pack/services/prayer_time_service.dart';

void main() {
  late Directory tempDir;
  late AppDatabase database;
  late SettingsRepository settingsRepository;
  late PrayerRepository prayerRepository;
  late QadaRepository qadaRepository;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('muslim_pack_qada_');
    database = AppDatabase.instance;
    database.usePath(p.join(tempDir.path, 'muslim_pack.db'));
    await database.initMain();

    settingsRepository = SettingsRepository(database: database);
    prayerRepository = PrayerRepository(database: database);
    qadaRepository = QadaRepository(
      database: database,
      prayerRepository: prayerRepository,
    );
  });

  tearDown(() async {
    await database.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<AppSettings> seedOnboardedSettings({required String startKey}) async {
    final base = await settingsRepository.getSettings();
    final next = base.copyWith(
      onboarded: true,
      trackingStartDate: startKey,
      latitude: 21.4225,
      longitude: 39.8262,
      calculationMethod: 'umm_al_qura',
    );
    await settingsRepository.saveSettings(next);
    return next;
  }

  DailyPrayerEntry missedEntry(
    String dateKey,
    PrayerType prayer,
    DateTime now,
  ) {
    final day = DateKeys.fromDateKey(dateKey);
    return DailyPrayerEntry(
      dateKey: dateKey,
      prayer: prayer,
      status: PrayerStatus.missed,
      scheduledAt: day.add(Duration(hours: 12 + prayer.index)),
      windowEndAt: day.add(Duration(hours: 13 + prayer.index)),
      completedAt: null,
      updatedAt: now,
    );
  }

  group('QadaRepository', () {
    test('payOneQada decrements custom debt and undo restores it', () async {
      await qadaRepository.setCustomDebt(PrayerType.fajr, 2);

      final result = await qadaRepository.payOneQada(PrayerType.fajr);

      expect(result.paid, isTrue);
      expect(result.source, QadaResolvedSource.custom);
      expect(result.remainingTotal, 1);
      expect(await qadaRepository.getCustomCount(PrayerType.fajr), 1);

      final log = await qadaRepository.latestLog(filterPrayer: PrayerType.fajr);
      expect(log, isNotNull);
      expect(log!.resolvedSource, QadaResolvedSource.custom);
      expect(log.resolvedDateKey, isNull);

      expect(
        await qadaRepository.undoLastQada(filterPrayer: PrayerType.fajr),
        isTrue,
      );
      expect(await qadaRepository.getCustomCount(PrayerType.fajr), 2);
      expect(
        await qadaRepository.latestLog(filterPrayer: PrayerType.fajr),
        isNull,
      );
    });

    test('payOneQada heals the oldest missed calendar day, then undo reopens it',
        () async {
      final now = DateKeys.normalizeDay(DateTime.now());
      final olderKey = DateKeys.toDateKey(now.subtract(const Duration(days: 2)));
      final newerKey = DateKeys.toDateKey(now.subtract(const Duration(days: 1)));

      await prayerRepository.upsert(
        missedEntry(olderKey, PrayerType.dhuhr, now),
      );
      await prayerRepository.upsert(
        missedEntry(newerKey, PrayerType.dhuhr, now),
      );

      final result = await qadaRepository.payOneQada(
        PrayerType.dhuhr,
        now: now,
      );

      expect(result.source, QadaResolvedSource.calendar);
      expect(result.healedDateKey, olderKey);
      expect(result.remainingTotal, 1);

      final healed = await prayerRepository.getEntry(
        olderKey,
        PrayerType.dhuhr,
      );
      expect(healed?.status, PrayerStatus.qadaDone);
      expect(
        (await prayerRepository.getEntry(newerKey, PrayerType.dhuhr))?.status,
        PrayerStatus.missed,
      );

      expect(
        await qadaRepository.undoLastQada(filterPrayer: PrayerType.dhuhr),
        isTrue,
      );
      final reopened = await prayerRepository.getEntry(
        olderKey,
        PrayerType.dhuhr,
      );
      expect(reopened?.status, PrayerStatus.missed);
      expect(reopened?.completedAt, isNull);
    });

    test('payOneQada reports no debt when nothing remains', () async {
      final result = await qadaRepository.payOneQada(PrayerType.isha);
      expect(result.paid, isFalse);
      expect(result.source, isNull);
      expect(result.remainingTotal, 0);
    });

    test('summary lists missed calendar prayers from oldest to newest', () async {
      final now = DateKeys.normalizeDay(DateTime.now());
      final olderKey = DateKeys.toDateKey(now.subtract(const Duration(days: 3)));
      final newerKey = DateKeys.toDateKey(now.subtract(const Duration(days: 1)));

      await prayerRepository.upsert(
        missedEntry(newerKey, PrayerType.isha, now),
      );
      await prayerRepository.upsert(
        missedEntry(olderKey, PrayerType.maghrib, now),
      );
      await prayerRepository.upsert(
        missedEntry(olderKey, PrayerType.fajr, now),
      );

      final summary = await qadaRepository.getSummary();

      expect(
        summary.missedEntries.map((entry) => '${entry.dateKey}:${entry.prayer.dbKey}'),
        ['$olderKey:fajr', '$olderKey:maghrib', '$newerKey:isha'],
      );
    });

    test('paySpecificCalendarMissed heals that day and leaves custom debt', () async {
      final now = DateKeys.normalizeDay(DateTime.now());
      final olderKey = DateKeys.toDateKey(now.subtract(const Duration(days: 2)));
      final newerKey = DateKeys.toDateKey(now.subtract(const Duration(days: 1)));
      await qadaRepository.setCustomDebt(PrayerType.asr, 2);
      await prayerRepository.upsert(missedEntry(olderKey, PrayerType.asr, now));
      await prayerRepository.upsert(missedEntry(newerKey, PrayerType.asr, now));

      final result = await qadaRepository.paySpecificCalendarMissed(
        dateKey: newerKey,
        prayer: PrayerType.asr,
        now: now,
      );

      expect(result.paid, isTrue);
      expect(result.healedDateKey, newerKey);
      expect(await qadaRepository.getCustomCount(PrayerType.asr), 2);
      expect(
        (await prayerRepository.getEntry(olderKey, PrayerType.asr))?.status,
        PrayerStatus.missed,
      );
      expect(
        (await prayerRepository.getEntry(newerKey, PrayerType.asr))?.status,
        PrayerStatus.qadaDone,
      );
    });

    test('summary combines custom debt with calendar misses', () async {
      await qadaRepository.setCustomDebt(PrayerType.asr, 4);
      final todayKey = DateKeys.todayKey();
      await prayerRepository.upsert(
        missedEntry(todayKey, PrayerType.maghrib, DateTime.now()),
      );

      final summary = await qadaRepository.getSummary();

      expect(summary.forPrayer(PrayerType.asr).customCount, 4);
      expect(summary.forPrayer(PrayerType.maghrib).calendarMissedCount, 1);
      expect(summary.totalCustomCount, 4);
      expect(summary.totalCalendarMissedCount, 1);
      expect(summary.totalRemaining, 5);
    });
  });

  group('PrayerReconciliationService', () {
    test(
      'inserts expired rows once and leaves cross-midnight Isha pending',
      () async {
        final today = DateKeys.normalizeDay(DateTime.now());
        final yesterday = today.subtract(const Duration(days: 1));
        final yesterdayKey = DateKeys.toDateKey(yesterday);

        final settings = await seedOnboardedSettings(startKey: yesterdayKey);
        final timeService = PrayerTimeService(settings);
        final yesterdayTimes = timeService.timesFor(yesterday);

        // Just after yesterday's Isha adhan, before its Fajr cutoff.
        final instant = yesterdayTimes.isha.add(const Duration(minutes: 1));

        final service = PrayerReconciliationService(
          database: database,
          settingsRepository: settingsRepository,
          prayerRepository: prayerRepository,
        );

        final firstRun = await service.reconcile(now: instant);
        expect(firstRun, 4);

        final entries = await prayerRepository.getByDateKey(yesterdayKey);
        expect(entries.length, 4);
        expect(
          entries.every((entry) => entry.status == PrayerStatus.missed),
          isTrue,
        );
        expect(
          entries.any((entry) => entry.prayer == PrayerType.isha),
          isFalse,
        );

        final secondRun = await service.reconcile(now: instant);
        expect(secondRun, 0);

        // Between midnight and Fajr the active window is yesterday's Isha.
        final justAfterMidnight = yesterday.add(
          const Duration(days: 1, minutes: 1),
        );
        final active = timeService.findActiveWindow(justAfterMidnight);
        expect(active, isNotNull);
        expect(active!.prayer, PrayerType.isha);
        expect(active.dateKey, yesterdayKey);
      },
    );

    test('returns zero before onboarding', () async {
      final service = PrayerReconciliationService(
        database: database,
        settingsRepository: settingsRepository,
        prayerRepository: prayerRepository,
      );

      expect(await service.reconcile(), 0);
      expect(await prayerRepository.existingKeys(), isEmpty);
    });
  });
}
