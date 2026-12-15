import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/arabic_strings.dart';
import '../../../domain/models/app_settings.dart';
import '../../../domain/models/backup_models.dart';
import '../../../providers/app_providers.dart';
import '../widgets/settings_shared.dart';

class BackupSettingsPage extends ConsumerStatefulWidget {
  const BackupSettingsPage({super.key, required this.settings});

  final AppSettings settings;

  @override
  ConsumerState<BackupSettingsPage> createState() => _BackupSettingsPageState();
}

class _BackupSettingsPageState extends ConsumerState<BackupSettingsPage> {
  bool _busy = false;

  Future<void> _export({required bool share}) async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final service = ref.read(backupServiceProvider);
      if (share) {
        await service.exportToShareSheet();
      } else {
        final target = await service.exportToSaveDialog();
        if (target == null) return;
      }
      await ref.read(settingsProvider.notifier).refresh();
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text(ArabicStrings.backupCreated)),
      );
    } catch (e, st) {
      debugPrint('Backup export failed: $e\n$st');
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('${ArabicStrings.backupFailed}\n$e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importBackup() async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final inspection = await ref
          .read(backupServiceProvider)
          .pickAndInspectBackup();
      if (inspection == null || !mounted) return;
      if (!inspection.isValid) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              inspection.errorMessage ?? ArabicStrings.backupInvalid,
            ),
          ),
        );
        return;
      }
      final confirmed = await _confirmRestore(inspection);
      if (confirmed != true) return;
      await ref.read(backupServiceProvider).confirmRestoreBackup(inspection);
      ref.invalidate(todayProvider);
      ref.invalidate(calendarProvider);
      ref.invalidate(qadaProvider);
      // Refresh in place instead of invalidating: this keeps the backup page
      // mounted so the success snackbar below is still shown.
      await ref.read(settingsProvider.notifier).refresh();
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text(ArabicStrings.restoreSuccess)),
      );
    } catch (e, st) {
      debugPrint('Backup restore failed: $e\n$st');
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('${ArabicStrings.restoreFailed}\n$e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool?> _confirmRestore(BackupInspectionResult inspection) {
    final created = inspection.createdAt;
    final createdLabel = created == null
        ? '—'
        : DateFormat('yyyy/MM/dd HH:mm', 'ar').format(created);
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(ArabicStrings.backupInspectionTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              inspection.sourceLabel ?? '',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            SettingsInfoRow(
              label: ArabicStrings.backupDaysTracked,
              value: '${inspection.daysTracked}',
            ),
            SettingsInfoRow(
              label: ArabicStrings.backupDonePrayers,
              value: '${inspection.totalDonePrayers}',
            ),
            SettingsInfoRow(
              label: ArabicStrings.backupRemainingDebt,
              value: '${inspection.totalRemainingDebt}',
            ),
            SettingsInfoRow(
              label: ArabicStrings.backupCreatedAt,
              value: createdLabel,
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                ArabicStrings.restoreWarning,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(ArabicStrings.cancelImport),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(ArabicStrings.restoreNow),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => ref.read(settingsProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          SettingsSectionCard(
            children: [
              _BackupSection(
                settings: widget.settings,
                busy: _busy,
                onSave: () => _export(share: false),
                onShare: () => _export(share: true),
                onImport: _importBackup,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BackupSection extends StatelessWidget {
  const _BackupSection({
    required this.settings,
    required this.busy,
    required this.onSave,
    required this.onShare,
    required this.onImport,
  });

  final AppSettings settings;
  final bool busy;
  final Future<void> Function() onSave;
  final Future<void> Function() onShare;
  final Future<void> Function() onImport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lastBackup = DateTime.tryParse(settings.lastBackupAt);
    final lastBackupLabel = lastBackup == null
        ? ArabicStrings.neverBackedUp
        : DateFormat('yyyy/MM/dd HH:mm', 'ar').format(lastBackup);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.history_rounded,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${ArabicStrings.lastBackupAt}: $lastBackupLabel',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: busy ? null : onSave,
                icon: const Icon(Icons.save_alt_rounded),
                label: const Text(ArabicStrings.saveDbFile),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: busy ? null : onShare,
                icon: const Icon(Icons.ios_share_rounded),
                label: const Text(ArabicStrings.shareDbFile),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          ArabicStrings.importInstruction,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: busy ? null : onImport,
            icon: const Icon(Icons.restore_rounded),
            label: const Text(ArabicStrings.importDbFile),
          ),
        ),
        if (busy) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
        ],
      ],
    );
  }
}
