import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/constants/arabic_strings.dart';
import 'background_workers.dart';

/// Which one-tap action a Sunnah reminder notification carries.
enum SunnahReminderAction { markSunnahsDone, markNaflDone }

/// Thin, singleton wrapper around `flutter_local_notifications`.
class NotificationService {
  NotificationService._();

  /// Test-only constructor so scheduler tests can use a fake notification
  /// sink without touching platform channels.
  @visibleForTesting
  NotificationService.forTesting();

  static final NotificationService instance = NotificationService._();

  static const String channelId = 'prayer_reminders_v2';
  static const String channelName = 'تنبيهات الصلاة';
  static const String channelDescription =
      'تذكيرات الصلاة المتكررة والتنبيهات التفاعلية.';

  static const String sunnahChannelId = 'sunnah_reminders_v1';
  static const String sunnahChannelName = ArabicStrings.notifSunnahChannelName;
  static const String sunnahChannelDescription =
      ArabicStrings.notifSunnahChannelDescription;

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// Invoked after a foreground notification action finishes writing (set by
  /// `MainShell` so Today/Calendar refresh immediately).
  static void Function()? onActionHandled;

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: _onForegroundResponse,
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDescription,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        sunnahChannelId,
        sunnahChannelName,
        description: sunnahChannelDescription,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
        audioAttributesUsage: AudioAttributesUsage.notification,
      ),
    );
    _initialized = true;
  }

  void _onForegroundResponse(NotificationResponse response) {
    if (response.actionId == null) return;
    unawaited(() async {
      try {
        await handleNotificationAction(response);
      } catch (_) {
        // Foreground taps must stay resilient even if persistence fails.
      }
      onActionHandled?.call();
    }());
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<bool?> notificationsEnabled() async =>
      _android?.areNotificationsEnabled();

  Future<bool?> requestNotificationsPermission() async =>
      _android?.requestNotificationsPermission();

  Future<bool?> requestExactAlarmsPermission() async =>
      _android?.requestExactAlarmsPermission();

  Future<void> scheduleNag({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    required String payload,
    required Duration timeout,
    bool includeMarkDoneAction = true,
    bool useAlarmClock = true,
  }) async {
    if (!_initialized) await init();
    await _plugin.zonedSchedule(
      id: id,
      scheduledDate: tz.TZDateTime.from(when, tz.local),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
          playSound: true,
          enableVibration: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          timeoutAfter: timeout.inMilliseconds,
          actions: includeMarkDoneAction
              ? const <AndroidNotificationAction>[
                  AndroidNotificationAction(
                    'mark_done',
                    ArabicStrings.notifActionMarkDone,
                    showsUserInterface: false,
                    cancelNotification: true,
                  ),
                ]
              : null,
        ),
      ),
      androidScheduleMode: useAlarmClock
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.exactAllowWhileIdle,
      title: title,
      body: body,
      payload: payload,
    );
  }

  AndroidNotificationDetails _sunnahDetails({
    required SunnahReminderAction action,
    Duration? timeout,
  }) {
    final actionId = switch (action) {
      SunnahReminderAction.markSunnahsDone => 'mark_sunnahs_done',
      SunnahReminderAction.markNaflDone => 'mark_nafl_done',
    };
    final actionLabel = switch (action) {
      SunnahReminderAction.markSunnahsDone => ArabicStrings.sunnahActionLogged,
      SunnahReminderAction.markNaflDone => ArabicStrings.notifActionMarkDone,
    };
    return AndroidNotificationDetails(
      sunnahChannelId,
      sunnahChannelName,
      channelDescription: sunnahChannelDescription,
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
      playSound: true,
      enableVibration: true,
      audioAttributesUsage: AudioAttributesUsage.notification,
      timeoutAfter: timeout?.inMilliseconds,
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction(
          actionId,
          actionLabel,
          showsUserInterface: false,
          cancelNotification: true,
        ),
      ],
    );
  }

  /// One-shot Sunnah notification shown immediately (follow-up or catch-up).
  Future<void> showSunnah({
    required int id,
    required String title,
    required String body,
    required String payload,
    required SunnahReminderAction action,
    Duration? timeout,
  }) async {
    if (!_initialized) await init();
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: _sunnahDetails(action: action, timeout: timeout),
      ),
      payload: payload,
    );
  }

  /// One-shot Sunnah notification armed for an exact future instant.
  Future<void> scheduleSunnah({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    required String payload,
    required SunnahReminderAction action,
    Duration? timeout,
  }) async {
    if (!_initialized) await init();
    await _plugin.zonedSchedule(
      id: id,
      scheduledDate: tz.TZDateTime.from(when, tz.local),
      notificationDetails: NotificationDetails(
        android: _sunnahDetails(action: action, timeout: timeout),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      title: title,
      body: body,
      payload: payload,
    );
  }

  Future<void> cancel(int id) async {
    await _plugin.cancel(id: id);
  }

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  Future<void> cancelAllPending() async {
    await _plugin.cancelAllPendingNotifications();
  }

  /// Cancels every scheduled slot of a prayer without needing an initialized
  /// plugin (used from background isolates).
  static Future<void> cancelPrayerSlotsHeadless(
    Iterable<int> ids,
  ) async {
    for (final id in ids) {
      try {
        await _plugin.cancel(id: id);
      } catch (_) {
        // Plugin may not be registered in some headless contexts.
      }
    }
  }
}
