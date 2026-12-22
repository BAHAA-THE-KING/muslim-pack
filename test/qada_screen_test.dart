import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/core/theme/app_theme.dart';
import 'package:muslim_pack/core/theme/theme_presets.dart';
import 'package:muslim_pack/core/utils/date_keys.dart';
import 'package:muslim_pack/core/utils/month_names.dart';
import 'package:muslim_pack/domain/models/app_settings.dart';
import 'package:muslim_pack/domain/models/daily_prayer_entry.dart';
import 'package:muslim_pack/domain/models/enums.dart';
import 'package:muslim_pack/domain/models/qada_models.dart';
import 'package:muslim_pack/features/qada/qada_screen.dart';
import 'package:muslim_pack/providers/app_providers.dart';

class _FakeSettingsNotifier extends SettingsNotifier {
  @override
  Future<AppSettings> build() async => AppSettings.defaults();
}

class _FakeQadaNotifier extends QadaNotifier {
  _FakeQadaNotifier(this.summary);

  final QadaGlobalSummary summary;

  @override
  Future<QadaGlobalSummary> build() async => summary;
}

void main() {
  testWidgets('qada sort button switches the list from type to oldest first', (
    tester,
  ) async {
    await initializeDateFormatting('ar');

    final older = DateTime(2026, 12, 10);
    final newer = DateTime(2026, 12, 18);
    final summary = QadaGlobalSummary(
      items: [
        for (final prayer in PrayerType.values)
          PrayerDebtItem(
            prayer: prayer,
            customCount: prayer == PrayerType.fajr ? 2 : 0,
            calendarMissedCount: prayer == PrayerType.isha ? 2 : 0,
          ),
      ],
      completedQadaLogs: 0,
      recentDailyPace: 1,
      missedEntries: [
        DailyPrayerEntry(
          dateKey: DateKeys.toDateKey(older),
          prayer: PrayerType.isha,
          status: PrayerStatus.missed,
          scheduledAt: older,
          windowEndAt: older.add(const Duration(hours: 2)),
          updatedAt: older,
        ),
        DailyPrayerEntry(
          dateKey: DateKeys.toDateKey(newer),
          prayer: PrayerType.isha,
          status: PrayerStatus.missed,
          scheduledAt: newer,
          windowEndAt: newer.add(const Duration(hours: 2)),
          updatedAt: newer,
        ),
      ],
    );

    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(_FakeSettingsNotifier.new),
          qadaProvider.overrideWith(() => _FakeQadaNotifier(summary)),
        ],
        child: MaterialApp(
          theme: AppTheme.build(
            ThemePresets.byId('emerald').seedColor,
            Brightness.light,
          ),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: QadaScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip(ArabicStrings.qadaSort), findsOneWidget);
    expect(find.text(ArabicStrings.payOneQada.replaceFirst('%s', 'الفجر')), findsWidgets);
    expect(find.text(ArabicStrings.payThisQada), findsNothing);

    final sortButton = find.byTooltip(ArabicStrings.qadaSort);
    final listTitle = find.text(ArabicStrings.qadaListTitle);
    expect(
      tester.getTopLeft(sortButton).dy,
      closeTo(tester.getTopLeft(listTitle).dy, 24),
    );
    expect(
      tester.getTopLeft(sortButton).dx,
      lessThan(tester.getTopLeft(listTitle).dx),
    );

    await tester.ensureVisible(sortButton);
    await tester.pumpAndSettle();
    await tester.tap(sortButton);
    await tester.pumpAndSettle();
    final oldestOption = find.ancestor(
      of: find.text(ArabicStrings.qadaSortOldest),
      matching: find.byWidgetPredicate(
        (widget) => widget is CheckedPopupMenuItem,
      ),
    );
    await tester.tap(oldestOption);
    await tester.pumpAndSettle();

    expect(find.text(ArabicStrings.payThisQada), findsNWidgets(2));
    expect(
      find.text(
        GregorianMonthNames.formatFullDate(older, useShamiNames: true),
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        GregorianMonthNames.formatFullDate(newer, useShamiNames: true),
      ),
      findsOneWidget,
    );

    final olderDate = tester.getTopLeft(
      find.text(GregorianMonthNames.formatFullDate(older, useShamiNames: true)),
    );
    final newerDate = tester.getTopLeft(
      find.text(GregorianMonthNames.formatFullDate(newer, useShamiNames: true)),
    );
    expect(olderDate.dy, lessThan(newerDate.dy));
  });
}
