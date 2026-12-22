import 'dart:convert';

import 'package:alarm/alarm.dart';

import '../core/constants/arabic_strings.dart';
import '../core/utils/alarm_id.dart';
import '../core/utils/date_keys.dart';
import '../data/repositories/prayer_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/sunnah_repository.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/daily_prayer_entry.dart';
import '../domain/models/enums.dart';
import '../domain/models/sunnah_models.dart';
import 'notification_service.dart';
import 'prayer_time_service.dart';

/// Builds and arms the rolling exact-notification + full-screen alarm schedule.
class ReminderSchedulerService {
  ReminderSchedulerService({
    SettingsRepository? settingsRepository,
    PrayerRepository? prayerRepository,
    SunnahRepository? sunnahRepository,
    NotificationService? notificationService,
  }) : _settingsRepository = settingsRepository ?? SettingsRepository(),
       _prayerRepository = prayerRepository ?? PrayerRepository(),
       _sunnahRepository = sunnahRepository ?? SunnahRepository(),
       _notifications = notificationService ?? NotificationService.instance;

  final SettingsRepository _settingsRepository;
  final PrayerRepository _prayerRepository;
  final SunnahRepository _sunnahRepository;
  final NotificationService _notifications;

  static const Duration _horizon = Duration(hours: 30);
  static const Duration _minTimeout = Duration(seconds: 30);

  /// Catch-up shows must happen once per process while the window is active.
  static final Set<int> _shownTimedNaflIds = <int>{};

  /// Sunnah fullscreen alarms already dismissed in this process.
  static final Set<int> _handledSunnahAlarmIds = <int>{};

  /// In-app snooze deadlines for Sunnah fullscreen alarms.
  static final Map<int, DateTime> _sunnahSnoozeUntil = <int, DateTime>{};

  /// Follow-up alarms armed after a fard and not yet dismissed.
  static final Set<int> _pendingFollowupAlarmIds = <int>{};

  /// Clears the in-process catch-up guard (used by tests).
  static void resetTimedNaflShowCache() {
    _shownTimedNaflIds.clear();
    _handledSunnahAlarmIds.clear();
    _sunnahSnoozeUntil.clear();
    _pendingFollowupAlarmIds.clear();
  }

  /// Records that a Sunnah alarm was dismissed after the user logged it.
  void markSunnahAlarmHandled(int id) {
    _handledSunnahAlarmIds.add(id);
    _sunnahSnoozeUntil.remove(id);
    _pendingFollowupAlarmIds.remove(id);
  }

  /// Delays the next Sunnah alarm ring until the prayer repeat interval.
  void snoozeSunnahAlarm(
    int id, {
    DateTime? now,
    required Duration interval,
  }) {
    final instant = now ?? DateTime.now();
    _sunnahSnoozeUntil[id] = instant.add(interval);
    _handledSunnahAlarmIds.remove(id);
  }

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
    final sunnahEntries = await _sunnahRepository.getBetween(startKey, endKey);
    final completedSunnahs = <String, Set<SunnahType>>{
      for (final entry in sunnahEntries.entries)
        entry.key: entry.value.keys.toSet(),
    };

    await _notifications.cancelAllPending();

    final retainedAlarms = await _scheduledAlarms();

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

      final isFriday =
          DateKeys.fromDateKey(window.dateKey).weekday == DateTime.friday;
      final completedForDay =
          completedSunnahs[window.dateKey] ?? const <SunnahType>{};
      final remaining = settings.sunnahEnabled
          ? SunnahCatalog.remainingLinkedForPrayer(
              window.prayer,
              settings,
              isFriday: isFriday,
              completed: completedForDay,
            )
          : const <SunnahType>[];
      final preRemaining = <SunnahType>[
        for (final type in remaining)
          if (type.timing == SunnahTiming.beforeFard) type,
      ];
      final preHint = SunnahCatalog.formatLinkedHint(
        preRemaining,
        isFriday: isFriday,
      );
      final fullHint = SunnahCatalog.formatLinkedHint(
        remaining,
        isFriday: isFriday,
      );

