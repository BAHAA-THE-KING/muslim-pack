import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/core/theme/app_theme.dart';
import 'package:muslim_pack/core/theme/theme_presets.dart';
import 'package:muslim_pack/domain/models/app_settings.dart';
import 'package:muslim_pack/features/settings/pages/appearance_settings_page.dart';
import 'package:muslim_pack/providers/app_providers.dart';

class _FakeSettingsNotifier extends SettingsNotifier {
  _FakeSettingsNotifier(this.initial);

  final AppSettings initial;
  bool? capturedMonthNames;

  @override
  Future<AppSettings> build() async => initial;

  @override
  Future<void> setUseShamiMonthNames(bool value) async {
    capturedMonthNames = value;
  }
}

void main() {
  testWidgets('appearance page toggles Shami month names', (tester) async {
    final notifier = _FakeSettingsNotifier(AppSettings.defaults());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsProvider.overrideWith(() => notifier)],
        child: MaterialApp(
          theme: AppTheme.build(
            ThemePresets.byId('emerald').seedColor,
            Brightness.light,
          ),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: AppearanceSettingsPage(settings: AppSettings.defaults()),
            ),
          ),
        ),
      ),
    );
    // The appearance preview animates continuously, so settle is not usable.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final toggle = find.widgetWithText(
      SwitchListTile,
      ArabicStrings.shamiMonthNamesToggle,
    );
    expect(toggle, findsOneWidget);
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    expect(find.text(ArabicStrings.shamiMonthNamesDesc), findsOneWidget);

    await tester.scrollUntilVisible(
      toggle,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(toggle);
    await tester.pump();
    expect(notifier.capturedMonthNames, isFalse);
  });
}
