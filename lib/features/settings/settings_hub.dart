import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/arabic_strings.dart';
import '../../domain/models/app_settings.dart';
import '../../providers/app_providers.dart';
import '../../services/permission_health_service.dart';
import 'settings_types.dart';
import 'widgets/settings_shared.dart';

class SettingsHub extends ConsumerWidget {
  const SettingsHub({
    super.key,
    required this.settings,
    required this.onOpen,
    required this.onRefresh,
  });

  final AppSettings settings;
  final ValueChanged<SettingsPage> onOpen;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final health = ref.watch(permissionHealthProvider);
    final healthState = health.value;
    final healthOk = healthState?.allCriticalGranted ?? false;
    final healthLabel = healthState == null && health.isLoading
        ? ArabicStrings.healthChecking
        : (healthState != null && healthOk
              ? ArabicStrings.healthGranted
              : ArabicStrings.healthMissing);
    final healthColor = healthState != null && !healthOk
        ? theme.colorScheme.error
        : null;

    final tiles = <_HubTileData>[
      _HubTileData(
        page: SettingsPage.appearance,
        subtitle: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: settings.seedColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(settingsThemeModeLabel(settings.themeMode)),
          ],
        ),
      ),
      _HubTileData(
        page: SettingsPage.prayer,
        subtitle: Text(
          settings.locationName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      _HubTileData(
        page: SettingsPage.sunnah,
        subtitle: Text(
          settings.sunnahEnabled
              ? ArabicStrings.settingsEnabledShort
              : ArabicStrings.settingsDisabledShort,
        ),
      ),
      _HubTileData(
        page: SettingsPage.backup,
        subtitle: _backupSubtitle(theme, settings, healthState),
      ),
      _HubTileData(
        page: SettingsPage.health,
        subtitle: Text(
          healthLabel,
          style: healthColor == null ? null : TextStyle(color: healthColor),
        ),
      ),
    ];

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          Text(
            ArabicStrings.settingsTitle,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            ArabicStrings.settingsHubHint,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          _HubGroup(
            title: ArabicStrings.settingsGroupExperience,
            tiles: tiles.sublist(0, 3),
            onOpen: onOpen,
          ),
          const SizedBox(height: 18),
          _HubGroup(
            title: ArabicStrings.settingsGroupData,
            tiles: tiles.sublist(3),
            onOpen: onOpen,
          ),
        ],
      ),
    );
  }
}

String _lastBackupLabel(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return ArabicStrings.neverBackedUp;
  return DateFormat('yyyy/MM/dd HH:mm', 'ar').format(parsed);
}

Widget _backupSubtitle(
  ThemeData theme,
  AppSettings settings,
  PermissionHealth? health,
) {
  if (settings.autoBackupEnabled && health != null && !health.storage) {
    return Text(
      ArabicStrings.autoBackupHubNeedsPermission,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: theme.colorScheme.error),
    );
  }
  return Text(
    _lastBackupLabel(settings.lastBackupAt),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
  );
}

class _HubTileData {
  const _HubTileData({required this.page, required this.subtitle});

  final SettingsPage page;
  final Widget subtitle;
}

class _HubGroup extends StatelessWidget {
  const _HubGroup({
    required this.title,
    required this.tiles,
    required this.onOpen,
  });

  final String title;
  final List<_HubTileData> tiles;
  final ValueChanged<SettingsPage> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
          child: Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var index = 0; index < tiles.length; index++) ...[
                if (index > 0) const Divider(height: 1, indent: 72),
                _HubTile(
                  data: tiles[index],
                  onTap: () => onOpen(tiles[index].page),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _HubTile extends StatelessWidget {
  const _HubTile({required this.data, required this.onTap});

  final _HubTileData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          shape: BoxShape.circle,
        ),
        child: Icon(
          data.page.icon,
          color: theme.colorScheme.onPrimaryContainer,
          size: 22,
        ),
      ),
      title: Text(
        data.page.hubTitleAr,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: data.subtitle,
      trailing: Icon(settingsForwardChevron(context)),
      onTap: onTap,
    );
  }
}