      // Optional pre-adhan reminder.
      if (settings.preReminderMinutes > 0) {
        final preTime = window.startAt.subtract(
          Duration(minutes: settings.preReminderMinutes),
        );
        if (preTime.isAfter(instant) && preTime.isBefore(horizonEnd)) {
          final baseBody = ArabicStrings.notifPreBody
              .replaceFirst('%s', settings.preReminderMinutes.toString())
              .replaceFirst('%s', window.prayer.nameForDateKey(window.dateKey));
          await _notifications.scheduleNag(
            id: AlarmId.build(
              window.dateKey,
              window.prayer,
              AlarmId.preReminderSlot,
            ),
            when: preTime,
            title: ArabicStrings.notifPreTitle.replaceFirst(
              '%s',
              window.prayer.nameForDateKey(window.dateKey),
            ),
            body: preHint.isEmpty ? baseBody : '$baseBody\n$preHint',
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
          final baseBody = ArabicStrings.notifNagBody.replaceFirst(
            '%s',
            window.prayer.nameForDateKey(window.dateKey),
          );
          await _notifications.scheduleNag(
            id: AlarmId.build(window.dateKey, window.prayer, slot),
            when: slotTime,
            title: ArabicStrings.notifNagTitle.replaceFirst(
              '%s',
              window.prayer.nameForDateKey(window.dateKey),
            ),
            body: fullHint.isEmpty ? baseBody : '$baseBody\n$fullHint',
            payload: jsonEncode({
              'action': 'prayer_nag',
              'dateKey': window.dateKey,
              'prayer': window.prayer.dbKey,
              'slot': slot,
            }),
            timeout: timeout < _minTimeout ? _minTimeout : timeout,
          );
        } else if (mode == PrayerAlertMode.fullscreenAlarm) {
          if (fullscreenCandidate == null ||
              slotTime.isBefore(fullscreenCandidate.time)) {
            fullscreenCandidate = _AlarmCandidate(
              window: window,
              slot: slot,
              time: slotTime,
              hint: fullHint,
            );
          }
          // Only the earliest fullscreen alarm is armed at a time.
          break;
        }
      }
    }

    final timedCandidate = await _scheduleTimedNafl(
      settings: settings,
      timeService: timeService,
      instant: instant,
      horizonEnd: horizonEnd,
      completedSunnahs: completedSunnahs,
      retainedAlarms: retainedAlarms,
    );
    final followupCandidate = settings.sunnahReminderAlarm
        ? _followupAlarmCandidate(
            settings: settings,
            timeService: timeService,
            instant: instant,
            completedPrayers: completed,
            completedSunnahs: completedSunnahs,
            retainedAlarms: retainedAlarms,
          )
        : null;

    var sunnahCandidate = timedCandidate;
    if (followupCandidate != null &&
        (sunnahCandidate == null ||
            followupCandidate.time.isBefore(sunnahCandidate.time))) {
      sunnahCandidate = followupCandidate;
    }

