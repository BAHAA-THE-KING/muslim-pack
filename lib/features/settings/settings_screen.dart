import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/arabic_strings.dart';
import '../../domain/models/app_settings.dart';
import '../../providers/app_providers.dart';
import 'pages/appearance_settings_page.dart';
import 'pages/backup_settings_page.dart';
import 'pages/health_settings_page.dart';
import 'pages/prayer_settings_page.dart';
import 'pages/sunnah_settings_page.dart';
import 'settings_hub.dart';
import 'settings_types.dart';
import 'widgets/settings_shared.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.isActive = true});

  /// When false (the Settings tab is offstage inside the shell's
  /// `IndexedStack`) the detail page must not register a `PopScope`, or it
  /// would swallow the system back button on other tabs.
  final bool isActive;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  SettingsPage? _page;

  void _open(SettingsPage page) {
    setState(() => _page = page);
    if (page == SettingsPage.health) {
      // Re-check Android permissions whenever the reliability page is opened.
      ref.read(permissionHealthProvider.notifier).refresh();
    }
  }

  void _back() => setState(() => _page = null);

  Future<void> _refresh() async {
    await ref.read(settingsProvider.notifier).refresh();
    await ref.read(permissionHealthProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(settingsProvider);
    return TickerMode(
      enabled: widget.isActive,
      child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => SettingsErrorView(
          message: error.toString(),
          onRetry: () => ref.invalidate(settingsProvider),
        ),
        data: (settings) {
          final page = _page;
          if (page == null) {
            return SettingsHub(
              settings: settings,
              onOpen: _open,
              onRefresh: _refresh,
            );
          }
          return _buildDetail(context, page, settings);
        },
      ),
    );
  }

  Widget _buildDetail(
    BuildContext context,
    SettingsPage page,
    AppSettings settings,
  ) {
    final body = switch (page) {
      SettingsPage.appearance => AppearanceSettingsPage(settings: settings),
      SettingsPage.prayer => PrayerSettingsPage(settings: settings),
      SettingsPage.sunnah => SunnahSettingsPage(settings: settings),
      SettingsPage.backup => BackupSettingsPage(settings: settings),
      SettingsPage.health => const HealthSettingsPage(),
    };

    final detail = Column(
      children: [
        AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: ArabicStrings.previous,
            onPressed: _back,
            icon: Icon(settingsBackIcon(context)),
          ),
          title: Text(
            page.titleAr,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const Divider(height: 1),
        Expanded(child: body),
      ],
    );

    if (!widget.isActive) return detail;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _back();
      },
      child: detail,
    );
  }
}
