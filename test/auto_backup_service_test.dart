import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:muslim_pack/core/utils/date_keys.dart';
import 'package:muslim_pack/data/local/app_database.dart';
import 'package:muslim_pack/data/repositories/prayer_repository.dart';
import 'package:muslim_pack/data/repositories/qada_repository.dart';
import 'package:muslim_pack/data/repositories/settings_repository.dart';
import 'package:muslim_pack/domain/models/backup_models.dart';
import 'package:muslim_pack/domain/models/daily_prayer_entry.dart';
import 'package:muslim_pack/domain/models/enums.dart';
import 'package:muslim_pack/services/auto_backup_service.dart';
import 'package:muslim_pack/services/database_backup_service.dart';
import 'package:muslim_pack/services/storage_access_service.dart';

class _FakeStorageAccess extends StorageAccessService {
  _FakeStorageAccess({required this.publicRoot});

  final String publicRoot;
  bool granted = true;
  bool requestResult = true;

  @override
  Future<int> sdkInt() async => 33;

  @override
  Future<String> publicRootPath() async => publicRoot;

  @override
  Future<bool> isGranted() async => granted;

  @override
  Future<bool> request() async {
    granted = requestResult;
    return requestResult;
  }
}

void main() {
  late Directory tempDir;
  late Directory publicRoot;
  late Directory appTemp;
  late AppDatabase database;
  late SettingsRepository settingsRepository;
  late PrayerRepository prayerRepository;
  late QadaRepository qadaRepository;
  late DatabaseBackupService backupService;
  late _FakeStorageAccess storage;
  late AutoBackupService autoBackupService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('muslim_pack_auto_backup_');
    publicRoot = Directory(p.join(tempDir.path, 'public'));
    appTemp = Directory(p.join(tempDir.path, 'app_temp'));
    await publicRoot.create(recursive: true);
    await appTemp.create(recursive: true);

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
    storage = _FakeStorageAccess(publicRoot: publicRoot.path);
    autoBackupService = AutoBackupService(
      database: database,
      backupService: backupService,
      settingsRepository: settingsRepository,
      storageAccess: storage,
      publicRootPath: publicRoot.path,
      tempRootPath: appTemp.path,
    );

    final base = await settingsRepository.getSettings();
    await settingsRepository.saveSettings(base.copyWith(onboarded: true));
  });

  tearDown(() async {
    await database.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('creates Muslim Pack/backups/YYYY-MM-DD.db and marks lastBackupAt', () async {
    final now = DateTime(2026, 12, 18);
    final result = await autoBackupService.ensureDailyBackup(now: now);

    expect(result.status, AutoBackupStatus.created);
    expect(
      result.path,
      p.join(publicRoot.path, 'Muslim Pack', 'backups', '2026-12-18.db'),
    );
    final file = File(result.path!);
    expect(await file.exists(), isTrue);
    expect(await file.length(), greaterThan(0));

    final settings = await settingsRepository.getSettings();
    expect(settings.lastBackupAt, now.toIso8601String());

    final files = await autoBackupService.listBackups();
    expect(files, hasLength(1));
    expect(files.first.name, '2026-12-18.db');

    final inspection = await autoBackupService.inspectAutoBackup(files.first);
    expect(inspection.isValid, isTrue, reason: inspection.errorMessage);
    expect(inspection.sourceLabel, '2026-12-18.db');
    expect(File(files.first.path).existsSync(), isTrue);
    await backupService.discardInspection(inspection);
  });

  test('does not duplicate the same day backup', () async {
    final first = await autoBackupService.ensureDailyBackup(
      now: DateTime(2026, 12, 18, 0, 1),
    );
    final second = await autoBackupService.ensureDailyBackup(
      now: DateTime(2026, 12, 18, 18),
    );

    expect(first.status, AutoBackupStatus.created);
    expect(second.status, AutoBackupStatus.alreadyExists);
    expect(second.path, first.path);
    expect(await autoBackupService.listBackups(), hasLength(1));
  });

  test('force replaces today backup with fresh data', () async {
    final first = await autoBackupService.ensureDailyBackup(
      now: DateTime(2026, 12, 18, 1),
    );
    expect(first.status, AutoBackupStatus.created);
    final firstInspection = await autoBackupService.inspectAutoBackup(
      (await autoBackupService.listBackups()).first,
    );
    expect(firstInspection.isValid, isTrue);
    expect(firstInspection.totalRemainingDebt, 0);
    await backupService.discardInspection(firstInspection);

    await qadaRepository.setCustomDebt(PrayerType.asr, 5);
    final later = DateTime(2026, 12, 18, 12);
    final second = await autoBackupService.ensureDailyBackup(
      now: later,
      force: true,
    );

    expect(second.status, AutoBackupStatus.created);
    expect(second.path, first.path);
    expect(await autoBackupService.listBackups(), hasLength(1));
    expect(
      (await settingsRepository.getSettings()).lastBackupAt,
      later.toIso8601String(),
    );

    final secondInspection = await autoBackupService.inspectAutoBackup(
      (await autoBackupService.listBackups()).first,
    );
    expect(secondInspection.isValid, isTrue);
    expect(secondInspection.totalRemainingDebt, 5);
    await backupService.discardInspection(secondInspection);
  });

  test('skips when automatic backup is disabled', () async {
    final current = await settingsRepository.getSettings();
    await settingsRepository.saveSettings(
      current.copyWith(autoBackupEnabled: false),
    );

    final result = await autoBackupService.ensureDailyBackup(
      now: DateTime(2026, 12, 18),
    );

    expect(result.status, AutoBackupStatus.skippedDisabled);
    expect(Directory(p.join(publicRoot.path, 'Muslim Pack')).existsSync(), isFalse);
  });

  test('returns permissionRequired when storage access is missing', () async {
    storage.granted = false;

    final result = await autoBackupService.ensureDailyBackup(
      now: DateTime(2026, 12, 18),
    );

    expect(result.status, AutoBackupStatus.permissionRequired);
    expect(Directory(p.join(publicRoot.path, 'Muslim Pack')).existsSync(), isFalse);
  });

  test('skips when not onboarded', () async {
    final current = await settingsRepository.getSettings();
    await settingsRepository.saveSettings(
      current.copyWith(onboarded: false),
    );

    final result = await autoBackupService.ensureDailyBackup(
      now: DateTime(2026, 12, 18),
    );

    expect(result.status, AutoBackupStatus.notOnboarded);
    expect(Directory(p.join(publicRoot.path, 'Muslim Pack')).existsSync(), isFalse);
  });

  test('listBackups ignores unrelated files and sorts newest first', () async {
    final backupDir = Directory(
      p.join(publicRoot.path, 'Muslim Pack', 'backups'),
    );
    await backupDir.create(recursive: true);
    await File(p.join(backupDir.path, '2026-12-16.db')).writeAsString('old');
    await File(p.join(backupDir.path, '2026-12-18.db')).writeAsString('new');
    await File(p.join(backupDir.path, 'notes.txt')).writeAsString('ignore');
    await File(
      p.join(backupDir.path, '2026-12-18.db.tmp'),
    ).writeAsString('ignore');
    await File(p.join(backupDir.path, '.backup.lock')).writeAsString('lock');
    await Directory(p.join(backupDir.path, '2024-01-01.db')).create();

    final files = await autoBackupService.listBackups();

    expect(files.map((file) => file.name).toList(), [
      '2026-12-18.db',
      '2026-12-16.db',
    ]);
    expect(files.first.backupDate, DateTime(2026, 12, 18));
    expect(files.first.sizeBytes, 3);
  });

  test('keeps old backups forever (no automatic pruning)', () async {
    final backupDir = Directory(
      p.join(publicRoot.path, 'Muslim Pack', 'backups'),
    );
    await backupDir.create(recursive: true);
    final ancient = File(p.join(backupDir.path, '2020-01-01.db'));
    await ancient.writeAsString('ancient backup');

    for (final day in [16, 17, 18]) {
      final result = await autoBackupService.ensureDailyBackup(
        now: DateTime(2026, 12, day),
      );
      expect(result.status, AutoBackupStatus.created);
    }

    final files = await autoBackupService.listBackups();
    expect(files.map((file) => file.name).toList(), [
      '2026-12-18.db',
      '2026-12-17.db',
      '2026-12-16.db',
      '2020-01-01.db',
    ]);
    expect(ancient.existsSync(), isTrue);
  });

  test('inspectAutoBackup restores from a staging copy and preserves source', () async {
    final todayKey = DateKeys.todayKey(DateTime(2026, 12, 18));
    final timestamp = DateTime(2026, 12, 18, 0, 0);
    await prayerRepository.upsert(
      DailyPrayerEntry(
        dateKey: todayKey,
        prayer: PrayerType.fajr,
        status: PrayerStatus.doneOnTime,
        scheduledAt: timestamp.subtract(const Duration(hours: 6)),
        windowEndAt: timestamp.subtract(const Duration(hours: 5)),
        completedAt: timestamp,
        updatedAt: timestamp,
      ),
    );
    await qadaRepository.setCustomDebt(PrayerType.asr, 4);

    final created = await autoBackupService.ensureDailyBackup(
      now: DateTime(2026, 12, 18, 6),
    );
    expect(created.status, AutoBackupStatus.created);

    await qadaRepository.setCustomDebt(PrayerType.asr, 0);
    await prayerRepository.deleteEntry(todayKey, PrayerType.fajr);
    expect((await qadaRepository.getSummary()).totalRemaining, 0);
    expect(await prayerRepository.getEntry(todayKey, PrayerType.fajr), isNull);

    final file = (await autoBackupService.listBackups()).first;
    final inspection = await autoBackupService.inspectAutoBackup(file);
    expect(inspection.isValid, isTrue, reason: inspection.errorMessage);
    expect(inspection.deleteStagingOnRestore, isTrue);
    expect(inspection.sourcePath, file.path);
    expect(File(inspection.stagingPath!).existsSync(), isTrue);
    expect(File(file.path).existsSync(), isTrue);

    await backupService.confirmRestoreBackup(inspection);

    final summary = await qadaRepository.getSummary();
    expect(summary.forPrayer(PrayerType.asr).customCount, 4);
    expect(
      (await prayerRepository.getEntry(todayKey, PrayerType.fajr))?.status,
      PrayerStatus.doneOnTime,
    );
    expect(File(file.path).existsSync(), isTrue);
    expect(File(file.path).lengthSync(), greaterThan(0));
    expect(File(inspection.stagingPath!).existsSync(), isFalse);
  });

  test('discardInspection removes only the staging copy', () async {
    await autoBackupService.ensureDailyBackup(now: DateTime(2026, 12, 18));
    final file = (await autoBackupService.listBackups()).first;
    final inspection = await autoBackupService.inspectAutoBackup(file);
    expect(inspection.isValid, isTrue);
    final staging = File(inspection.stagingPath!);
    expect(staging.existsSync(), isTrue);

    await backupService.discardInspection(inspection);

    expect(staging.existsSync(), isFalse);
    expect(File(file.path).existsSync(), isTrue);
  });

  test('deleteBackup removes the selected public file', () async {
    await autoBackupService.ensureDailyBackup(now: DateTime(2026, 12, 18));
    final file = (await autoBackupService.listBackups()).first;

    await autoBackupService.deleteBackup(file);

    expect(File(file.path).existsSync(), isFalse);
    expect(await autoBackupService.listBackups(), isEmpty);
  });
}
