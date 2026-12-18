import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/arabic_strings.dart';
import '../../../providers/app_providers.dart';
import '../../../services/permission_health_service.dart';
import '../widgets/settings_shared.dart';

class HealthSettingsPage extends ConsumerWidget {
  const HealthSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(permissionHealthProvider);
    final notifier = ref.read(permissionHealthProvider.notifier);
    return RefreshIndicator(
      onRefresh: notifier.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          SettingsSectionCard(
            children: [
              _HealthSection(
                health: async.value,
                loading: async.isLoading,
                error: async.hasError ? async.error.toString() : null,
                onRefresh: notifier.refresh,
                onRequestAll: notifier.requestAll,
                onRequest: notifier.request,
                onOpenSettings: () => ref
                    .read(permissionHealthServiceProvider)
                    .openAppSettingsPage(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HealthSection extends StatelessWidget {
  const _HealthSection({
    required this.health,
    required this.loading,
    required this.error,
    required this.onRefresh,
    required this.onRequestAll,
    required this.onRequest,
    required this.onOpenSettings,
  });

  final PermissionHealth? health;
  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onRequestAll;
  final Future<void> Function(String kind) onRequest;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = health;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (loading && current == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (current != null) ...[
          _HealthRow(
            icon: Icons.notifications_active_rounded,
            title: ArabicStrings.healthNotifications,
            granted: current.notifications,
            onRequest: () => onRequest('notifications'),
          ),
          _HealthRow(
            icon: Icons.alarm_rounded,
            title: ArabicStrings.healthExactAlarms,
            granted: current.exactAlarms,
            onRequest: () => onRequest('exact'),
          ),
          _HealthRow(
            icon: Icons.fullscreen_rounded,
            title: ArabicStrings.healthFullScreen,
            granted: current.fullScreenIntent,
            onRequest: () => onRequest('fullscreen'),
          ),
          _HealthRow(
            icon: Icons.battery_charging_full_rounded,
            title: ArabicStrings.healthBattery,
            granted: current.batteryUnrestricted,
            onRequest: () => onRequest('battery'),
          ),
          _HealthRow(
            icon: Icons.folder_rounded,
            title: ArabicStrings.healthStorage,
            granted: current.storage,
            onRequest: () => onRequest('storage'),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 8),
          Text(
            error!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        if (loading && current != null) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: loading ? null : onRequestAll,
                icon: const Icon(Icons.verified_user_rounded),
                label: const Text(ArabicStrings.requestAllPermissions),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: ArabicStrings.refreshHealth,
              onPressed: loading ? null : onRefresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: onOpenSettings,
            icon: const Icon(Icons.settings_rounded),
            label: const Text(ArabicStrings.openSystemSettings),
          ),
        ),
        const SizedBox(height: 8),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 8),
          leading: Icon(
            Icons.phone_android_rounded,
            color: theme.colorScheme.primary,
          ),
          title: const Text(ArabicStrings.oemGuide),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                ArabicStrings.oemGuideBody,
                style: theme.textTheme.bodySmall?.copyWith(height: 1.7),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _HealthRow extends StatelessWidget {
  const _HealthRow({
    required this.icon,
    required this.title,
    required this.granted,
    required this.onRequest,
  });

  final IconData icon;
  final String title;
  final bool granted;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = granted ? Colors.green : theme.colorScheme.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              granted
                  ? ArabicStrings.healthGranted
                  : ArabicStrings.healthMissing,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (!granted)
            TextButton(
              onPressed: onRequest,
              child: const Text(ArabicStrings.permissionEnable),
            ),
        ],
      ),
    );
  }
}
