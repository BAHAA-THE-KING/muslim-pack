import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants/arabic_strings.dart';
import '../core/utils/date_keys.dart';
import '../data/local/app_database.dart';
import '../data/repositories/settings_repository.dart';
import '../domain/models/backup_models.dart';
import 'database_backup_service.dart';
import 'storage_access_service.dart';

/// Daily automatic backups written to the fixed public folder
/// `<public storage>/Muslim Pack/backups/YYYY-MM-DD.db`.
class AutoBackupService {
  AutoBackupService({
    AppDatabase? database,
    DatabaseBackupService? backupService,
    SettingsRepository? settingsRepository,
    StorageAccessService? storageAccess,
    this.publicRootPath,
    this.tempRootPath,
  }) : _backupService =
           backupService ??
           DatabaseBackupService(database: database ?? AppDatabase.instance),
       _settingsRepository =
           settingsRepository ??
           SettingsRepository(database: database ?? AppDatabase.instance),
       _storageAccess = storageAccess ?? const StorageAccessService();

  final DatabaseBackupService _backupService;
  final SettingsRepository _settingsRepository;
  final StorageAccessService _storageAccess;
  final String? publicRootPath;
  final String? tempRootPath;

  static const String appFolderName = 'Muslim Pack';
  static const String backupsFolderName = 'backups';

  static final RegExp _backupNamePattern = RegExp(
    r'^\d{4}-\d{2}-\d{2}\.db$',
  );

  Future<bool> hasStoragePermission() => _storageAccess.isGranted();

  Future<bool> requestStoragePermission() => _storageAccess.request();

  Future<String> backupDirectoryPath() async {
    final root = publicRootPath ?? await _storageAccess.publicRootPath();
    return p.join(root, appFolderName, backupsFolderName);
  }

  Future<String> _resolveTempRoot() async {
    final override = tempRootPath;
    if (override != null) {
      final directory = Directory(override);
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      return directory.path;
    }
    return (await getTemporaryDirectory()).path;
  }

