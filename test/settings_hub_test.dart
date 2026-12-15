import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/core/theme/app_theme.dart';
import 'package:muslim_pack/core/theme/theme_presets.dart';
import 'package:muslim_pack/domain/models/app_settings.dart';
import 'package:muslim_pack/features/settings/settings_screen.dart';
import 'package:muslim_pack/features/settings/settings_types.dart';
import 'package:muslim_pack/providers/app_providers.dart';
import 'package:muslim_pack/services/permission_health_service.dart';

class _FakeSettingsNotifier extends SettingsNotifier {
  _FakeSettingsNotifier(this.initial);

  final AppSettings initial;

  @override
  Future<AppSettings> build() async => initial;
}

class _FakePermissionHealthNotifier extends PermissionHealthNotifier {
  _FakePermissionHealthNotifier(this.initial);

  final PermissionHealth initial;

  @override
  Future<PermissionHealth> build() async => initial;
}

void main() {
  testWidgets('settings hub opens a page and returns via the back action', (
    tester,
  ) async {
    await initializeDateFormatting('ar');

    final settings = AppSettings.defaults().copyWith(heroSceneAnimated: false);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(() => _FakeSettingsNotifier(settings)),
          permissionHealthProvider.overrideWith(
            () => _FakePermissionHealthNotifier(PermissionHealth.unknown),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.build(
            ThemePresets.byId('emerald').seedColor,
            Brightness.light,
          ),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: SettingsScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(ArabicStrings.settingsHubHint), findsOneWidget);
    for (final page in SettingsPage.values) {
      expect(find.text(page.hubTitleAr), findsOneWidget);
    }

    await tester.tap(find.text(SettingsPage.appearance.hubTitleAr));
    await tester.pumpAndSettle();

    expect(find.text(ArabicStrings.themeMode), findsOneWidget);
    expect(find.text(ArabicStrings.settingsHubHint), findsNothing);

    await tester.tap(find.byTooltip(ArabicStrings.previous));
    await tester.pumpAndSettle();

    expect(find.text(ArabicStrings.settingsHubHint), findsOneWidget);
  });
}
