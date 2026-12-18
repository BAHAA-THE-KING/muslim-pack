import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/arabic_strings.dart';
import '../../../core/utils/date_keys.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.invalidate(autoBackupFilesProvider);
      try {
        ref.read(permissionHealthProvider.notifier).refresh();
      } catch (_) {
        // Permission health is best-effort on this page.
      }
    });
  }

  Future<void> _refreshAll() async {
    await ref.read(settingsProvider.notifier).refresh();
    try {
      await ref.read(permissionHealthProvider.notifier).refresh();
    } catch (_) {
      // Keep the page usable if permissions cannot be inspected.
    }
    ref.invalidate(autoBackupFilesProvider);
    try {
      await ref.read(autoBackupFilesProvider.future);
    } catch (_) {
      // Provider error state is rendered in the automatic backups section.
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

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
    BackupInspectionResult? inspection;
    setState(() => _busy = true);
    try {
      inspection = await ref.read(backupServiceProvider).pickAndInspectBackup();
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
      if (confirmed != true) {
        await ref.read(backupServiceProvider).discardInspection(inspection);
        return;
      }
      await ref.read(backupServiceProvider).confirmRestoreBackup(inspection);
      ref.invalidate(todayProvider);
      ref.invalidate(calendarProvider);
      ref.invalidate(qadaProvider);
      ref.invalidate(sunnahEntriesForDateProvider(DateKeys.todayKey()));
      // Refresh in place instead of invalidating: this keeps the backup page
      // mounted so the success snackbar below is still shown.
      await ref.read(settingsProvider.notifier).refresh();
      try {
        await ref.read(autoBackupSchedulerProvider).sync();
      } catch (_) {
        // The scheduler is best-effort after a restore.
      }
      ref.invalidate(autoBackupFilesProvider);
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text(ArabicStrings.restoreSuccess)),
      );
    } catch (e, st) {
      debugPrint('Backup restore failed: $e\n$st');
      if (inspection != null) {
        try {
          await ref.read(backupServiceProvider).discardInspection(inspection);
        } catch (_) {
          // Best-effort staging cleanup.
        }
      }
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('${ArabicStrings.restoreFailed}\n$e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleAutoBackup(bool value) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(settingsProvider.notifier).setAutoBackupEnabled(value);
      ref.invalidate(autoBackupFilesProvider);
      try {
        await ref.read(permissionHealthProvider.notifier).refresh();
      } catch (_) {
        // Ignore health refresh failures.
      }
    } catch (e, st) {
      debugPrint('Toggling automatic backup failed: $e\n$st');
      _showMessage('${ArabicStrings.autoBackupFailed}\n$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _grantStoragePermission() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final granted = await ref
          .read(storageAccessServiceProvider)
          .request();
      if (!mounted) return;
      if (!granted) {
        _showMessage(ArabicStrings.autoBackupPermissionDenied);
        return;
      }
      try {
        await ref
            .read(settingsProvider.notifier)
            .setAutoBackupPermissionPromptShown(true);
      } catch (_) {
        // Prompt state is best-effort.
      }
      final result = await ref
          .read(autoBackupServiceProvider)
          .ensureDailyBackup();
      try {
        await ref.read(autoBackupSchedulerProvider).sync();
      } catch (_) {
        // Scheduler is best-effort.
      }
      await ref.read(settingsProvider.notifier).refresh();
      try {
        await ref.read(permissionHealthProvider.notifier).refresh();
      } catch (_) {
        // Ignore health refresh failures.
      }
      ref.invalidate(autoBackupFilesProvider);
      if (!mounted) return;
      switch (result.status) {
        case AutoBackupStatus.created:
          _showMessage(ArabicStrings.autoBackupCreated);
        case AutoBackupStatus.alreadyExists:
          _showMessage(ArabicStrings.autoBackupAlreadyExists);
        case AutoBackupStatus.failed:
          _showMessage(
            '${ArabicStrings.autoBackupFailed}\n${result.error ?? ''}',
          );
        case AutoBackupStatus.skippedDisabled:
        case AutoBackupStatus.permissionRequired:
        case AutoBackupStatus.notOnboarded:
          break;
      }
    } catch (e, st) {
      debugPrint('Requesting storage permission failed: $e\n$st');
      _showMessage('${ArabicStrings.autoBackupFailed}\n$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool?> _confirmOverwriteToday() {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(ArabicStrings.autoBackupNow),
        content: const Text(ArabicStrings.autoBackupOverwriteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(ArabicStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(ArabicStrings.confirm),
          ),
        ],
      ),
    );
  }

  Future<void> _backupNow() async {
    if (_busy) return;
    final service = ref.read(autoBackupServiceProvider);
    final granted = await ref.read(storageAccessServiceProvider).isGranted();
    if (!mounted) return;
    if (!granted) {
      _showMessage(ArabicStrings.autoBackupPermissionDenied);
      return;
    }

    setState(() => _busy = true);
    try {
      final todayName = '${DateKeys.todayKey()}.db';
      final existing = await service.listBackups();
      final hasToday = existing.any((file) => file.name == todayName);
      if (hasToday) {
        final confirmed = await _confirmOverwriteToday();
        if (confirmed != true || !mounted) return;
      }

      final result = await service.ensureDailyBackup(force: hasToday);
      if (!mounted) return;
      switch (result.status) {
        case AutoBackupStatus.created:
          await ref.read(settingsProvider.notifier).refresh();
          if (!mounted) return;
          _showMessage(ArabicStrings.autoBackupCreated);
        case AutoBackupStatus.alreadyExists:
          _showMessage(ArabicStrings.autoBackupAlreadyExists);
        case AutoBackupStatus.permissionRequired:
          _showMessage(ArabicStrings.autoBackupPermissionDenied);
        case AutoBackupStatus.failed:
          _showMessage(
            '${ArabicStrings.autoBackupFailed}\n${result.error ?? ''}',
          );
        case AutoBackupStatus.skippedDisabled:
        case AutoBackupStatus.notOnboarded:
          break;
      }
      try {
        await ref.read(autoBackupSchedulerProvider).sync();
      } catch (_) {
        // Scheduler is best-effort.
      }
      ref.invalidate(autoBackupFilesProvider);
    } catch (e, st) {
      debugPrint('Automatic backup now failed: $e\n$st');
      _showMessage('${ArabicStrings.autoBackupFailed}\n$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreAutoBackup(AutoBackupFile file) async {
    if (_busy) return;
    setState(() => _busy = true);
    BackupInspectionResult? inspection;
    try {
      final backupService = ref.read(backupServiceProvider);
      inspection = await ref
          .read(autoBackupServiceProvider)
          .inspectAutoBackup(file);
      if (!mounted) return;
      if (!inspection.isValid) {
        _showMessage(inspection.errorMessage ?? ArabicStrings.backupInvalid);
        return;
      }
      final confirmed = await _confirmRestore(inspection);
      if (!mounted) return;
      if (confirmed != true) {
        await backupService.discardInspection(inspection);
        return;
      }

      await backupService.confirmRestoreBackup(inspection);
      inspection = null;
      ref.invalidate(todayProvider);
      ref.invalidate(calendarProvider);
      ref.invalidate(qadaProvider);
      final now = DateTime.now();
      ref.invalidate(sunnahEntriesForDateProvider(DateKeys.todayKey(now)));
      final yesterday = DateKeys.toDateKey(
        DateKeys.normalizeDay(now).subtract(const Duration(days: 1)),
      );
      ref.invalidate(sunnahEntriesForDateProvider(yesterday));
      try {
        await ref.read(settingsProvider.notifier).refresh();
      } catch (_) {
        // Restore already succeeded; settings will refresh on next bootstrap.
      }
      try {
        await ref.read(autoBackupSchedulerProvider).sync();
      } catch (_) {
        // Scheduler is best-effort after a restore.
      }
      ref.invalidate(autoBackupFilesProvider);
      if (!mounted) return;
      _showMessage(ArabicStrings.restoreSuccess);
    } catch (e, st) {
      debugPrint('Automatic backup restore failed: $e\n$st');
      if (inspection != null) {
        try {
          await ref
              .read(backupServiceProvider)
              .discardInspection(inspection);
        } catch (_) {
          // Best-effort staging cleanup.
        }
      }
      _showMessage('${ArabicStrings.restoreFailed}\n$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAutoBackup(AutoBackupFile file) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(ArabicStrings.autoBackupDeleteTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _formatBackupDate(file.backupDate),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(ArabicStrings.autoBackupDeleteConfirm),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(ArabicStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(ArabicStrings.autoBackupDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(autoBackupServiceProvider).deleteBackup(file);
      ref.invalidate(autoBackupFilesProvider);
      _showMessage(ArabicStrings.autoBackupDeleted);
    } catch (e, st) {
      debugPrint('Deleting automatic backup failed: $e\n$st');
      _showMessage('${ArabicStrings.autoBackupFailed}\n$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showAllBackups(List<AutoBackupFile> files) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.75,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 8),
                  child: Text(
                    ArabicStrings.autoBackupListTitle,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    itemCount: files.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final file = files[index];
                      return _AutoBackupTile(
                        file: file,
                        busy: _busy,
                        onRestore: () {
                          Navigator.of(sheetContext).pop();
                          _restoreAutoBackup(file);
                        },
                        onDelete: () {
                          Navigator.of(sheetContext).pop();
                          _deleteAutoBackup(file);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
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
              label: ArabicStrings.backupSunnahs,
              value: '${inspection.totalSunnahsCompleted}',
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
    final theme = Theme.of(context);
    final filesAsync = ref.watch(autoBackupFilesProvider);
    final healthAsync = ref.watch(permissionHealthProvider);
    final health = healthAsync.value;
    final files = filesAsync.value ?? const <AutoBackupFile>[];
    final latest = files.take(5).toList(growable: false);

    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          SettingsSectionCard(
            title: ArabicStrings.autoBackupSection,
            icon: Icons.autorenew_rounded,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(ArabicStrings.autoBackupEnabled),
                subtitle: const Text(ArabicStrings.autoBackupEnabledDesc),
                value: widget.settings.autoBackupEnabled,
                onChanged: _busy ? null : _toggleAutoBackup,
              ),
              if (widget.settings.autoBackupEnabled) ...[
                const SizedBox(height: 4),
                const SettingsInfoRow(
                  label: ArabicStrings.autoBackupLocation,
                  value: ArabicStrings.autoBackupPathValue,
                ),
                const SettingsInfoRow(
                  label: ArabicStrings.autoBackupSchedule,
                  value: ArabicStrings.autoBackupScheduleValue,
                ),
                const SettingsInfoRow(
                  label: ArabicStrings.autoBackupRetention,
                  value: ArabicStrings.autoBackupRetentionValue,
                ),
                SettingsInfoRow(
                  label: ArabicStrings.autoBackupLastAt,
                  value: files.isNotEmpty
                      ? _formatBackupDate(files.first.backupDate)
                      : ArabicStrings.autoBackupNoneYet,
                ),
                if (health != null && !health.storage) ...[
                  const SizedBox(height: 12),
                  _AutoBackupWarning(
                    onGrant: _busy ? null : _grantStoragePermission,
                  ),
                ],
                if (health != null && !health.exactAlarms) ...[
                  const SizedBox(height: 10),
                  const _AutoBackupNote(
                    text: ArabicStrings.autoBackupExactAlarmTip,
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: _busy ? null : _backupNow,
                    icon: const Icon(Icons.backup_rounded),
                    label: const Text(ArabicStrings.autoBackupNow),
                  ),
                ),
              ],
              if (_busy) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 8),
              const _AutoBackupTip(
                text: ArabicStrings.autoBackupNotEncryptedTip,
              ),
              const _AutoBackupTip(
                text: ArabicStrings.autoBackupSurvivesUninstallTip,
              ),
              const _AutoBackupTip(
                text: ArabicStrings.autoBackupDontDeleteFolderTip,
              ),
              const _AutoBackupTip(
                text: ArabicStrings.autoBackupExtraExportTip,
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingsSectionCard(
            title: ArabicStrings.autoBackupListTitle,
            icon: Icons.history_rounded,
            children: [
              if (filesAsync.isLoading && !filesAsync.hasValue)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (filesAsync.hasError && !filesAsync.hasValue)
                Text(
                  filesAsync.error.toString(),
                  style: TextStyle(color: theme.colorScheme.error),
                )
              else if (files.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    ArabicStrings.autoBackupEmpty,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else ...[
                for (var index = 0; index < latest.length; index++) ...[
                  if (index > 0) const Divider(height: 1),
                  _AutoBackupTile(
                    file: latest[index],
                    busy: _busy,
                    onRestore: () => _restoreAutoBackup(latest[index]),
                    onDelete: () => _deleteAutoBackup(latest[index]),
                  ),
                ],
                if (files.length > latest.length) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => _showAllBackups(files),
                      child: Text(
                        ArabicStrings.autoBackupShowAll.replaceFirst(
                          '%s',
                          files.length.toString(),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
          const SizedBox(height: 16),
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

class _AutoBackupWarning extends StatelessWidget {
  const _AutoBackupWarning({required this.onGrant});

  final VoidCallback? onGrant;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.folder_off_rounded,
                color: colors.onErrorContainer,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ArabicStrings.autoBackupPermissionNeeded,
                  style: TextStyle(
                    color: colors.onErrorContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: onGrant,
              icon: const Icon(Icons.folder_shared_rounded),
              label: const Text(ArabicStrings.autoBackupGrantPermission),
            ),
          ),
        ],
      ),
    );
  }
}

class _AutoBackupNote extends StatelessWidget {
  const _AutoBackupNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: colors.onSurfaceVariant, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _AutoBackupTip extends StatelessWidget {
  const _AutoBackupTip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.lightbulb_outline_rounded,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AutoBackupTile extends StatelessWidget {
  const _AutoBackupTile({
    required this.file,
    required this.busy,
    required this.onRestore,
    required this.onDelete,
  });

  final AutoBackupFile file;
  final bool busy;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.archive_outlined, color: colors.primary),
      title: Text(
        _formatBackupDate(file.backupDate),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(_formatFileSize(file.sizeBytes)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            onPressed: busy ? null : onRestore,
            child: const Text(ArabicStrings.autoBackupRestore),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: busy ? null : onDelete,
            tooltip: ArabicStrings.autoBackupDelete,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
    );
  }
}

String _formatBackupDate(DateTime date) =>
    DateFormat('yyyy/MM/dd', 'ar').format(date);

String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) {
    return '${kb.toStringAsFixed(kb >= 100 ? 0 : 1)} KB';
  }
  final mb = kb / 1024;
  return '${mb.toStringAsFixed(mb >= 100 ? 0 : 1)} MB';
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
