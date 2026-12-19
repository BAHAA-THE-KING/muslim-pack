import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/core/theme/app_theme.dart';
import 'package:muslim_pack/core/theme/theme_presets.dart';
import 'package:muslim_pack/domain/models/app_settings.dart';
import 'package:muslim_pack/domain/models/hero_scene_style.dart';
import 'package:muslim_pack/features/settings/pages/appearance_settings_page.dart';
import 'package:muslim_pack/providers/app_providers.dart';

class _FakeSettingsNotifier extends SettingsNotifier {
  _FakeSettingsNotifier(this.initial);

  AppSettings initial;
  bool? capturedMonthNames;
  HeroSceneStyle? capturedStyle;
  bool? capturedAnimated;

  @override
  Future<AppSettings> build() async => initial;

  @override
  Future<void> setUseShamiMonthNames(bool value) async {
    capturedMonthNames = value;
  }

  @override
  Future<void> setHeroSceneStyle(HeroSceneStyle style) async {
    capturedStyle = style;
    initial = initial.copyWith(heroSceneStyle: style);
    state = AsyncData(initial);
  }

  @override
  Future<void> setHeroSceneAnimated(bool value) async {
    capturedAnimated = value;
    initial = initial.copyWith(heroSceneAnimated: value);
    state = AsyncData(initial);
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
              body: Consumer(
                builder: (context, ref, _) {
                  final settings =
                      ref.watch(settingsProvider).value ??
                      AppSettings.defaults();
                  return AppearanceSettingsPage(settings: settings);
                },
              ),
            ),
          ),
        ),
      ),
    );
    // The appearance preview animates continuously, so settle is not usable.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final styleLabel = find.text(ArabicStrings.heroSceneStyleLabel);
    await tester.scrollUntilVisible(
      styleLabel,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(find.text(HeroSceneStyle.dayCycle.labelAr), findsOneWidget);
    expect(find.text(HeroSceneStyle.retroPixel.labelAr), findsOneWidget);
    expect(find.text(HeroSceneStyle.minimalGradient.labelAr), findsOneWidget);

    final animationToggle = find.widgetWithText(
      SwitchListTile,
      ArabicStrings.heroSceneAnimatedLabel,
    );
    await tester.scrollUntilVisible(
      animationToggle,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(animationToggle, findsOneWidget);
    expect(tester.widget<SwitchListTile>(animationToggle).value, isTrue);
    expect(tester.widget<SwitchListTile>(animationToggle).onChanged, isNotNull);

    await tester.ensureVisible(find.text(HeroSceneStyle.retroPixel.labelAr));
    await tester.pump();
    await tester.tap(find.text(HeroSceneStyle.retroPixel.labelAr));
    await tester.pump();
    expect(notifier.capturedStyle, HeroSceneStyle.retroPixel);

    await tester.tap(animationToggle);
    await tester.pump();
    expect(notifier.capturedAnimated, isFalse);

    await tester.ensureVisible(find.text(HeroSceneStyle.minimalGradient.labelAr));
    await tester.pump();
    await tester.tap(find.text(HeroSceneStyle.minimalGradient.labelAr));
    await tester.pump();
    expect(notifier.capturedStyle, HeroSceneStyle.minimalGradient);
    expect(
      tester.widget<SwitchListTile>(animationToggle).onChanged,
      isNull,
    );

    final toggle = find.widgetWithText(
      SwitchListTile,
      ArabicStrings.shamiMonthNamesToggle,
    );
    await tester.scrollUntilVisible(
      toggle,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(toggle, findsOneWidget);
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    expect(find.text(ArabicStrings.shamiMonthNamesDesc), findsOneWidget);

    await tester.tap(toggle);
    await tester.pump();
    expect(notifier.capturedMonthNames, isFalse);
  });
}
