import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/core/theme/app_theme.dart';
import 'package:muslim_pack/core/theme/prayer_status_colors.dart';
import 'package:muslim_pack/core/theme/theme_presets.dart';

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
}
