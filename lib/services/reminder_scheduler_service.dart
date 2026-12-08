import 'dart:convert';

import 'package:alarm/alarm.dart';

import '../core/constants/arabic_strings.dart';
import '../core/utils/alarm_id.dart';
import '../core/utils/date_keys.dart';
import '../data/repositories/prayer_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/daily_prayer_entry.dart';
import '../domain/models/enums.dart';
import 'notification_service.dart';
import 'prayer_time_service.dart';

/// Builds and arms the rolling exact-notification + full-screen alarm schedule.
class ReminderSchedulerService {
  ReminderSchedulerService({
    SettingsRepository? settingsRepository,
    PrayerRepository? prayerRepository,
    NotificationService? notificationService,
  }) : _settingsRepository = settingsRepository ?? SettingsRepository(),
       _prayerRepository = prayerRepository ?? PrayerRepository(),
       _notifications = notificationService ?? NotificationService.instance;

  final SettingsRepository _settingsRepository;
  final PrayerRepository _prayerRepository;
  final NotificationService _notifications;

  static const Duration _horizon = Duration(hours: 30);

  Future<void> rescheduleAll({DateTime? now}) async {
    final instant = now ?? DateTime.now();
    final settings = await _settingsRepository.getSettings();
    if (!settings.onboarded) return;

    final timeService = PrayerTimeService(settings);
    final horizonEnd = instant.add(_horizon);
    final windows = timeService.windowsIntersecting(
      instant.subtract(const Duration(hours: 1)),
      horizonEnd,
    );

    final startKey = DateKeys.toDateKey(
      instant.subtract(const Duration(days: 2)),
    );
    final endKey = DateKeys.toDateKey(horizonEnd.add(const Duration(days: 1)));
    final entries = await _prayerRepository.getBetween(startKey, endKey);
    final completed = <String>{
      for (final entry in entries)
        if (entry.status == PrayerStatus.doneOnTime ||
            entry.status == PrayerStatus.qadaDone)
          '${entry.dateKey}|${entry.prayer.dbKey}',
    };

    await _notifications.cancelAllPending();

    _AlarmCandidate? fullscreenCandidate;
    final interval = Duration(minutes: settings.repeatIntervalMinutes);

    for (final window in windows) {
      if (!window.missedCutoffAt.isAfter(instant)) continue;
      if (completed.contains('${window.dateKey}|${window.prayer.dbKey}')) {
        continue;
      }
      final mode =
          settings.prayerAlertModes[window.prayer] ??
          PrayerAlertMode.notification;
      if (mode == PrayerAlertMode.silent) continue;

      // Optional pre-adhan reminder.
      if (settings.preReminderMinutes > 0) {
        final preTime = window.startAt.subtract(
          Duration(minutes: settings.preReminderMinutes),
        );
        if (preTime.isAfter(instant) && preTime.isBefore(horizonEnd)) {
          await _notifications.scheduleNag(
            id: AlarmId.build(
              window.dateKey,
              window.prayer,
              AlarmId.preReminderSlot,
            ),
            when: preTime,
            title: ArabicStrings.notifPreTitle.replaceFirst(
              '%s',
              window.prayer.nameAr,
            ),
            body: ArabicStrings.notifPreBody
                .replaceFirst('%s', settings.preReminderMinutes.toString())
                .replaceFirst('%s', window.prayer.nameAr),
            payload: jsonEncode({
              'action': 'prayer_pre',
              'dateKey': window.dateKey,
              'prayer': window.prayer.dbKey,
            }),
            timeout: Duration(minutes: settings.preReminderMinutes),
            includeMarkDoneAction: false,
          );
        }
      }

      final maxSlots = settings.maxRepeatsPerPrayer > 0
          ? settings.maxRepeatsPerPrayer
          : AlarmId.maxPeriodicSlots + 1;

      for (var slot = 0; slot < maxSlots; slot++) {
        final slotTime = window.startAt.add(
          Duration(minutes: slot * settings.repeatIntervalMinutes),
        );
        if (!slotTime.isBefore(window.nagCutoffAt)) break;
        if (!slotTime.isAfter(instant)) continue;
        if (slotTime.isAfter(horizonEnd)) break;

        if (mode == PrayerAlertMode.notification) {
          final nextBoundary =
              slotTime.add(interval).isBefore(window.nagCutoffAt)
              ? slotTime.add(interval)
              : window.nagCutoffAt;
          final timeout = nextBoundary.difference(slotTime);
          await _notifications.scheduleNag(
            id: AlarmId.build(window.dateKey, window.prayer, slot),
            when: slotTime,
            title: ArabicStrings.notifNagTitle.replaceFirst(
              '%s',
              window.prayer.nameAr,
            ),
            body: ArabicStrings.notifNagBody.replaceFirst(
              '%s',
              window.prayer.nameAr,
            ),
            payload: jsonEncode({
              'action': 'prayer_nag',
              'dateKey': window.dateKey,
              'prayer': window.prayer.dbKey,
              'slot': slot,
            }),
            timeout: timeout < const Duration(seconds: 30)
                ? const Duration(seconds: 30)
                : timeout,
          );
        } else if (mode == PrayerAlertMode.fullscreenAlarm) {
          if (fullscreenCandidate == null ||
              slotTime.isBefore(fullscreenCandidate.time)) {
            fullscreenCandidate = _AlarmCandidate(
              window: window,
              slot: slot,
              time: slotTime,
            );
          }
          // Only the earliest fullscreen alarm is armed at a time.
          break;
        }
      }
    }

    await _armFullscreenCandidate(fullscreenCandidate, settings);
  }

