import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/core/theme/app_theme.dart';
import 'package:muslim_pack/core/theme/prayer_status_colors.dart';
import 'package:muslim_pack/core/theme/theme_presets.dart';
import 'package:muslim_pack/core/utils/date_keys.dart';
import 'package:muslim_pack/domain/models/app_settings.dart';
import 'package:muslim_pack/domain/models/enums.dart';
import 'package:muslim_pack/domain/models/qada_models.dart';
import 'package:muslim_pack/domain/models/sunnah_models.dart';
import 'package:muslim_pack/features/today/today_screen.dart';
import 'package:muslim_pack/providers/app_providers.dart';
import 'package:muslim_pack/services/prayer_time_service.dart';

class _FakeTodayNotifier extends TodayNotifier {
  _FakeTodayNotifier(this.initial);

  TodayState initial;

  @override
  Future<TodayState> build() async => initial;

  @override
  Future<void> markDone(PrayerType prayer, {String? dateKey}) async {
    final current = state.value!;
    final statuses = Map<PrayerType, PrayerStatus>.from(current.statuses)
      ..[prayer] = PrayerStatus.doneOnTime;
    initial = TodayState(
      dateKey: current.dateKey,
      now: current.now,
      settings: current.settings,
      times: current.times,
      yesterdayTimes: current.yesterdayTimes,
      windows: current.windows,
      entries: current.entries,
      statuses: statuses,
      sunnahEntries: current.sunnahEntries,
      active: current.active,
      nextWindow: current.nextWindow,
      debt: current.debt,
      sunrise: current.sunrise,
      crossMidnightIshaEntry: current.crossMidnightIshaEntry,
    );
    state = AsyncData(initial);
  }

  @override
  Future<void> undoDone(PrayerType prayer, {String? dateKey}) async {}
}

void main() {
  group('AppTheme', () {
    test('builds a Material 3 light theme with status extensions', () {
      final theme = AppTheme.build(
        ThemePresets.byId('emerald').seedColor,
        Brightness.light,
      );

      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.light);
      expect(theme.extension<PrayerStatusColors>(), PrayerStatusColors.light);
    });

    test('builds a dark theme with dark status extensions', () {
      final theme = AppTheme.build(
        ThemePresets.byId('plum').seedColor,
        Brightness.dark,
      );

      expect(theme.brightness, Brightness.dark);
      expect(theme.extension<PrayerStatusColors>(), PrayerStatusColors.dark);
    });
  });

  testWidgets('renders the Arabic app name inside an RTL MaterialApp', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(
          ThemePresets.byId('emerald').seedColor,
          Brightness.light,
        ),
        home: const Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: Center(child: Text(ArabicStrings.appName)),
          ),
        ),
      ),
    );

    expect(find.text(ArabicStrings.appName), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text(ArabicStrings.appName))),
      TextDirection.rtl,
    );
  });

  testWidgets(
    'marking the active prayer done hides the hero action and reveals Rawatib',
    (tester) async {
      await initializeDateFormatting('ar');

      final settings = AppSettings.defaults();
      final now = DateTime(2026, 6, 11, 13, 0); // Thursday, Dhuhr is active.
      final timeService = PrayerTimeService(settings);
      final times = timeService.timesFor(now);
      final windows = timeService.windowsForDate(now);
      final active = timeService.findActiveWindow(now);
      final nextWindow = timeService.nextUpcomingWindow(now);
      expect(active?.prayer, PrayerType.dhuhr);

      final statuses = <PrayerType, PrayerStatus>{
        for (final prayer in PrayerType.values)
          prayer: prayer == PrayerType.dhuhr
              ? PrayerStatus.activePending
              : PrayerStatus.upcoming,
      };

      final state = TodayState(
        dateKey: DateKeys.todayKey(now),
        now: now,
        settings: settings,
        times: times,
        yesterdayTimes: timeService.timesFor(
          now.subtract(const Duration(days: 1)),
        ),
        windows: windows,
        entries: const {},
        statuses: statuses,
        sunnahEntries: const {},
        active: active,
        nextWindow: nextWindow,
        debt: QadaGlobalSummary.empty(),
        sunrise: times.sunrise,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayProvider.overrideWith(() => _FakeTodayNotifier(state)),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            theme: AppTheme.build(
              ThemePresets.byId('emerald').seedColor,
              Brightness.light,
            ),
            home: const Scaffold(body: TodayScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final markDoneLabel =
          '${ArabicStrings.markPrayerDone} (${PrayerType.dhuhr.nameAr})';
      expect(find.text(markDoneLabel), findsOneWidget);
      expect(
        find.textContaining(SunnahType.dhuhrBefore.nameAr),
        findsNothing,
      );

      await tester.tap(find.text(markDoneLabel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text(markDoneLabel), findsNothing);
      expect(
        find.text(
          ArabicStrings.activePrayerCompleted.replaceFirst(
            '%s',
            PrayerType.dhuhr.nameAr,
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(SunnahType.dhuhrBefore.nameAr),
        findsOneWidget,
      );
    },
  );
}