    final prayerArm = fullscreenCandidate == null
        ? null
        : _prayerFullscreenArm(fullscreenCandidate, settings);
    var chosen = prayerArm;
    if (sunnahCandidate != null &&
        (chosen == null || sunnahCandidate.time.isBefore(chosen.time))) {
      chosen = sunnahCandidate;
    }
    await _armFullscreenAlarm(chosen, settings);
  }

  Future<_FullscreenArm?> _scheduleTimedNafl({
    required AppSettings settings,
    required PrayerTimeService timeService,
    required DateTime instant,
    required DateTime horizonEnd,
    required Map<String, Set<SunnahType>> completedSunnahs,
    required Map<int, DateTime> retainedAlarms,
  }) async {
    if (!settings.sunnahEnabled) return null;
    _FullscreenArm? earliestAlarm;
    final firstDay = DateKeys.normalizeDay(
      instant.subtract(const Duration(days: 1)),
    );
    final lastDay = DateKeys.normalizeDay(horizonEnd);
    var cursor = firstDay;
    while (!cursor.isAfter(lastDay)) {
      final times = timeService.timesFor(cursor);
      final dateKey = times.dateKey;
      final completed = completedSunnahs[dateKey] ?? const <SunnahType>{};
      for (final type in SunnahCatalog.timedReminderTypes) {
        if (!_timedReminderEnabled(settings, type)) continue;
        if (settings.sunnahDisabledKeys.contains(type.dbKey)) continue;
        if (completed.contains(type)) continue;
        final window = SunnahCatalog.timedReminderWindow(type, times);
        if (window == null) continue;
        if (!window.end.isAfter(instant)) continue;
        if (window.start.isAfter(horizonEnd)) continue;
        final index = type.timedReminderIndex;
        if (index == null) continue;

        final id = AlarmId.timedNafl(dateKey, index);
        final payload = jsonEncode({
          'action': 'nafl_reminder',
          'dateKey': dateKey,
          'sunnah': type.dbKey,
        });
        final title = ArabicStrings.notifSunnahTimedTitle.replaceFirst(
          '%s',
          type.nameAr,
        );
        final body = ArabicStrings.notifSunnahTimedBody.replaceFirst(
          '%s',
          type.nameAr,
        );
        if (settings.sunnahReminderAlarm) {
          final fireAt = _nextSunnahAlarmTime(
            id: id,
            windowEnd: window.end,
            instant: instant,
            naturalStart: window.start,
            allowCatchUp: true,
            retainedTime: retainedAlarms[id],
          );
          if (fireAt == null || fireAt.isAfter(horizonEnd)) continue;
          if (earliestAlarm == null || fireAt.isBefore(earliestAlarm.time)) {
            earliestAlarm = _FullscreenArm(
              id: id,
              time: fireAt,
              title: title,
              body: body,
              payload: payload,
            );
          }
          continue;
        }
        if (window.start.isAfter(instant)) {
          await _notifications.scheduleSunnah(
            id: id,
            when: window.start,
            title: title,
            body: body,
            payload: payload,
            action: SunnahReminderAction.markNaflDone,
            timeout: _atLeastMinTimeout(window.end.difference(window.start)),
          );
        } else {
          if (_shownTimedNaflIds.contains(id)) continue;
          _shownTimedNaflIds.add(id);
          await _notifications.showSunnah(
            id: id,
            title: title,
            body: body,
            payload: payload,
            action: SunnahReminderAction.markNaflDone,
            timeout: _atLeastMinTimeout(window.end.difference(instant)),
          );
        }
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return earliestAlarm;
  }

  _FullscreenArm? _followupAlarmCandidate({
    required AppSettings settings,
    required PrayerTimeService timeService,
    required DateTime instant,
    required Set<String> completedPrayers,
    required Map<String, Set<SunnahType>> completedSunnahs,
    required Map<int, DateTime> retainedAlarms,
  }) {
    if (!settings.sunnahEnabled) return null;
    _FullscreenArm? earliest;
    for (final key in completedPrayers) {
      final parts = key.split('|');
      if (parts.length != 2) continue;
      final dateKey = parts[0];
      final prayer = PrayerType.tryFromDbKey(parts[1]);
      if (prayer == null) continue;
      final mode =
          settings.prayerAlertModes[prayer] ?? PrayerAlertMode.notification;
      if (mode == PrayerAlertMode.silent) continue;

      final id = AlarmId.followup(dateKey, prayer);
      final retained = retainedAlarms.containsKey(id);
      final pending = _pendingFollowupAlarmIds.contains(id);
      final snoozed = _sunnahSnoozeUntil.containsKey(id);
      if (!retained && !pending && !snoozed) continue;

      final isFriday =
          DateKeys.fromDateKey(dateKey).weekday == DateTime.friday;
      final remaining = SunnahCatalog.remainingAfterFardForPrayer(
        prayer,
        settings,
        isFriday: isFriday,
        completed: completedSunnahs[dateKey] ?? const <SunnahType>{},
      );
      if (remaining.isEmpty) {
        _pendingFollowupAlarmIds.remove(id);
        _sunnahSnoozeUntil.remove(id);
        continue;
      }

      final window = timeService.getWindow(dateKey, prayer);
      final fireAt = _nextSunnahAlarmTime(
        id: id,
        windowEnd: window.missedCutoffAt,
        instant: instant,
        naturalStart: null,
        allowCatchUp: pending || snoozed,
        retainedTime: retainedAlarms[id],
      );
      if (fireAt == null) continue;

      final names = remaining
          .map((type) => type.nameFor(isFriday: isFriday))
          .join(ArabicStrings.sunnahListSeparator);
      final arm = _FullscreenArm(
        id: id,
        time: fireAt,
        title: ArabicStrings.notifSunnahFollowupTitle.replaceFirst(
          '%s',
          prayer.nameForDateKey(dateKey),
        ),
        body: ArabicStrings.notifSunnahFollowupBody
            .replaceFirst('%s', prayer.nameForDateKey(dateKey))
            .replaceFirst('%s', names),
        payload: jsonEncode({
          'action': 'sunnah_followup',
          'dateKey': dateKey,
          'prayer': prayer.dbKey,
        }),
      );
      if (earliest == null || arm.time.isBefore(earliest.time)) {
        earliest = arm;
      }
    }
    return earliest;
  }

  DateTime? _nextSunnahAlarmTime({
    required int id,
    required DateTime windowEnd,
    required DateTime instant,
    required DateTime? naturalStart,
    required bool allowCatchUp,
    DateTime? retainedTime,
  }) {
    if (!windowEnd.isAfter(instant)) return null;
    final snooze = _sunnahSnoozeUntil[id];
    if (snooze != null) {
      if (!snooze.isBefore(windowEnd)) return null;
      if (snooze.isAfter(instant)) return snooze;
      return instant.add(const Duration(seconds: 1));
    }
    if (retainedTime != null &&
        retainedTime.isAfter(instant) &&
        retainedTime.isBefore(windowEnd)) {
      return retainedTime;
    }
    if (!allowCatchUp || _handledSunnahAlarmIds.contains(id)) return null;
    if (naturalStart != null && naturalStart.isAfter(instant)) {
      return naturalStart;
    }
    return instant.add(const Duration(seconds: 1));
  }

  bool _timedReminderEnabled(AppSettings settings, SunnahType type) {
    return switch (type) {
      SunnahType.duha => settings.sunnahRemindDuha,
      SunnahType.witr => settings.sunnahRemindWitr,
      SunnahType.qiyam => settings.sunnahRemindQiyam,
      _ => false,
    };
  }

  Duration _atLeastMinTimeout(Duration value) =>
      value < _minTimeout ? _minTimeout : value;

  _FullscreenArm _prayerFullscreenArm(
    _AlarmCandidate candidate,
    AppSettings settings,
  ) {
    final window = candidate.window;
    final baseBody = candidate.slot == 0
        ? ArabicStrings.alarmBody
        : ArabicStrings.alarmReminderNumber.replaceFirst(
            '%s',
            (candidate.slot + 1).toString(),
          );
    return _FullscreenArm(
      id: AlarmId.build(window.dateKey, window.prayer, candidate.slot),
      time: candidate.time,
      title: ArabicStrings.alarmTimeFor.replaceFirst(
        '%s',
        window.prayer.nameForDateKey(window.dateKey),
      ),
      body: candidate.hint.isEmpty ? baseBody : '$baseBody\n${candidate.hint}',
      payload: jsonEncode({
        'action': 'prayer_alarm',
        'dateKey': window.dateKey,
        'prayer': window.prayer.dbKey,
        'slot': candidate.slot,
      }),
    );
  }

  Future<Map<int, DateTime>> _scheduledAlarms() async {
    try {
      final scheduled = await Alarm.getAlarms();
      return {for (final alarm in scheduled) alarm.id: alarm.dateTime};
    } catch (_) {
      return const <int, DateTime>{};
    }
  }

  Future<void> _armFullscreenAlarm(
    _FullscreenArm? candidate,
    AppSettings settings,
  ) async {
    try {
      if (Alarm.ringing.value.alarms.isNotEmpty) return;
      final scheduled = await Alarm.getAlarms();
      for (final alarm in scheduled) {
        await Alarm.stop(alarm.id);
      }
      if (candidate == null) return;

      await Alarm.set(
        alarmSettings: AlarmSettings(
          id: candidate.id,
          dateTime: candidate.time,
          volumeSettings: const VolumeSettings.fixed(),
          notificationSettings: NotificationSettings(
            title: candidate.title,
            body: candidate.body,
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
          payload: candidate.payload,
          androidSnoozeDuration: Duration(
            minutes: settings.repeatIntervalMinutes,
          ),
          androidAlarmClock: true,
        ),
      );
    } catch (_) {
      // Alarm scheduling may be unavailable on non-Android test hosts.
    }
  }

  Future<void> _maybeShowSunnahFollowup(
    String dateKey,
    PrayerType prayer,
    DateTime instant,
  ) async {
    final settings = await _settingsRepository.getSettings();
    if (!settings.sunnahEnabled) return;
    final mode =
        settings.prayerAlertModes[prayer] ?? PrayerAlertMode.notification;
    if (mode == PrayerAlertMode.silent) return;

    final isFriday =
        DateKeys.fromDateKey(dateKey).weekday == DateTime.friday;
    final completed = (await _sunnahRepository.getByDateKey(dateKey))
        .keys
        .toSet();
    // Before-fard Sunnahs are shown on the alarm screen, where the user can
    // log them before marking the prayer done. Reminding about them here would
    // be too late, so the follow-up only covers Sunnahs after the fard.
    final remaining = SunnahCatalog.remainingAfterFardForPrayer(
      prayer,
      settings,
      isFriday: isFriday,
      completed: completed,
    );
    if (remaining.isEmpty) return;

    final window = PrayerTimeService(settings).getWindow(dateKey, prayer);
    final names = remaining
        .map((type) => type.nameFor(isFriday: isFriday))
        .join(ArabicStrings.sunnahListSeparator);
    await _notifications.showSunnah(
      id: AlarmId.followup(dateKey, prayer),
      title: ArabicStrings.notifSunnahFollowupTitle.replaceFirst(
        '%s',
        prayer.nameForDateKey(dateKey),
      ),
      body: ArabicStrings.notifSunnahFollowupBody
          .replaceFirst('%s', prayer.nameForDateKey(dateKey))
          .replaceFirst('%s', names),
      payload: jsonEncode({
        'action': 'sunnah_followup',
        'dateKey': dateKey,
        'prayer': prayer.dbKey,
      }),
      action: SunnahReminderAction.markSunnahsDone,
      timeout: _atLeastMinTimeout(
        window.missedCutoffAt.difference(instant),
      ),
    );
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

  Future<void> cancelSunnahFollowup(String dateKey, PrayerType prayer) async {
    final id = AlarmId.followup(dateKey, prayer);
    _pendingFollowupAlarmIds.remove(id);
    _sunnahSnoozeUntil.remove(id);
    _handledSunnahAlarmIds.add(id);
    try {
      await _notifications.cancel(id);
    } catch (_) {
      // Plugin may be unavailable.
    }
    await _stopAlarmId(id);
  }

  Future<void> cancelTimedNafl(String dateKey, SunnahType type) async {
    final index = type.timedReminderIndex;
    if (index == null) return;
    final id = AlarmId.timedNafl(dateKey, index);
    _shownTimedNaflIds.remove(id);
    _sunnahSnoozeUntil.remove(id);
    _handledSunnahAlarmIds.add(id);
    try {
      await _notifications.cancel(id);
    } catch (_) {
      // Plugin may be unavailable.
    }
    await _stopAlarmId(id);
  }

  Future<void> _stopAlarmId(int id) async {
    try {
      await Alarm.stop(id);
    } catch (_) {
      // Alarm plugin unavailable.
    }
  }

  /// Convenience used after marking a prayer done: cancels its remaining
  /// slots, posts the Sunnah follow-up when needed, and rebuilds the horizon.
  Future<void> onPrayerCompleted(
    String dateKey,
    PrayerType prayer, {
    DateTime? now,
  }) async {
    final instant = now ?? DateTime.now();
    await cancelPrayerReminders(dateKey, prayer);
    final settings = await _settingsRepository.getSettings();
    if (settings.sunnahReminderAlarm) {
      // Arm the next prayer/Nafl first, then replace it with an immediate
      // follow-up alarm. rescheduleAll would otherwise stop a follow-up set
      // before the rebuild.
      await rescheduleAll(now: instant);
      try {
        await _maybeArmSunnahFollowupAlarm(dateKey, prayer, instant);
      } catch (_) {
        // Follow-up delivery is best-effort.
      }
      return;
    }
    try {
      await _maybeShowSunnahFollowup(dateKey, prayer, instant);
    } catch (_) {
      // Follow-up delivery is best-effort.
    }
    await rescheduleAll(now: instant);
  }

  Future<void> _maybeArmSunnahFollowupAlarm(
    String dateKey,
    PrayerType prayer,
    DateTime instant,
  ) async {
    final settings = await _settingsRepository.getSettings();
    if (!settings.sunnahEnabled || !settings.sunnahReminderAlarm) return;
    final mode =
        settings.prayerAlertModes[prayer] ?? PrayerAlertMode.notification;
    if (mode == PrayerAlertMode.silent) return;

    final isFriday =
        DateKeys.fromDateKey(dateKey).weekday == DateTime.friday;
    final completed = (await _sunnahRepository.getByDateKey(dateKey))
        .keys
        .toSet();
    final remaining = SunnahCatalog.remainingAfterFardForPrayer(
      prayer,
      settings,
      isFriday: isFriday,
      completed: completed,
    );
    if (remaining.isEmpty) return;

    final window = PrayerTimeService(settings).getWindow(dateKey, prayer);
    if (!window.missedCutoffAt.isAfter(instant)) return;

    final id = AlarmId.followup(dateKey, prayer);
    _pendingFollowupAlarmIds.add(id);
    _handledSunnahAlarmIds.remove(id);
    _sunnahSnoozeUntil.remove(id);

    final names = remaining
        .map((type) => type.nameFor(isFriday: isFriday))
        .join(ArabicStrings.sunnahListSeparator);
    await _armFullscreenAlarm(
      _FullscreenArm(
        id: id,
        time: instant.add(const Duration(seconds: 1)),
        title: ArabicStrings.notifSunnahFollowupTitle.replaceFirst(
          '%s',
          prayer.nameForDateKey(dateKey),
        ),
        body: ArabicStrings.notifSunnahFollowupBody
            .replaceFirst('%s', prayer.nameForDateKey(dateKey))
            .replaceFirst('%s', names),
        payload: jsonEncode({
          'action': 'sunnah_followup',
          'dateKey': dateKey,
          'prayer': prayer.dbKey,
        }),
      ),
      settings,
    );
  }

  /// Called after a Sunnah is logged, un-logged, or edited in-app. Cancels the
  /// matching timed/follow-up reminder and rebuilds the rolling schedule.
  Future<void> onSunnahChanged(
    String dateKey,
    SunnahType sunnah, {
    DateTime? now,
  }) async {
    final instant = now ?? DateTime.now();
    final settings = await _settingsRepository.getSettings();
    final isFriday =
        DateKeys.fromDateKey(dateKey).weekday == DateTime.friday;
    final completed = (await _sunnahRepository.getByDateKey(dateKey))
        .keys
        .toSet();

    if (!completed.contains(sunnah)) {
      // Un-logged: the next pass may re-arm its timed reminder.
      await rescheduleAll(now: instant);
      return;
    }

    if (sunnah.timedReminderIndex != null) {
      await cancelTimedNafl(dateKey, sunnah);
      if (sunnah == SunnahType.witr || sunnah == SunnahType.qiyam) {
        final todayTimes = PrayerTimeService(settings).timesFor(instant);
        if (instant.isBefore(todayTimes.fajr)) {
          final yesterdayKey = DateKeys.toDateKey(
            DateKeys.normalizeDay(
              instant,
            ).subtract(const Duration(days: 1)),
          );
          await cancelTimedNafl(yesterdayKey, sunnah);
        }
      }
    }

    final linkedPrayers = <PrayerType>{
      if (sunnah.linkedPrayer != null) sunnah.linkedPrayer!,
      if (sunnah == SunnahType.witr && settings.sunnahShowWitrAfterIsha)
        PrayerType.isha,
    };
    for (final prayer in linkedPrayers) {
      final remaining = SunnahCatalog.remainingLinkedForPrayer(
        prayer,
        settings,
        isFriday: isFriday,
        completed: completed,
      );
      if (remaining.isEmpty) {
        await cancelSunnahFollowup(dateKey, prayer);
      }
    }

    await rescheduleAll(now: instant);
  }
}

class _AlarmCandidate {
  const _AlarmCandidate({
    required this.window,
    required this.slot,
    required this.time,
    required this.hint,
  });

  final ComputedPrayerWindow window;
  final int slot;
  final DateTime time;
  final String hint;
}

class _FullscreenArm {
  const _FullscreenArm({
    required this.id,
    required this.time,
    required this.title,
    required this.body,
    required this.payload,
  });

  final int id;
  final DateTime time;
  final String title;
  final String body;
  final String payload;
}
