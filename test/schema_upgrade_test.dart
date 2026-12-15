import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:muslim_pack/data/local/app_database.dart';
import 'package:muslim_pack/data/repositories/settings_repository.dart';
import 'package:muslim_pack/domain/models/enums.dart';

/// Builds a schema-v1 database the way the first release did (no Sunnah tables),
/// then opens it with the current [AppDatabase] so [onUpgrade] runs.
Future<void> _createLegacyV1Database(String path) async {
  final db = await openDatabase(
    path,
    version: 1,
    singleInstance: false,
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
          count INTEGER NOT NULL DEFAULT 0 CHECK (count >= 0),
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
  );

  final now = DateTime.now().toIso8601String();
  await db.insert('daily_prayers', {
    'date_key': '2026-12-01',
    'prayer': PrayerType.fajr.dbKey,
    'status': PrayerStatus.doneOnTime.dbKey,
    'scheduled_at': now,
    'window_end_at': now,
    'completed_at': now,
    'updated_at': now,
  });
  await db.insert('custom_debts', {
    'prayer': PrayerType.asr.dbKey,
    'count': 7,
    'updated_at': now,
  });
  await db.insert('qada_logs', {
    'prayer': PrayerType.asr.dbKey,
    'resolved_source': QadaResolvedSource.custom.dbKey,
    'resolved_date_key': null,
    'created_at': now,
  });
  await db.insert('app_settings', {
    'key': 'onboarded',
    'value': 'true',
  });
  await db.insert('app_settings', {
    'key': 'location_name',
    'value': 'مدينة قديمة',
  });
  await db.insert('app_settings', {
    'key': 'tracking_start_date',
    'value': '2026-11-01',
  });
  await db.close();
}

void main() {
  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('muslim_pack_upgrade_');
  });

  tearDown(() async {
    await AppDatabase.instance.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('schema v1 → v2 upgrade keeps prayers, qada, and settings', () async {
    final path = p.join(tempDir.path, 'muslim_pack.db');
    await _createLegacyV1Database(path);

    final database = AppDatabase.instance;
    database.usePath(path);
    await database.initMain();
    await SettingsRepository(database: database).ensureDefaults();

    final db = await database.database;

    // User rows from the old install must still be present.
    final prayers = await db.query('daily_prayers');
    expect(prayers, hasLength(1));
    expect(prayers.first['status'], PrayerStatus.doneOnTime.dbKey);

    final debts = await db.query(
      'custom_debts',
      where: 'prayer = ?',
      whereArgs: [PrayerType.asr.dbKey],
    );
    expect(debts, hasLength(1));
    expect(debts.first['count'], 7);

    final logs = await db.query('qada_logs');
    expect(logs, hasLength(1));

    final settings = await db.query('app_settings');
    final map = {
      for (final row in settings) row['key'] as String: row['value'] as String,
    };
    expect(map['onboarded'], 'true');
    expect(map['location_name'], 'مدينة قديمة');
    expect(map['tracking_start_date'], '2026-11-01');
    // New keys appear via ensureDefaults, without wiping old ones.
    expect(map.containsKey('theme_seed_hex'), isTrue);

    // Additive migration created the Sunnah table.
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'daily_sunnahs'",
    );
    expect(tables, isNotEmpty);

    // Schema version bumped; file was not recreated from scratch.
    expect(await db.getVersion(), AppDatabase.schemaVersion);
  });
}