  Future<void> _armFullscreenCandidate(
    _AlarmCandidate? candidate,
    AppSettings settings,
  ) async {
    try {
      if (Alarm.ringing.value.alarms.isNotEmpty) return;
      final scheduled = await Alarm.getAlarms();
      for (final alarm in scheduled) {
        await Alarm.stop(alarm.id);
      }
      if (candidate == null) return;

      final window = candidate.window;
      await Alarm.set(
        alarmSettings: AlarmSettings(
          id: AlarmId.build(
            window.dateKey,
            window.prayer,
            candidate.slot,
          ),
          dateTime: candidate.time,
          volumeSettings: const VolumeSettings.fixed(),
          notificationSettings: NotificationSettings(
            title: ArabicStrings.alarmTimeFor.replaceFirst(
              '%s',
              window.prayer.nameAr,
            ),
            body: candidate.slot == 0
                ? ArabicStrings.alarmBody
                : ArabicStrings.alarmReminderNumber.replaceFirst(
                    '%s',
                    (candidate.slot + 1).toString(),
                  ),
            stopButton: ArabicStrings.alarmSnoozeButton.replaceFirst(
              '%s',
              settings.repeatIntervalMinutes.toString(),
            ),
            androidSnoozeButton: ArabicStrings.notifSnooze,
          ),
          assetAudioPath: settings.customAlarmAudioPath.isEmpty
              ? null
              : settings.customAlarmAudioPath,
          loopAudio: true,
          vibrate: true,
          warningNotificationOnKill: true,
          androidFullScreenIntent: true,
          allowAlarmOverlap: false,
          payload: jsonEncode({
            'action': 'prayer_alarm',
            'dateKey': window.dateKey,
            'prayer': window.prayer.dbKey,
            'slot': candidate.slot,
          }),
          androidSnoozeDuration: Duration(
            minutes: settings.repeatIntervalMinutes,
          ),
          androidAlarmClock: settings.strictAlarmClockNotifications,
        ),
      );
    } catch (_) {
      // Alarm scheduling may be unavailable on non-Android test hosts.
    }
  }

  /// Cancels every notification and alarm belonging to a `(dateKey, prayer)`.
  Future<void> cancelPrayerReminders(
    String dateKey,
    PrayerType prayer,
  ) async {
    final ids = <int>[
      for (var slot = 0; slot <= AlarmId.maxPeriodicSlots; slot++)
        AlarmId.build(dateKey, prayer, slot),
      AlarmId.build(dateKey, prayer, AlarmId.preReminderSlot),
    ];
    for (final id in ids) {
      try {
        await _notifications.cancel(id);
      } catch (_) {
        // Ignore unavailable plugin channels.
      }
    }

    try {
      final scheduled = await Alarm.getAlarms();
      for (final alarm in scheduled) {
        if (_alarmMatches(alarm, dateKey, prayer)) {
          await Alarm.stop(alarm.id);
        }
      }
    } catch (_) {
      // Alarm plugin unavailable.
    }
  }

  bool _alarmMatches(AlarmSettings alarm, String dateKey, PrayerType prayer) {
    final payload = alarm.payload;
    if (payload == null) return false;
    try {
      final data = jsonDecode(payload);
      if (data is! Map) return false;
      return data['dateKey'] == dateKey && data['prayer'] == prayer.dbKey;
    } catch (_) {
      return false;
    }
  }

  /// Convenience used after marking a prayer done: cancels its remaining
  /// slots and rebuilds the rolling horizon.
  Future<void> onPrayerCompleted(
    String dateKey,
    PrayerType prayer, {
    DateTime? now,
  }) async {
    await cancelPrayerReminders(dateKey, prayer);
    await rescheduleAll(now: now);
  }
}

class _AlarmCandidate {
  const _AlarmCandidate({
    required this.window,
    required this.slot,
    required this.time,
  });

  final ComputedPrayerWindow window;
  final int slot;
  final DateTime time;
}
