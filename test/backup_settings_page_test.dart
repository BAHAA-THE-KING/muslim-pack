import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/core/theme/app_theme.dart';
import 'package:muslim_pack/core/theme/theme_presets.dart';
import 'package:muslim_pack/domain/models/app_settings.dart';
import 'package:muslim_pack/domain/models/backup_models.dart';
import 'package:muslim_pack/features/settings/pages/backup_settings_page.dart';
import 'package:muslim_pack/providers/app_providers.dart';
import 'package:muslim_pack/services/permission_health_service.dart';

class _FakePermissionHealthNotifier extends PermissionHealthNotifier {
  _FakePermissionHealthNotifier(this.initial);

  final PermissionHealth initial;

  @override
  Future<PermissionHealth> build() async => initial;

  @override
  Future<void> refresh() async {}
}

void main() {
  testWidgets('backup page renders automatic backups without overflow', (
    tester,
  ) async {
    await initializeDateFormatting('ar');
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final files = [
      for (var day = 18; day >= 13; day--)
        AutoBackupFile(
          name: '2026-12-$day.db',
          path: '/storage/emulated/0/Muslim Pack/backups/2026-12-$day.db',
          sizeBytes: 4096,
          modifiedAt: DateTime(2026, 12, day),
          backupDate: DateTime(2026, 12, day),
        ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          autoBackupFilesProvider.overrideWith((ref) async => files),
          permissionHealthProvider.overrideWith(
            () => _FakePermissionHealthNotifier(
              const PermissionHealth(
                notifications: true,
                exactAlarms: false,
                fullScreenIntent: true,
                batteryUnrestricted: true,
                location: true,
                storage: false,
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.build(
            ThemePresets.byId('emerald').seedColor,
            Brightness.light,
          ),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: BackupSettingsPage(settings: AppSettings.defaults()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(ArabicStrings.autoBackupSection), findsOneWidget);
    expect(find.text(ArabicStrings.autoBackupEnabled), findsOneWidget);
    expect(find.text(ArabicStrings.autoBackupPathValue), findsOneWidget);
    expect(find.text(ArabicStrings.autoBackupPermissionNeeded), findsOneWidget);
    expect(find.text(ArabicStrings.autoBackupExactAlarmTip), findsOneWidget);

    final listTitle = find.text(ArabicStrings.autoBackupListTitle);
    await tester.scrollUntilVisible(
      listTitle,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(listTitle, findsOneWidget);
    expect(find.text(ArabicStrings.autoBackupRestore), findsWidgets);

    final showAll = find.text(
      ArabicStrings.autoBackupShowAll.replaceFirst('%s', '6'),
    );
    await tester.scrollUntilVisible(
      showAll,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(showAll, findsOneWidget);
  });
}