  Future<AutoBackupResult> ensureDailyBackup({
    DateTime? now,
    bool force = false,
  }) async {
    String? snapshotPath;
    String? publicTempPath;
    try {
      final settings = await _settingsRepository.getSettings();
      if (!settings.onboarded) {
        return const AutoBackupResult(AutoBackupStatus.notOnboarded);
      }
      if (!settings.autoBackupEnabled) {
        return const AutoBackupResult(AutoBackupStatus.skippedDisabled);
      }
      if (!await _storageAccess.isGranted()) {
        return const AutoBackupResult(AutoBackupStatus.permissionRequired);
      }

      final instant = now ?? DateTime.now();
      final dateKey = DateKeys.toDateKey(instant);
      final directoryPath = await backupDirectoryPath();
      final directory = Directory(directoryPath);
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }

      final fileName = '$dateKey.db';
      final finalPath = p.join(directoryPath, fileName);
      final finalFile = File(finalPath);
      if (!force && await _isNonEmptyFile(finalFile)) {
        return AutoBackupResult(
          AutoBackupStatus.alreadyExists,
          path: finalPath,
        );
      }

      final lockFile = File(p.join(directoryPath, '.backup.lock'));
      final lockToken = await _acquireLock(lockFile);
      if (lockToken == null) {
        return const AutoBackupResult(
          AutoBackupStatus.failed,
          error: 'Timed out waiting for the backup lock.',
        );
      }

      try {
        if (!force && await _isNonEmptyFile(finalFile)) {
          return AutoBackupResult(
            AutoBackupStatus.alreadyExists,
            path: finalPath,
          );
        }

        final tempRoot = await _resolveTempRoot();
        final unique = DateTime.now().microsecondsSinceEpoch;
        snapshotPath = p.join(
          tempRoot,
          'auto_backup_${dateKey}_$unique.db',
        );
        await _backupService.createSnapshot(
          targetPath: snapshotPath,
          markAsLastBackup: false,
        );

        final snapshotFile = File(snapshotPath);
        if (!await _isNonEmptyFile(snapshotFile)) {
          return const AutoBackupResult(
            AutoBackupStatus.failed,
            error: 'The generated snapshot was empty.',
          );
        }

        publicTempPath = p.join(directoryPath, '$fileName.$unique.tmp');
        await snapshotFile.copy(publicTempPath);
        final publicTemp = File(publicTempPath);
        if (!await _isNonEmptyFile(publicTemp)) {
          return const AutoBackupResult(
            AutoBackupStatus.failed,
            error: 'The public backup copy was empty.',
          );
        }

        if (!force && await _isNonEmptyFile(finalFile)) {
          await _safeDelete(publicTemp);
          return AutoBackupResult(
            AutoBackupStatus.alreadyExists,
            path: finalPath,
          );
        }

        if (await finalFile.exists()) {
          await finalFile.delete();
        }
        await publicTemp.rename(finalPath);

        if (!await _isNonEmptyFile(finalFile)) {
          return const AutoBackupResult(
            AutoBackupStatus.failed,
            error: 'The final backup file could not be verified.',
          );
        }

        await _backupService.markLastBackupAt(instant);
        return AutoBackupResult(AutoBackupStatus.created, path: finalPath);
      } finally {
        await _releaseLock(lockFile, lockToken);
      }
    } catch (e, st) {
      debugPrint('Automatic backup failed: $e\n$st');
      return AutoBackupResult(AutoBackupStatus.failed, error: e.toString());
    } finally {
      if (snapshotPath != null) {
        await _safeDelete(File(snapshotPath));
      }
      if (publicTempPath != null) {
        await _safeDelete(File(publicTempPath));
      }
    }
  }

  Future<List<AutoBackupFile>> listBackups() async {
    try {
      if (!await _storageAccess.isGranted()) return const [];
      final directory = Directory(await backupDirectoryPath());
      if (!await directory.exists()) return const [];

      final files = <AutoBackupFile>[];
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (!_backupNamePattern.hasMatch(name)) continue;

        final dateKey = name.substring(0, name.length - 3);
        DateTime backupDate;
        try {
          backupDate = DateKeys.fromDateKey(dateKey);
        } catch (_) {
          continue;
        }
        if (DateKeys.toDateKey(backupDate) != dateKey) continue;

        final stat = await entity.stat();
        if (stat.type != FileSystemEntityType.file) continue;
        files.add(
          AutoBackupFile(
            name: name,
            path: entity.path,
            sizeBytes: stat.size,
            modifiedAt: stat.modified,
            backupDate: backupDate,
          ),
        );
      }

      files.sort((a, b) {
        final byDate = b.backupDate.compareTo(a.backupDate);
        return byDate != 0 ? byDate : b.name.compareTo(a.name);
      });
      return files;
    } catch (e, st) {
      debugPrint('Listing automatic backups failed: $e\n$st');
      return const [];
    }
  }

  /// Copies a public backup to a private staging file before inspecting it.
  /// The original public file is never modified or deleted here.
  Future<BackupInspectionResult> inspectAutoBackup(AutoBackupFile file) async {
    String? stagingPath;
    try {
      if (!await _storageAccess.isGranted()) {
        return BackupInspectionResult.invalid(
          ArabicStrings.autoBackupPermissionDenied,
        );
      }
      final source = File(file.path);
      if (!await source.exists()) {
        return BackupInspectionResult.invalid(ArabicStrings.backupInvalid);
      }

      final tempRoot = await _resolveTempRoot();
      final unique = DateTime.now().microsecondsSinceEpoch;
      stagingPath = p.join(
        tempRoot,
        'auto_restore_staging_$unique.db',
      );
      await source.copy(stagingPath);

      final result = await _backupService.inspectFile(
        stagingPath,
        sourceLabel: file.name,
        stagingPath: stagingPath,
        sourcePath: file.path,
        deleteStagingOnRestore: true,
      );
      if (!result.isValid) {
        await _safeDelete(File(stagingPath));
      }
      return result;
    } catch (e, st) {
      debugPrint('Inspecting automatic backup failed: $e\n$st');
      if (stagingPath != null) {
        await _safeDelete(File(stagingPath));
      }
      return BackupInspectionResult.invalid(ArabicStrings.backupInvalid);
    }
  }

  Future<void> deleteBackup(AutoBackupFile file) async {
    if (!_backupNamePattern.hasMatch(file.name)) {
      throw ArgumentError.value(file.name, 'file', 'Not an automatic backup');
    }
    final directoryPath = await backupDirectoryPath();
    final targetPath = p.join(directoryPath, file.name);
    if (!p.equals(p.dirname(p.normalize(targetPath)), p.normalize(directoryPath))) {
      throw ArgumentError.value(file.name, 'file', 'Outside backup folder');
    }
    final target = File(targetPath);
    if (await target.exists()) {
      await target.delete();
    }
  }

  static Future<bool> _isNonEmptyFile(File file) async {
    try {
      return await file.exists() && await file.length() > 0;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _safeDelete(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Best-effort cleanup.
    }
  }

  static Future<String?> _acquireLock(File lockFile) async {
    const retries = 60;
    for (var attempt = 0; attempt < retries; attempt++) {
      try {
        await lockFile.create(exclusive: true);
        final token =
            '${DateTime.now().microsecondsSinceEpoch}-$pid-${identityHashCode(lockFile)}';
        try {
          await lockFile.writeAsString(token, flush: true);
        } catch (_) {
          // The lock still exists; releaseLock accepts an empty token file.
        }
        return token;
      } on FileSystemException {
        try {
          final stat = await lockFile.stat();
          if (DateTime.now().difference(stat.modified) >
              const Duration(minutes: 5)) {
            await lockFile.delete();
            continue;
          }
        } catch (_) {
          // The lock may have been released between the create and stat.
          continue;
        }
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
    return null;
  }

  static Future<void> _releaseLock(File lockFile, String token) async {
    try {
      if (!await lockFile.exists()) return;
      final current = await lockFile.readAsString();
      if (current == token || current.isEmpty) {
        await lockFile.delete();
      }
    } catch (_) {
      // Best-effort lock cleanup; stale locks expire automatically.
    }
  }
}
