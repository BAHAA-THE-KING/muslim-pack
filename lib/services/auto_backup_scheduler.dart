import 'dart:ui';

import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:permission_handler/permission_handler.dart';

import '../data/local/app_database.dart';
import '../data/repositories/settings_repository.dart';
import 'auto_backup_service.dart';
import 'background_workers.dart';
import 'storage_access_service.dart';

const int kAutoBackupAlarmId = 910001;

/// The next local midnight strictly after [now].
DateTime nextMidnight(DateTime now) {
  final local = now.toLocal();
  return DateTime(local.year, local.month, local.day + 1);
}

Future<bool> _defaultHasExactAlarmPermission() async {
  try {
    final status = await Permission.scheduleExactAlarm.status;
    return status.isGranted || status.isLimited;
  } catch (_) {
    return false;
  }
}

class AutoBackupScheduler {
  AutoBackupScheduler({
    SettingsRepository? settingsRepository,
    StorageAccessService? storageAccess,
    Future<bool> Function()? hasExactAlarmPermission,
    DateTime Function()? clock,
  }) : _settingsRepository = settingsRepository ?? SettingsRepository(),
       _storageAccess = storageAccess ?? const StorageAccessService(),
       _hasExactAlarmPermission =
           hasExactAlarmPermission ?? _defaultHasExactAlarmPermission,
       _clock = clock ?? DateTime.now;

  final SettingsRepository _settingsRepository;
  final StorageAccessService _storageAccess;
  final Future<bool> Function() _hasExactAlarmPermission;
  final DateTime Function() _clock;

  /// Cancels any existing alarm, then schedules the next exact midnight alarm
  /// when automatic backups are enabled and both permissions are available.
  Future<void> sync() async {
    try {
      final settings = await _settingsRepository.getSettings();
      if (!settings.onboarded || !settings.autoBackupEnabled) {
        await cancel();
        return;
      }
      if (!await _storageAccess.isGranted() ||
          !await _hasExactAlarmPermission()) {
        await cancel();
        return;
      }

      await cancel();
      final scheduled = await AndroidAlarmManager.oneShotAt(
        nextMidnight(_clock()),
        kAutoBackupAlarmId,
        autoBackupAlarmCallback,
        exact: true,
        wakeup: true,
        allowWhileIdle: true,
        rescheduleOnReboot: true,
      );
      if (!scheduled) {
        debugPrint('Automatic backup alarm could not be scheduled.');
      }
    } catch (e, st) {
      debugPrint('Automatic backup scheduling failed: $e\n$st');
    }
  }

  Future<void> cancel() async {
    try {
      await AndroidAlarmManager.cancel(kAutoBackupAlarmId);
    } catch (_) {
      // Plugin unavailable (for example on non-Android hosts).
    }
  }
}

/// Headless callback fired by the exact midnight alarm.
@pragma('vm:entry-point')
Future<void> autoBackupAlarmCallback() async {
  try {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    await initBackgroundTimezone();
    await AppDatabase.instance.initBackground();
    await AutoBackupService().ensureDailyBackup();
    await AutoBackupScheduler().sync();
  } catch (e, st) {
    debugPrint('Automatic backup alarm callback failed: $e\n$st');
  }
}
