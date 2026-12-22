import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:muslim_pack/data/local/app_database.dart';
import 'package:muslim_pack/data/repositories/sunnah_repository.dart';
import 'package:muslim_pack/domain/models/app_settings.dart';
import 'package:muslim_pack/domain/models/calendar_day_tier.dart';
import 'package:muslim_pack/domain/models/day_timespan.dart';
import 'package:muslim_pack/domain/models/enums.dart';
import 'package:muslim_pack/domain/models/sunnah_models.dart';
import 'package:muslim_pack/services/prayer_time_service.dart';

void main() {
  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('muslim_pack_sunnah_');
  });

  tearDown(() async {
    await AppDatabase.instance.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('AppDatabase v1 -> v2 migration', () {
    test('adds daily_sunnahs while preserving v1 data', () async {
      final path = p.join(tempDir.path, 'v1.db');
      final v1 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE daily_prayers (
                date_key TEXT NOT NULL,
                prayer TEXT NOT NULL,
                status TEXT NOT NULL,
                scheduled_at TEXT NOT NULL,
                window_end_at TEXT NOT NULL,
                completed_at TEXT,
                updated_at TEXT NOT NULL,
                PRIMARY KEY (date_key, prayer)
              )
            ''');
            await db.execute('''
              CREATE TABLE custom_debts (
                prayer TEXT PRIMARY KEY,
                count INTEGER NOT NULL DEFAULT 0,
                updated_at TEXT NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE qada_logs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                prayer TEXT NOT NULL,
                resolved_source TEXT NOT NULL,
                resolved_date_key TEXT,
                created_at TEXT NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE app_settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
              )
            ''');
          },
        ),
      );
      await v1.insert('custom_debts', {
        'prayer': 'fajr',
        'count': 7,
        'updated_at': DateTime.now().toIso8601String(),
      });
      await v1.close();

      final database = AppDatabase.instance;
      database.usePath(path);
      await database.initMain();
      final live = await database.database;

      expect(await live.getVersion(), 2);
      final tables = await live.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final names = {
        for (final row in tables) row['name']?.toString() ?? '',
      };
      expect(names, contains('daily_sunnahs'));

      final debt = await live.query(
        'custom_debts',
        where: 'prayer = ?',
        whereArgs: ['fajr'],
      );
      expect(debt.single['count'], 7);
    });
  });

  group('SunnahRepository', () {
    late AppDatabase database;
    late SunnahRepository repository;

    setUp(() async {
      database = AppDatabase.instance;
      database.usePath(p.join(tempDir.path, 'sunnah.db'));
      await database.initMain();
      repository = SunnahRepository(database: database);
    });

    test('toggles a Sunnah on and off', () async {
      const dateKey = '2026-06-12';
      final added = await repository.toggle(
        dateKey,
        SunnahType.fajrBefore,
        defaultRakahs: SunnahType.fajrBefore.defaultRakahs,
      );
      expect(added, isTrue);

      var entries = await repository.getByDateKey(dateKey);
      expect(entries[SunnahType.fajrBefore]?.rakahs, 2);

      final removed = await repository.toggle(
        dateKey,
        SunnahType.fajrBefore,
        defaultRakahs: SunnahType.fajrBefore.defaultRakahs,
      );
      expect(removed, isFalse);
      entries = await repository.getByDateKey(dateKey);
      expect(entries, isEmpty);
    });

    test('upserts custom rak\'ah counts and reads a range', () async {
      await repository.upsertRakahs('2026-06-12', SunnahType.duha, 6);
      await repository.upsertRakahs('2026-06-12', SunnahType.witr, 3);
      await repository.upsertRakahs('2026-06-13', SunnahType.duha, 4);

      final day = await repository.getByDateKey('2026-06-12');
      expect(day[SunnahType.duha]?.rakahs, 6);
      expect(day[SunnahType.witr]?.rakahs, 3);

      final range = await repository.getBetween('2026-06-12', '2026-06-13');
      expect(range.keys, containsAll(['2026-06-12', '2026-06-13']));
      expect(range['2026-06-13']?[SunnahType.duha]?.rakahs, 4);

      await repository.remove('2026-06-12', SunnahType.witr);
      final afterRemove = await repository.getByDateKey('2026-06-12');
      expect(afterRemove.containsKey(SunnahType.witr), isFalse);
    });

    test('legacy Ishraq logs are read as Duha and cleared with Duha', () async {
      final db = await database.database;
      await db.insert('daily_sunnahs', {
        'date_key': '2026-06-12',
        'sunnah_key': 'ishraq',
        'rakahs': 2,
        'completed_at': '2026-06-12T06:00:00.000',
        'updated_at': '2026-06-12T06:00:00.000',
      });

      final loaded = await repository.getByDateKey('2026-06-12');
      expect(loaded[SunnahType.duha]?.rakahs, 2);

      await repository.remove('2026-06-12', SunnahType.duha);
      expect(await repository.getByDateKey('2026-06-12'), isEmpty);
      expect(await db.query('daily_sunnahs'), isEmpty);
    });
  });

  group('Friday Rawatib rule', () {
    test('excludes pre-Dhuhr Rawatib on Friday only', () {
      final friday = DateTime(2026, 6, 12);
      final thursday = DateTime(2026, 6, 11);
      final settings = AppSettings.defaults();

      final fridayRawatib = SunnahCatalog.requiredRawatibForDate(
        friday,
        settings,
      );
      final thursdayRawatib = SunnahCatalog.requiredRawatibForDate(
        thursday,
        settings,
      );

      expect(fridayRawatib, isNot(contains(SunnahType.dhuhrBefore)));
      expect(thursdayRawatib, contains(SunnahType.dhuhrBefore));
      expect(
        thursdayRawatib.length,
        fridayRawatib.length + 1,
      );
    });
  });

  group('CalendarDayTierResolver', () {
    final date = DateTime(2026, 6, 11); // Thursday
    final settings = AppSettings.defaults();

    Map<PrayerType, PrayerStatus> allDone({bool anyQada = false}) {
      return {
        for (final prayer in PrayerType.values)
          prayer: anyQada && prayer == PrayerType.asr
              ? PrayerStatus.qadaDone
              : PrayerStatus.doneOnTime,
      };
    }

    test('returns none when the day is not tracked', () {
      expect(
        CalendarDayTierResolver.resolve(
          tracked: false,
          statuses: allDone(),
          completedSunnahs: const {},
          settings: settings,
          date: date,
        ),
        CalendarDayTier.none,
      );
    });

    test('returns none when fewer than five fards are complete', () {
      final statuses = allDone()..remove(PrayerType.isha);
      expect(
        CalendarDayTierResolver.resolve(
          tracked: true,
          statuses: statuses,
          completedSunnahs: const {},
          settings: settings,
          date: date,
        ),
        CalendarDayTier.none,
      );
    });

    test('returns none when tier styles are disabled', () {
      expect(
        CalendarDayTierResolver.resolve(
          tracked: true,
          statuses: allDone(),
          completedSunnahs: const {},
          settings: settings.copyWith(calendarTierStylesEnabled: false),
          date: date,
        ),
        CalendarDayTier.none,
      );
    });

    test('returns rare when a fard was made up via Qada', () {
      expect(
        CalendarDayTierResolver.resolve(
          tracked: true,
          statuses: allDone(anyQada: true),
          completedSunnahs: const {},
          settings: settings,
          date: date,
        ),
        CalendarDayTier.rare,
      );
    });

    test('returns epic for all five on time without Rawatib', () {
      expect(
        CalendarDayTierResolver.resolve(
          tracked: true,
          statuses: allDone(),
          completedSunnahs: const {},
          settings: settings,
          date: date,
        ),
        CalendarDayTier.epic,
      );
    });

    test('returns legendary when all required Rawatib are complete', () {
      final rawatib = SunnahCatalog.requiredRawatibForDate(date, settings);
      expect(
        CalendarDayTierResolver.resolve(
          tracked: true,
          statuses: allDone(),
          completedSunnahs: rawatib.toSet(),
          settings: settings,
          date: date,
        ),
        CalendarDayTier.legendary,
      );
    });

    test('returns mythic when Rawatib and top Nawafil are complete', () {
      final completed = <SunnahType>{
        ...SunnahCatalog.requiredRawatibForDate(date, settings),
        ...SunnahCatalog.topTierNawafil(settings),
      };
      expect(
        CalendarDayTierResolver.resolve(
          tracked: true,
          statuses: allDone(),
          completedSunnahs: completed,
          settings: settings,
          date: date,
        ),
        CalendarDayTier.mythic,
      );
    });

    test('returns epic when Sunnah tracking is disabled', () {
      expect(
        CalendarDayTierResolver.resolve(
          tracked: true,
          statuses: allDone(),
          completedSunnahs: const {},
          settings: settings.copyWith(sunnahEnabled: false),
          date: date,
        ),
        CalendarDayTier.epic,
      );
    });
  });

  group('DayTimespanResolver', () {
    DateTime at(int hour, int minute) => DateTime(2026, 6, 12, hour, minute);

    final today = PrayerDayTimes(
      dateKey: '2026-06-12',
      fajr: at(4, 0),
      sunrise: at(5, 0),
      dhuhr: at(12, 0),
      asr: at(15, 30),
      maghrib: at(19, 0),
      isha: at(20, 30),
      middleOfTheNight: DateTime(2026, 6, 13, 0, 15),
      lastThirdOfTheNight: DateTime(2026, 6, 13, 2, 40),
      tomorrowFajr: DateTime(2026, 6, 13, 4, 0),
    );
    final yesterday = PrayerDayTimes(
      dateKey: '2026-06-11',
      fajr: DateTime(2026, 6, 11, 4, 0),
      sunrise: DateTime(2026, 6, 11, 5, 0),
      dhuhr: DateTime(2026, 6, 11, 12, 0),
      asr: DateTime(2026, 6, 11, 15, 30),
      maghrib: DateTime(2026, 6, 11, 19, 0),
      isha: DateTime(2026, 6, 11, 20, 30),
      middleOfTheNight: DateTime(2026, 6, 12, 0, 15),
      lastThirdOfTheNight: DateTime(2026, 6, 12, 2, 40),
      tomorrowFajr: DateTime(2026, 6, 12, 4, 0),
    );

    DayTimespanSnapshot resolveAt(DateTime now) =>
        DayTimespanResolver.resolve(
          now: now,
          today: today,
          yesterday: yesterday,
        );

    test('resolves all eight daytime spans', () {
      expect(resolveAt(at(3, 30)).timespan, DayTimespan.lateNight);
      expect(resolveAt(at(4, 30)).timespan, DayTimespan.preDawn);
      expect(resolveAt(at(5, 10)).timespan, DayTimespan.sunrise);
      expect(resolveAt(at(8, 0)).timespan, DayTimespan.morningDuha);
      expect(resolveAt(at(13, 0)).timespan, DayTimespan.midday);
      expect(resolveAt(at(16, 0)).timespan, DayTimespan.afternoon);
      expect(resolveAt(at(18, 50)).timespan, DayTimespan.sunset);
      expect(resolveAt(at(21, 0)).timespan, DayTimespan.night);
      expect(resolveAt(at(23, 59)).timespan, DayTimespan.night);
    });

    test('resolves the late-night tail after Islamic midnight', () {
      final late = resolveAt(DateTime(2026, 6, 13, 2, 0));
      expect(late.timespan, DayTimespan.lateNight);
      expect(late.progress, inInclusiveRange(0, 1));
    });

    test('handles 00:01 before Fajr using yesterday\'s night', () {
      final justAfterMidnight = resolveAt(DateTime(2026, 6, 12, 0, 1));
      expect(justAfterMidnight.timespan, DayTimespan.night);
    });

    test('keeps progress inside [0, 1]', () {
      for (final now in [at(4, 30), at(7, 0), at(17, 0), at(22, 0)]) {
        final snapshot = resolveAt(now);
        expect(snapshot.progress, inInclusiveRange(0, 1));
      }
    });
  });
}
