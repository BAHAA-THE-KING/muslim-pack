import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/constants/arabic_strings.dart';
import '../domain/models/day_timespan.dart';
import '../domain/models/enums.dart';
import '../providers/app_providers.dart';
import 'prayer_time_service.dart';

/// Publishes a compact snapshot of Today's prayer card to the Android
/// home-screen widget. The native side stores it and redraws every minute, so
/// the countdown keeps running even after the app is killed.
class PrayerWidgetService {
  const PrayerWidgetService();

  static const MethodChannel _channel =
      MethodChannel('com.muslimpack.muslim_pack/widget_data');

  static Future<void> sync(TodayState state) async {
    try {
      await _channel.invokeMethod<bool>('updatePrayerWidget', {
        'json': jsonEncode(buildPayload(state)),
      });
    } catch (_) {
      // Widget support is Android-only and best-effort.
    }
  }

  /// True when the user tapped the widget and asked for the Today tab.
  static Future<bool> consumeTodayOpen() async {
    try {
      return await _channel.invokeMethod<bool>('consumeTodayOpen') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Map<String, Object?> buildPayload(TodayState state) {
    final now = state.now;
    final active = state.active;
    final int nextIndex;
    final String modeLabel;
    final String nextName;
    final int startMs;
    final int endMs;

    if (active != null && state.activePrayerIsPending) {
      final window = active.window;
      modeLabel = ArabicStrings.activePrayer;
      nextName = active.prayer.nameForDateKey(active.dateKey);
      startMs = window.startAt.millisecondsSinceEpoch;
      endMs = (now.isBefore(window.nagCutoffAt)
              ? window.nagCutoffAt
              : window.missedCutoffAt)
          .millisecondsSinceEpoch;
      nextIndex = active.dateKey == state.dateKey
          ? PrayerType.values.indexOf(active.prayer)
          : -1;
    } else {
      final window = state.nextWindow;
      modeLabel = ArabicStrings.nextPrayer;
      nextName = window.prayer.nameForDateKey(window.dateKey);
      startMs = window.startAt.millisecondsSinceEpoch;
      endMs = window.startAt.millisecondsSinceEpoch;
      nextIndex = window.dateKey == state.dateKey
          ? PrayerType.values.indexOf(window.prayer)
          : -1;
    }

    final prayers = <Map<String, Object?>>[];
    for (final prayer in PrayerType.values) {
      final start = state.windows[prayer]?.startAt;
      prayers.add({
        'key': prayer.dbKey,
        'name': prayer.nameForDateKey(state.dateKey),
        'time': start == null ? '--:--' : PrayerTimeService.formatTime(start),
        'status': _statusCode(state.statusFor(prayer)),
      });
    }

    final span = DayTimespanResolver.resolve(
      now: now,
      today: state.times,
      yesterday: state.yesterdayTimes,
    );

    return {
      'dateKey': state.dateKey,
      'generatedAt': now.millisecondsSinceEpoch,
      'prayers': prayers,
      'nextIndex': nextIndex,
      'modeLabel': modeLabel,
      'nextName': nextName,
      'nextStartMillis': startMs,
      'nextEndMillis': endMs,
      // Hero-scene settings mirrored from the homepage card.
      'sceneStyle': state.settings.heroSceneStyle.dbKey,
      'sceneAnimated': state.settings.heroSceneAnimated,
      'timespan': span.timespan.name,
      'timespanProgress': span.progress,
    };
  }

  static int _statusCode(PrayerStatus status) => switch (status) {
        PrayerStatus.doneOnTime || PrayerStatus.qadaDone => 2,
        PrayerStatus.missed => 3,
        PrayerStatus.activePending => 1,
        PrayerStatus.upcoming => 0,
      };
}
