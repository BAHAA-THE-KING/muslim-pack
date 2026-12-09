import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/constants/arabic_strings.dart';
import 'background_workers.dart';

/// Thin, singleton wrapper around `flutter_local_notifications`.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String channelId = 'prayer_reminders_v2';
  static const String channelName = 'تنبيهات الصلاة';
  static const String channelDescription =
      'تذكيرات الصلاة المتكررة والتنبيهات التفاعلية.';

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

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
    _initialized = true;
  }

  void _onForegroundResponse(NotificationResponse response) {
    if (response.actionId == 'mark_done') {
      // Foreground taps are reconciled by the UI; the background handler owns
      // the actual database write while the app process is not visible.
    }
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
