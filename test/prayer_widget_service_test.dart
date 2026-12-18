import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/core/utils/date_keys.dart';
import 'package:muslim_pack/domain/models/app_settings.dart';
import 'package:muslim_pack/domain/models/enums.dart';
import 'package:muslim_pack/domain/models/qada_models.dart';
import 'package:muslim_pack/providers/app_providers.dart';
import 'package:muslim_pack/services/prayer_time_service.dart';
import 'package:muslim_pack/services/prayer_widget_service.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  group('PrayerWidgetService payload', () {
    test('mirrors five times, status codes, and the highlighted active prayer',
        () {
      // A Friday, so Dhuhr must use the Jumu'ah label like the homepage card.
      final now = DateTime(2026, 12, 18, 15, 30);
      final settings = AppSettings.defaults();
      final timeService = PrayerTimeService(settings);
      final dateKey = DateKeys.todayKey(now);
      final times = timeService.timesFor(now);
      final windows = timeService.windowsForDate(now);
      const statuses = <PrayerType, PrayerStatus>{
        PrayerType.fajr: PrayerStatus.doneOnTime,
        PrayerType.dhuhr: PrayerStatus.doneOnTime,
        PrayerType.asr: PrayerStatus.activePending,
        PrayerType.maghrib: PrayerStatus.upcoming,
        PrayerType.isha: PrayerStatus.upcoming,
      };
      final state = TodayState(
        dateKey: dateKey,
        now: now,
        settings: settings,
        times: times,
        yesterdayTimes: timeService.timesFor(now.subtract(const Duration(days: 1))),
        windows: windows,
        entries: const {},
        statuses: statuses,
        sunnahEntries: const {},
        active: ActivePrayerWindow(
          dateKey: dateKey,
          prayer: PrayerType.asr,
          window: windows[PrayerType.asr]!,
        ),
        nextWindow: timeService.nextUpcomingWindow(now),
        debt: QadaGlobalSummary(
          items: const [],
          completedQadaLogs: 0,
          recentDailyPace: 0,
        ),
        sunrise: times.sunrise,
      );

      final payload = PrayerWidgetService.buildPayload(state);
      final prayers = payload['prayers']! as List<Map<String, Object?>>;

      expect(prayers, hasLength(5));
      expect(
        prayers.map((item) => item['key']).toList(),
        ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'],
      );
      expect(
        prayers.map((item) => item['status']).toList(),
        [2, 2, 1, 0, 0],
      );
      expect(
        prayers[1]['name'],
        PrayerType.dhuhr.nameForDateKey(dateKey),
      );
      expect(prayers[1]['name'], ArabicStrings.fridayPrayer);
      for (final item in prayers) {
        expect(item['name'], isNotEmpty);
        expect(item['time'], isNotEmpty);
      }

      expect(payload['nextIndex'], 2);
      expect(payload['modeLabel'], ArabicStrings.activePrayer);
      expect(payload['nextName'], PrayerType.asr.nameForDateKey(dateKey));
      expect(payload['nextStartMillis'], windows[PrayerType.asr]!.startAt.millisecondsSinceEpoch);

      final asrWindow = windows[PrayerType.asr]!;
      final expectedEnd = now.isBefore(asrWindow.nagCutoffAt)
          ? asrWindow.nagCutoffAt
          : asrWindow.missedCutoffAt;
      expect(payload['nextEndMillis'], expectedEnd.millisecondsSinceEpoch);
    });

    test('falls back to the next upcoming window after completion', () {
      final now = DateTime(2026, 12, 18, 10, 0);
      final settings = AppSettings.defaults();
      final timeService = PrayerTimeService(settings);
      final dateKey = DateKeys.todayKey(now);
      final times = timeService.timesFor(now);
      final windows = timeService.windowsForDate(now);
      final nextWindow = timeService.nextUpcomingWindow(now);
      final state = TodayState(
        dateKey: dateKey,
        now: now,
        settings: settings,
        times: times,
        yesterdayTimes: timeService.timesFor(now.subtract(const Duration(days: 1))),
        windows: windows,
        entries: const {},
        statuses: const {},
        sunnahEntries: const {},
        active: null,
        nextWindow: nextWindow,
        debt: QadaGlobalSummary(
          items: const [],
          completedQadaLogs: 0,
          recentDailyPace: 0,
        ),
        sunrise: times.sunrise,
      );

      final payload = PrayerWidgetService.buildPayload(state);

      expect(payload['modeLabel'], ArabicStrings.nextPrayer);
      expect(payload['nextName'], nextWindow.prayer.nameForDateKey(nextWindow.dateKey));
      expect(payload['nextEndMillis'], nextWindow.startAt.millisecondsSinceEpoch);
      final expectedIndex = nextWindow.dateKey == dateKey
          ? PrayerType.values.indexOf(nextWindow.prayer)
          : -1;
      expect(payload['nextIndex'], expectedIndex);
    });
  });
}
