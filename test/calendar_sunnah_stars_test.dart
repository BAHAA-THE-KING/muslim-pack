import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/core/theme/app_theme.dart';
import 'package:muslim_pack/core/theme/theme_presets.dart';
import 'package:muslim_pack/domain/models/app_settings.dart';
import 'package:muslim_pack/domain/models/sunnah_models.dart';
import 'package:muslim_pack/features/calendar/calendar_screen.dart';
import 'package:muslim_pack/features/calendar/calendar_sunnah_stars.dart';
import 'package:muslim_pack/providers/app_providers.dart';

class _FakeCalendarNotifier extends CalendarNotifier {
  _FakeCalendarNotifier(this.initial);

  final CalendarState initial;

  @override
  Future<CalendarState> build() async => initial;
}

DailySunnahEntry _entry(String dateKey, SunnahType type) {
  final at = DateTime(2026, 12, 11, 8);
  return DailySunnahEntry(
    dateKey: dateKey,
    sunnah: type,
    rakahs: type.defaultRakahs,
    completedAt: at,
    updatedAt: at,
  );
}

CalendarState _state({
  required Map<String, Map<SunnahType, DailySunnahEntry>> sunnahsByDay,
  bool sunnahEnabled = true,
}) {
  final month = DateTime(2026, 12);
  return CalendarState(
    month: month,
    now: DateTime(2026, 12, 11, 12),
    settings: AppSettings.defaults().copyWith(
      onboarded: true,
      trackingStartDate: '2026-12-01',
      sunnahEnabled: sunnahEnabled,
      calendarTierStylesEnabled: false,
    ),
    statusesByDay: const {},
    sunnahsByDay: sunnahsByDay,
    doneOnTimeCount: 0,
    qadaDoneCount: 0,
    missedCount: 0,
    trackingStartKey: '2026-12-01',
  );
}

void main() {
  test('star layout is stable, scattered, and sized per Sunnah', () {
    final first = CalendarSunnahStarLayout.forType(
      SunnahType.fajrBefore,
      rtl: true,
    );
    final again = CalendarSunnahStarLayout.forType(
      SunnahType.fajrBefore,
      rtl: true,
    );
    expect(again.x, first.x);
    expect(again.y, first.y);
    expect(again.size, first.size);

    final layouts = [
      for (final type in SunnahType.values)
        CalendarSunnahStarLayout.forType(type, rtl: true),
    ];
    final xs = layouts.map((layout) => layout.x).toSet();
    final ys = layouts.map((layout) => layout.y).toSet();
    final sizes = layouts.map((layout) => layout.size).toSet();

    expect(xs.length, greaterThan(8));
    expect(ys.length, greaterThan(8));
    expect(sizes.length, greaterThan(4));
    for (final layout in layouts) {
      expect(layout.x, inInclusiveRange(0.12, 0.88));
      expect(layout.y, inInclusiveRange(0.30, 0.74));
      expect(
        layout.size,
        inInclusiveRange(
          CalendarSunnahStarLayout.minSize,
          CalendarSunnahStarLayout.maxSize,
        ),
      );
    }

    final fajr = CalendarSunnahStarLayout.forType(
      SunnahType.fajrBefore,
      rtl: true,
    );
    final isha = CalendarSunnahStarLayout.forType(
      SunnahType.ishaAfter,
      rtl: true,
    );
    expect(fajr.x, greaterThan(isha.x));
  });

  testWidgets('calendar day shows one star per logged Sunnah', (tester) async {
    await initializeDateFormatting('ar');
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const dateKey = '2026-12-11';
    final state = _state(
      sunnahsByDay: {
        dateKey: {
          SunnahType.fajrBefore: _entry(dateKey, SunnahType.fajrBefore),
          SunnahType.duha: _entry(dateKey, SunnahType.duha),
        },
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          calendarProvider.overrideWith(() => _FakeCalendarNotifier(state)),
        ],
        child: MaterialApp(
          theme: AppTheme.build(
            ThemePresets.byId('emerald').seedColor,
            Brightness.light,
          ),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: CalendarScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(ArabicStrings.calendarSunnahStarsLegend), findsOneWidget);
    expect(
      find.byKey(CalendarSunnahStars.starKey(dateKey, SunnahType.fajrBefore)),
      findsOneWidget,
    );
    expect(
      find.byKey(CalendarSunnahStars.starKey(dateKey, SunnahType.duha)),
      findsOneWidget,
    );
    expect(
      find.byKey(
        CalendarSunnahStars.starKey('2026-12-12', SunnahType.fajrBefore),
      ),
      findsNothing,
    );

    final fajrStar = tester.getTopLeft(
      find.byKey(CalendarSunnahStars.starKey(dateKey, SunnahType.fajrBefore)),
    );
    final duhaStar = tester.getTopLeft(
      find.byKey(CalendarSunnahStars.starKey(dateKey, SunnahType.duha)),
    );
    expect(fajrStar, isNot(duhaStar));

    final fajrSize = tester.getSize(
      find.byKey(CalendarSunnahStars.starKey(dateKey, SunnahType.fajrBefore)),
    );
    final duhaSize = tester.getSize(
      find.byKey(CalendarSunnahStars.starKey(dateKey, SunnahType.duha)),
    );
    expect(fajrSize, isNot(duhaSize));
  });

  testWidgets('hides Sunnah stars when tracking is off', (tester) async {
    await initializeDateFormatting('ar');
    const dateKey = '2026-12-11';
    final state = _state(
      sunnahEnabled: false,
      sunnahsByDay: {
        dateKey: {SunnahType.witr: _entry(dateKey, SunnahType.witr)},
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          calendarProvider.overrideWith(() => _FakeCalendarNotifier(state)),
        ],
        child: MaterialApp(
          theme: AppTheme.build(
            ThemePresets.byId('emerald').seedColor,
            Brightness.light,
          ),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: CalendarScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(ArabicStrings.calendarSunnahStarsLegend), findsNothing);
    expect(
      find.byKey(CalendarSunnahStars.starKey(dateKey, SunnahType.witr)),
      findsNothing,
    );
  });
}
