import 'dart:io';
import 'dart:typed_data';

import 'package:alarm/alarm.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';

import '../core/constants/arabic_strings.dart';
import '../data/local/app_database.dart';
import '../data/repositories/settings_repository.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/backup_models.dart';
import 'prayer_reconciliation_service.dart';
import 'reminder_scheduler_service.dart';

/// WAL-safe export/import of the whole SQLite database.
class DatabaseBackupService {
  DatabaseBackupService({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  static const List<String> requiredTables = [
    'daily_prayers',
    'custom_debts',
    'qada_logs',
    'app_settings',
  ];

  static final DateFormat _stampFormat = DateFormat('yyyyMMdd_HHmm');

  String _backupFileName([DateTime? now]) =>
      '${ArabicStrings.backupFilePrefix}_${_stampFormat.format(now ?? DateTime.now())}.db';

  Future<String> _tempBackupPath() async {
    final dir = await getTemporaryDirectory();
    final now = DateTime.now();
    final stamp = _stampFormat.format(now);
    return p.join(
      dir.path,
      '${ArabicStrings.backupFilePrefix}_${stamp}_${now.microsecondsSinceEpoch}.db',
    );
  }

  Future<void> markLastBackupAt(DateTime at) async {
    await SettingsRepository(
      database: _database,
    ).setValue('last_backup_at', at.toIso8601String());
  }

  /// Creates a consistent snapshot using `VACUUM INTO`.
  Future<String> createSnapshot({
    String? targetPath,
    bool markAsLastBackup = true,
  }) async {
    final db = await _database.database;
    final path = targetPath ?? await _tempBackupPath();
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
    final parent = Directory(p.dirname(path));
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }

    try {
      await db.execute('VACUUM INTO ?', [path]);
    } catch (_) {
      // Fallback: checkpoint the WAL and copy the main file bytes.
      await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
      final source = File(await _database.path);
      await source.copy(path);
    }

    if (markAsLastBackup) {
      await markLastBackupAt(DateTime.now());
    }
    return path;
  }

  Future<Uri?> exportToSaveDialog() async {
    final path = await createSnapshot();
    final bytes = await File(path).readAsBytes();
    return FilePicker.saveFile(
      dialogTitle: ArabicStrings.saveDbFile,
      fileName: _backupFileName(),
      bytes: bytes,
      mimeType: 'application/octet-stream',
    );
  }

  Future<void> exportToShareSheet() async {
    final path = await createSnapshot();
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(path, mimeType: 'application/octet-stream'),
        ],
        title: ArabicStrings.backupShareTitle,
      ),
    );
  }

  /// Opens the picker, stages the chosen file, validates it, and returns a
  /// preview. Nothing is restored until [confirmRestoreBackup] is called.
  Future<BackupInspectionResult?> pickAndInspectBackup() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: ArabicStrings.importDbFile,
      type: FileType.any,
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    final dir = await getTemporaryDirectory();
    final stagingPath = p.join(dir.path, 'import_staging.db');
    final staging = File(stagingPath);
    if (await staging.exists()) {
      await staging.delete();
    }
    await staging.writeAsBytes(bytes, flush: true);

    return inspectFile(
      stagingPath,
      sourceLabel: picked.name,
      stagingPath: stagingPath,
      deleteStagingOnRestore: true,
    );
  }

  /// Validates any `.db` file. Exposed for tests.
  Future<BackupInspectionResult> inspectFile(
    String path, {
    String? sourceLabel,
    String? stagingPath,
    String? sourcePath,
    bool deleteStagingOnRestore = false,
  }) async {
    final file = File(path);
    if (!await file.exists()) {
      return BackupInspectionResult.invalid(
        ArabicStrings.backupInvalid,
      );
    }
    final handle = await file.openRead(0, 16).first;
    final header = String.fromCharCodes(handle);
    if (header != 'SQLite format 3\u0000') {
      return BackupInspectionResult.invalid(
        ArabicStrings.backupInvalid,
      );
    }

    Database? staging;
    try {
      staging = await openDatabase(
        path,
        readOnly: true,
        singleInstance: false,
      );
      final integrity = await staging.rawQuery('PRAGMA integrity_check');
      final ok = integrity.isNotEmpty &&
          integrity.first.values.first?.toString().toLowerCase() == 'ok';
      if (!ok) {
        return BackupInspectionResult.invalid(
          ArabicStrings.backupInvalid,
        );
      }

      final tableRows = await staging.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final names = {
        for (final row in tableRows) row['name']?.toString() ?? '',
      };
      if (!requiredTables.every(names.contains)) {
        return BackupInspectionResult.invalid(
          ArabicStrings.backupInvalid,
        );
      }

      final days = await staging.rawQuery(
        'SELECT COUNT(DISTINCT date_key) AS cnt FROM daily_prayers',
      );
      final done = await staging.rawQuery(
        "SELECT COUNT(*) AS cnt FROM daily_prayers "
        "WHERE status IN ('done_on_time','qada_done')",
      );
      final missed = await staging.rawQuery(
        "SELECT COUNT(*) AS cnt FROM daily_prayers WHERE status = 'missed'",
      );
      final custom = await staging.rawQuery(
        'SELECT COALESCE(SUM(count), 0) AS total FROM custom_debts',
      );
      final backupAt = await staging.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: ['last_backup_at'],
        limit: 1,
      );

      var totalSunnahs = 0;
      if (names.contains('daily_sunnahs')) {
        final sunnahRows = await staging.rawQuery(
          'SELECT COUNT(*) AS cnt FROM daily_sunnahs',
        );
        totalSunnahs = (sunnahRows.first['cnt'] as int?) ?? 0;
      }

      final daysTracked = (days.first['cnt'] as int?) ?? 0;
      final totalDone = (done.first['cnt'] as int?) ?? 0;
      final totalMissed = (missed.first['cnt'] as int?) ?? 0;
      final totalCustom = (custom.first['total'] as int?) ?? 0;
      final createdAt = backupAt.isEmpty
          ? null
          : DateTime.tryParse(backupAt.first['value'] as String? ?? '');

      return BackupInspectionResult(
        isValid: true,
        daysTracked: daysTracked,
        totalDonePrayers: totalDone,
        totalRemainingDebt: totalMissed + totalCustom,
        totalSunnahsCompleted: totalSunnahs,
        createdAt: createdAt,
        stagingPath: stagingPath ?? path,
        sourceLabel: sourceLabel,
        sourcePath: sourcePath,
        deleteStagingOnRestore: deleteStagingOnRestore,
      );
    } catch (_) {
      return BackupInspectionResult.invalid(
        ArabicStrings.backupInvalid,
      );
    } finally {
      await staging?.close();
    }
  }

  /// Atomically replaces the live data with the staged backup.
  Future<AppSettings> confirmRestoreBackup(
    BackupInspectionResult inspection,
  ) async {
    final stagingPath = inspection.stagingPath;
    if (!inspection.isValid || stagingPath == null) {
      throw const FormatException(ArabicStrings.backupInvalid);
    }

    final liveDb = await _database.database;

    // Safety snapshot of the current state before destructive writes.
    try {
      final support = await getApplicationSupportDirectory();
      final rollbackPath = p.join(support.path, 'pre_restore_rollback.db');
      final rollback = File(rollbackPath);
      if (await rollback.exists()) await rollback.delete();
      await liveDb.execute('VACUUM INTO ?', [rollbackPath]);
    } catch (_) {
      // Continue even if the safety snapshot cannot be written.
    }

    try {
      await NotificationServiceProxy.cancelAllAndAlarms();
    } catch (_) {
      // Ignore plugin failures during restore.
    }

    final staging = await openDatabase(
      stagingPath,
      readOnly: true,
      singleInstance: false,
    );

    try {
      final dailyRows = await staging.query('daily_prayers');
      final customRows = await staging.query('custom_debts');
      final logRows = await staging.query('qada_logs');
      final settingsRows = await staging.query('app_settings');
      final stagingTables = await staging.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final stagingNames = {
        for (final row in stagingTables) row['name']?.toString() ?? '',
      };
      final sunnahRows = stagingNames.contains('daily_sunnahs')
          ? await staging.query('daily_sunnahs')
          : const <Map<String, Object?>>[];

      await liveDb.transaction((txn) async {
        await txn.delete('daily_prayers');
        await txn.delete('custom_debts');
        await txn.delete('qada_logs');
        await txn.delete('app_settings');
        await txn.delete('daily_sunnahs');

        for (final row in dailyRows) {
          await txn.insert('daily_prayers', row);
        }
        for (final row in customRows) {
          await txn.insert('custom_debts', row);
        }
        for (final row in logRows) {
          await txn.insert('qada_logs', row);
        }
        for (final row in settingsRows) {
          await txn.insert('app_settings', row);
        }
        for (final row in sunnahRows) {
          await txn.insert('daily_sunnahs', row);
        }
      });
    } finally {
      await staging.close();
    }

    final settingsRepository = SettingsRepository();
    await settingsRepository.ensureDefaults();
    final raw = await settingsRepository.rawValues();
    final restored = AppSettings.fromMap({...AppSettings.defaultValues, ...raw});
    await settingsRepository.saveSettings(restored);

    try {
      await PrayerReconciliationService().reconcile(fullScan: true);
      await ReminderSchedulerService().rescheduleAll();
    } catch (_) {
      // Scheduling failures must not fail a successful data restore.
    }

    if (inspection.deleteStagingOnRestore) {
      try {
        final staged = File(stagingPath);
        if (await staged.exists()) await staged.delete();
      } catch (_) {
        // Best-effort cleanup.
      }
    }

    return restored;
  }

  /// Deletes only the temporary staging copy when a pending restore is
  /// dismissed. Never deletes the source file.
  Future<void> discardInspection(BackupInspectionResult inspection) async {
    if (!inspection.deleteStagingOnRestore) return;
    final stagingPath = inspection.stagingPath;
    if (stagingPath == null) return;
    try {
      final staged = File(stagingPath);
      if (await staged.exists()) await staged.delete();
    } catch (_) {
      // Best-effort cleanup.
    }
  }
}

/// Small indirection so this file does not import the notification singleton
/// directly (keeps it usable in unit tests without plugin bindings).
class NotificationServiceProxy {
  const NotificationServiceProxy._();

  static Future<void> cancelAllAndAlarms() async {
    try {
      await Alarm.stopAll();
    } catch (_) {
      // Alarm plugin may be unavailable.
    }
  }
}

/// Convenience for callers that need raw bytes of a snapshot (e.g. tests).
Future<Uint8List> readBytesOrEmpty(String path) async {
  final file = File(path);
  if (!await file.exists()) return Uint8List(0);
  return file.readAsBytes();
}
