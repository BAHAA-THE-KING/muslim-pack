import 'dart:convert';
import 'dart:ui';

import 'package:alarm/alarm.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

import '../core/constants/arabic_strings.dart';
import '../core/utils/date_keys.dart';
import '../data/local/app_database.dart';
import '../data/repositories/prayer_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/sunnah_repository.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/enums.dart';
import '../domain/models/sunnah_models.dart';
import 'auto_backup_service.dart';
import 'prayer_reconciliation_service.dart';
import 'prayer_time_service.dart';
import 'reminder_scheduler_service.dart';

Future<void> initBackgroundTimezone() async {
  tz_data.initializeTimeZones();
  try {
    final info = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(info.identifier));
  } catch (_) {
    // Fall back to the package's default location.
  }
}

/// Runs when the user taps a notification action while the app is not in the
/// foreground.
@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await handleNotificationAction(response);
}

/// Shared foreground/background handler for `mark_done`, `mark_sunnahs_done`,
/// and `mark_nafl_done` notification actions.
Future<void> handleNotificationAction(
  NotificationResponse response, {
  ReminderSchedulerService? scheduler,
  SettingsRepository? settingsRepository,
  PrayerRepository? prayerRepository,
  SunnahRepository? sunnahRepository,
}) async {
  final action = response.actionId;
  if (action != 'mark_done' &&
      action != 'mark_sunnahs_done' &&
      action != 'mark_nafl_done') {
    return;
  }
  final data = _decodeActionPayload(response.payload);
  if (data == null) return;

  await AppDatabase.instance.initBackground();
  final settingsRepo = settingsRepository ?? SettingsRepository();
  final prayerRepo = prayerRepository ?? PrayerRepository();
  final sunnahRepo = sunnahRepository ?? SunnahRepository();
  final reminderScheduler = scheduler ?? ReminderSchedulerService();
  final settings = await settingsRepo.getSettings();
  final now = DateTime.now();

  switch (action) {
    case 'mark_done':
      await _handleMarkDone(
        data: data,
        settings: settings,
        prayerRepository: prayerRepo,
        scheduler: reminderScheduler,
        now: now,
      );
    case 'mark_sunnahs_done':
      await _handleMarkSunnahsDone(
        data: data,
        settings: settings,
        sunnahRepository: sunnahRepo,
        scheduler: reminderScheduler,
        now: now,
      );
      await _reschedule(reminderScheduler, now);
    case 'mark_nafl_done':
      await _handleMarkNaflDone(
        data: data,
        settings: settings,
        sunnahRepository: sunnahRepo,
        scheduler: reminderScheduler,
        now: now,
      );
      await _reschedule(reminderScheduler, now);
  }
}

Future<void> _handleMarkDone({
  required Map<String, dynamic> data,
  required AppSettings settings,
  required PrayerRepository prayerRepository,
  required ReminderSchedulerService scheduler,
  required DateTime now,
}) async {
  final dateKey = data['dateKey'];
  final prayerKey = data['prayer'];
  if (dateKey is! String || prayerKey is! String) return;
  final prayer = PrayerType.tryFromDbKey(prayerKey);
  if (prayer == null) return;

  final window = PrayerTimeService(settings).getWindow(dateKey, prayer);
  await prayerRepository.markDone(
    dateKey: dateKey,
    prayer: prayer,
    scheduledAt: window.startAt,
    windowEndAt: window.missedCutoffAt,
    now: now,
  );
  await scheduler.onPrayerCompleted(dateKey, prayer, now: now);
}

Future<void> _handleMarkSunnahsDone({
  required Map<String, dynamic> data,
  required AppSettings settings,
  required SunnahRepository sunnahRepository,
  required ReminderSchedulerService scheduler,
  required DateTime now,
}) async {
  final dateKey = data['dateKey'];
  final prayerKey = data['prayer'];
  if (dateKey is! String || prayerKey is! String) return;
  final prayer = PrayerType.tryFromDbKey(prayerKey);
  if (prayer == null) return;

  final isFriday = DateKeys.fromDateKey(dateKey).weekday == DateTime.friday;
  final completed = (await sunnahRepository.getByDateKey(dateKey))
      .keys
      .toSet();
  // The follow-up only lists after-fard Sunnahs, so only those may be logged
  // by its "mark done" action. Before-fard Sunnahs must not be silently
  // recorded after the prayer has already been completed.
  final remaining = SunnahCatalog.remainingAfterFardForPrayer(
    prayer,
    settings,
    isFriday: isFriday,
    completed: completed,
  );
  for (final type in remaining) {
    final rakahs =
        settings.sunnahDefaultRakahs[type.dbKey] ?? type.defaultRakahs;
    await sunnahRepository.upsertRakahs(dateKey, type, rakahs, now: now);
  }
  await scheduler.cancelSunnahFollowup(dateKey, prayer);
  if (remaining.contains(SunnahType.witr)) {
    await scheduler.cancelTimedNafl(dateKey, SunnahType.witr);
  }
}

Future<void> _handleMarkNaflDone({
  required Map<String, dynamic> data,
  required AppSettings settings,
  required SunnahRepository sunnahRepository,
  required ReminderSchedulerService scheduler,
  required DateTime now,
}) async {
  final dateKey = data['dateKey'];
  final sunnahKey = data['sunnah'];
  if (dateKey is! String || sunnahKey is! String) return;
  final type = SunnahType.tryFromDbKey(sunnahKey);
  if (type == null || type.timedReminderIndex == null) return;

  final existing = await sunnahRepository.getByDateKey(dateKey);
  if (!existing.containsKey(type)) {
    final rakahs =
        settings.sunnahDefaultRakahs[type.dbKey] ?? type.defaultRakahs;
    await sunnahRepository.upsertRakahs(dateKey, type, rakahs, now: now);
  }
  await scheduler.cancelTimedNafl(dateKey, type);
}

Future<void> _reschedule(
  ReminderSchedulerService scheduler,
  DateTime now,
) async {
  try {
    await scheduler.rescheduleAll(now: now);
  } catch (_) {
    // Scheduling is best-effort in headless contexts.
  }
}

Map<String, dynamic>? _decodeActionPayload(String? payload) {
  if (payload == null) return null;
  try {
    final decoded = jsonDecode(payload);
    if (decoded is! Map) return null;
    return Map<String, dynamic>.from(decoded);
  } catch (_) {
    return null;
  }
}

/// Periodic 12-hour Workmanager job that replenishes the rolling schedule.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    await initBackgroundTimezone();
    try {
      await Alarm.init();
    } catch (_) {
      // Alarm plugin is unavailable in some headless configurations.
    }

    await AppDatabase.instance.initBackground();
    final settings = await SettingsRepository().getSettings();
    if (!settings.onboarded) return true;

    await PrayerReconciliationService().reconcile();
    await ReminderSchedulerService().rescheduleAll();
    try {
      await AutoBackupService().ensureDailyBackup();
    } catch (_) {
      // Automatic backup is best-effort in the periodic worker.
    }
    return true;
  });
}

const String kReplenishTaskName = ArabicStrings.workReplenishTask;
const String kReplenishUniqueName = ArabicStrings.workReplenishUnique;
