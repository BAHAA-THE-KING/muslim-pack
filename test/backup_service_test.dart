import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:muslim_pack/core/utils/date_keys.dart';
import 'package:muslim_pack/data/local/app_database.dart';
import 'package:muslim_pack/data/repositories/prayer_repository.dart';
import 'package:muslim_pack/data/repositories/qada_repository.dart';
import 'package:muslim_pack/data/repositories/settings_repository.dart';
import 'package:muslim_pack/domain/models/daily_prayer_entry.dart';
import 'package:muslim_pack/domain/models/enums.dart';
import 'package:muslim_pack/services/database_backup_service.dart';

void main() {
  late Directory tempDir;
  late AppDatabase database;
  late SettingsRepository settingsRepository;
  late PrayerRepository prayerRepository;
  late QadaRepository qadaRepository;
  late DatabaseBackupService backupService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('muslim_pack_backup_');
    database = AppDatabase.instance;
    database.usePath(p.join(tempDir.path, 'muslim_pack.db'));
    await database.initMain();

    settingsRepository = SettingsRepository(database: database);
    prayerRepository = PrayerRepository(database: database);
    qadaRepository = QadaRepository(
      database: database,
      prayerRepository: prayerRepository,
    );
    backupService = DatabaseBackupService(database: database);

    final base = await settingsRepository.getSettings();
    await settingsRepository.saveSettings(
      base.copyWith(
        onboarded: true,
        locationName: 'مدينة الاختبار',
        latitude: 24.7136,
        longitude: 46.6753,
      ),
    );
  });

  tearDown(() async {
    await database.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('snapshot can be inspected and restored over mutated live data', () async {
    final todayKey = DateKeys.todayKey();
    final now = DateTime.now();

    await prayerRepository.upsert(
      DailyPrayerEntry(
        dateKey: todayKey,
        prayer: PrayerType.fajr,
        status: PrayerStatus.doneOnTime,
        scheduledAt: now.subtract(const Duration(hours: 6)),
        windowEndAt: now.subtract(const Duration(hours: 5)),
        completedAt: now,
        updatedAt: now,
      ),
    );
    await qadaRepository.setCustomDebt(PrayerType.asr, 3);

    final snapshotPath = p.join(tempDir.path, 'snapshot.db');
    await backupService.createSnapshot(targetPath: snapshotPath);
    expect(File(snapshotPath).existsSync(), isTrue);
    expect(await readBytesOrEmpty(snapshotPath), isNotEmpty);

    final inspection = await backupService.inspectFile(
      snapshotPath,
      sourceLabel: 'snapshot.db',
    );
    expect(inspection.isValid, isTrue, reason: inspection.errorMessage);
    expect(inspection.sourceLabel, 'snapshot.db');
    expect(inspection.daysTracked, 1);
    expect(inspection.totalDonePrayers, 1);
    expect(inspection.totalRemainingDebt, 3);

    // Mutate the live database after the snapshot was taken.
    await qadaRepository.setCustomDebt(PrayerType.asr, 0);
    await prayerRepository.deleteEntry(todayKey, PrayerType.fajr);
    expect((await qadaRepository.getSummary()).totalRemaining, 0);
    expect(await prayerRepository.getEntry(todayKey, PrayerType.fajr), isNull);

    final restored = await backupService.confirmRestoreBackup(inspection);
    expect(restored.locationName, 'مدينة الاختبار');

    final summary = await qadaRepository.getSummary();
    expect(summary.forPrayer(PrayerType.asr).customCount, 3);

    final restoredFajr = await prayerRepository.getEntry(
      todayKey,
      PrayerType.fajr,
    );
    expect(restoredFajr?.status, PrayerStatus.doneOnTime);
  });

  test('inspectFile rejects files that are not SQLite databases', () async {
    final badFile = File(p.join(tempDir.path, 'not_a_backup.db'));
    await badFile.writeAsString('this is not a sqlite database');

    final inspection = await backupService.inspectFile(badFile.path);

    expect(inspection.isValid, isFalse);
    expect(inspection.errorMessage, isNotNull);
  });
}
