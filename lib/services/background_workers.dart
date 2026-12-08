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
import '../core/utils/alarm_id.dart';
import '../data/local/app_database.dart';
import '../data/repositories/prayer_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../domain/models/enums.dart';
import 'notification_service.dart';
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

/// Runs when the user taps the "صليت" notification action while the app is
/// not in the foreground.
@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  if (response.actionId != 'mark_done' || response.payload == null) return;

  final Map<String, dynamic> data;
  try {
    final decoded = jsonDecode(response.payload!);
    if (decoded is! Map) return;
    data = Map<String, dynamic>.from(decoded);
  } catch (_) {
    return;
  }

  final dateKey = data['dateKey'];
  final prayerKey = data['prayer'];
  if (dateKey is! String || prayerKey is! String) return;
  final prayer = PrayerType.tryFromDbKey(prayerKey);
  if (prayer == null) return;

  await AppDatabase.instance.initBackground();
  final settings = await SettingsRepository().getSettings();
  final timeService = PrayerTimeService(settings);
  final window = timeService.getWindow(dateKey, prayer);
  final now = DateTime.now();

  await PrayerRepository().markDone(
    dateKey: dateKey,
    prayer: prayer,
    scheduledAt: window.startAt,
    windowEndAt: window.missedCutoffAt,
    now: now,
  );

  await NotificationService.cancelPrayerSlotsHeadless([
    for (var slot = 0; slot <= AlarmId.maxPeriodicSlots; slot++)
      AlarmId.build(dateKey, prayer, slot),
    AlarmId.build(dateKey, prayer, AlarmId.preReminderSlot),
  ]);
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
    return true;
  });
}

const String kReplenishTaskName = ArabicStrings.workReplenishTask;
const String kReplenishUniqueName = ArabicStrings.workReplenishUnique;
