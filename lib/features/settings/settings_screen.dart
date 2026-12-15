import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/constants/arabic_strings.dart';
import '../../core/theme/theme_presets.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/backup_models.dart';
import '../../domain/models/day_timespan.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/hero_scene_style.dart';
import '../../domain/models/sunnah_models.dart';
import '../../providers/app_providers.dart';
import '../../services/permission_health_service.dart';
import '../today/hero_scene/hero_scene_background.dart';

/// Arabic labels for the adhan calculation methods.
const Map<String, String> _calculationMethods = {
  'umm_al_qura': 'أم القرى',
  'muslim_world_league': 'رابطة العالم الإسلامي',
  'egyptian': 'الهيئة المصرية',
  'karachi': 'كراتشي',
  'dubai': 'دبي',
  'qatar': 'قطر',
  'kuwait': 'الكويت',
  'turkey': 'تركيا',
  'north_america': 'أمريكا الشمالية',
  'singapore': 'سنغافورة',
};

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  PermissionHealth? _health;
  bool _healthLoading = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshHealth());
  }

  Future<void> _refreshHealth() async {
    if (!mounted) return;
    setState(() => _healthLoading = true);
    try {
      final health = await ref.read(permissionHealthServiceProvider).check();
      if (!mounted) return;
      setState(() => _health = health);
    } finally {
      if (mounted) setState(() => _healthLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(settingsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ErrorView(
        message: error.toString(),
        onRetry: () => ref.invalidate(settingsProvider),
      ),
      data: (settings) => RefreshIndicator(
        onRefresh: () async {
          await ref.read(settingsProvider.notifier).refresh();
          await _refreshHealth();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            _SectionCard(
              title: ArabicStrings.settingsTitle,
              icon: Icons.tune_rounded,
              children: [
                _ThemeSection(settings: settings),
                const Divider(height: 28),
                _AppearanceSection(
                  settings: settings,
                  onCustomColor: () => _openColorDialog(
                    ThemePresets.hexToColor(settings.themeSeedHex),
                  ),
                ),
                const Divider(height: 28),
                _HeroSceneSection(settings: settings),
                const Divider(height: 28),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(ArabicStrings.calendarTierToggle),
                  value: settings.calendarTierStylesEnabled,
                  onChanged: (value) => ref
                      .read(settingsProvider.notifier)
                      .setCalendarTierStylesEnabled(value),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SectionCard(
              title: ArabicStrings.backupCard,
              icon: Icons.backup_rounded,
              children: [
                _BackupSection(
                  settings: settings,
                  busy: _busy,
                  onSave: () => _export(share: false),
                  onShare: () => _export(share: true),
                  onImport: _importBackup,
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SectionCard(
              title: ArabicStrings.prayerSettingsCard,
              icon: Icons.mosque_rounded,
              children: [
                _PrayerSection(
                  settings: settings,
                  onEditLocation: () => _editLocation(settings),
                  onPickAudio: _pickAudioFile,
                  onResetAudio: () => ref
                      .read(settingsProvider.notifier)
                      .setCustomAudio(''),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SectionCard(
              title: ArabicStrings.sunnahCard,
              icon: Icons.auto_awesome_rounded,
              children: [_SunnahSettingsSection(settings: settings)],
            ),
            const SizedBox(height: 14),
            _SectionCard(
              title: ArabicStrings.healthCard,
              icon: Icons.health_and_safety_rounded,
              children: [
                _HealthSection(
                  health: _health,
                  loading: _healthLoading,
                  onRefresh: _refreshHealth,
                  onRequestAll: _requestAllPermissions,
                  onRequest: _requestPermission,
                  onOpenSettings: () =>
                      ref.read(permissionHealthServiceProvider).openAppSettingsPage(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Theme
  // -------------------------------------------------------------------------

  Future<void> _openColorDialog(Color initial) async {
    var hsv = HSVColor.fromColor(initial);
    final selected = await showDialog<Color>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final preview = hsv.toColor();
          final labelColor =
              preview.computeLuminance() > 0.55 ? Colors.black : Colors.white;
          return AlertDialog(
            title: const Text(ArabicStrings.customColor),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    height: 58,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: preview,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      ThemePresets.colorToHex(preview),
                      style: TextStyle(
                        color: labelColor,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _HsvSlider(
                    label: 'تدرّج اللون',
                    value: hsv.hue,
                    max: 360,
                    onChanged: (value) =>
                        setDialogState(() => hsv = hsv.withHue(value)),
                  ),
                  _HsvSlider(
                    label: 'التشبّع',
                    value: hsv.saturation,
                    max: 1,
                    onChanged: (value) =>
                        setDialogState(() => hsv = hsv.withSaturation(value)),
                  ),
                  _HsvSlider(
                    label: 'السطوع',
                    value: hsv.value,
                    max: 1,
                    onChanged: (value) =>
                        setDialogState(() => hsv = hsv.withValue(value)),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(ArabicStrings.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(preview),
                child: const Text(ArabicStrings.save),
              ),
            ],
          );
        },
      ),
    );
    if (selected == null) return;
    await ref
        .read(settingsProvider.notifier)
        .setThemePreset(ThemePresets.customId, ThemePresets.colorToHex(selected));
  }

  // -------------------------------------------------------------------------
  // Backup
  // -------------------------------------------------------------------------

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
      await ref
          .read(backupServiceProvider)
          .confirmRestoreBackup(inspection);
      ref.invalidate(settingsProvider);
      ref.invalidate(todayProvider);
      ref.invalidate(calendarProvider);
      ref.invalidate(qadaProvider);
      await ref.read(settingsProvider.future);
      await _refreshHealth();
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
            _InfoRow(
              label: ArabicStrings.backupDaysTracked,
              value: '${inspection.daysTracked}',
            ),
            _InfoRow(
              label: ArabicStrings.backupDonePrayers,
              value: '${inspection.totalDonePrayers}',
            ),
            _InfoRow(
              label: ArabicStrings.backupRemainingDebt,
              value: '${inspection.totalRemainingDebt}',
            ),
            _InfoRow(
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

  // -------------------------------------------------------------------------
  // Prayer settings
  // -------------------------------------------------------------------------

  Future<void> _editLocation(AppSettings settings) async {
    final result = await showDialog<_LocationInput>(
      context: context,
      builder: (context) => _LocationDialog(
        name: settings.locationName,
        latitude: settings.latitude,
        longitude: settings.longitude,
      ),
    );
    if (result == null || !mounted) return;

    await ref.read(settingsProvider.notifier).setLocation(
      name: result.name,
      latitude: result.latitude,
      longitude: result.longitude,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(ArabicStrings.settingsSaved)),
    );
  }

  Future<void> _pickAudioFile() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: ArabicStrings.chooseAudioFile,
        type: FileType.any,
      );
      if (picked == null) return;
      final extension = p.extension(picked.name);
      final documents = await getApplicationDocumentsDirectory();
      final audioDir = Directory(p.join(documents.path, 'audio'));
      if (!await audioDir.exists()) {
        await audioDir.create(recursive: true);
      }
      final fileName = 'custom_alarm${extension.isEmpty ? '.mp3' : extension}';
      final target = File(p.join(audioDir.path, fileName));
      await target.writeAsBytes(await picked.readAsBytes(), flush: true);
      await ref
          .read(settingsProvider.notifier)
          .setCustomAudio('audio/$fileName');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text(ArabicStrings.customAudioSelected)),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text(ArabicStrings.audioSelectionFailed)),
      );
    }
  }

  // -------------------------------------------------------------------------
  // Permissions
  // -------------------------------------------------------------------------

  Future<void> _requestPermission(String kind) async {
    final service = ref.read(permissionHealthServiceProvider);
    switch (kind) {
      case 'notifications':
        await service.requestNotifications();
      case 'exact':
        await service.requestExactAlarms();
      case 'battery':
        await service.requestBatteryUnrestricted();
      case 'fullscreen':
        await service.requestNotifications();
      case 'location':
        await service.requestLocation();
    }
    await _refreshHealth();
  }

  Future<void> _requestAllPermissions() async {
    setState(() => _healthLoading = true);
    try {
      final health = await ref
          .read(permissionHealthServiceProvider)
          .requestAll();
      if (!mounted) return;
      setState(() => _health = health);
    } finally {
      if (mounted) setState(() => _healthLoading = false);
    }
  }
}

// ---------------------------------------------------------------------------
// Sections
// ---------------------------------------------------------------------------

class _ThemeSection extends ConsumerWidget {
  const _ThemeSection({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ArabicStrings.themeMode,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'system',
                label: Text(ArabicStrings.themeSystem),
              ),
              ButtonSegment(value: 'light', label: Text(ArabicStrings.themeLight)),
              ButtonSegment(value: 'dark', label: Text(ArabicStrings.themeDark)),
            ],
            selected: {settings.themeMode},
            showSelectedIcon: false,
            onSelectionChanged: (value) =>
                ref.read(settingsProvider.notifier).setThemeMode(value.first),
          ),
        ),
      ],
    );
  }
}

class _AppearanceSection extends ConsumerWidget {
  const _AppearanceSection({
    required this.settings,
    required this.onCustomColor,
  });

  final AppSettings settings;
  final Future<void> Function() onCustomColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isCustom = settings.themePresetId == ThemePresets.customId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ArabicStrings.colorPresets,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            for (final preset in ThemePresets.all)
              _PresetSwatch(
                color: preset.seedColor,
                tooltip: preset.nameAr,
                selected: settings.themePresetId == preset.id,
                onTap: () => ref
                    .read(settingsProvider.notifier)
                    .setThemePreset(
                      preset.id,
                      ThemePresets.colorToHex(preset.seedColor),
                    ),
              ),
            _PresetSwatch(
              color: settings.seedColor,
              tooltip: ArabicStrings.customColor,
              selected: isCustom,
              isCustom: true,
              onTap: onCustomColor,
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: onCustomColor,
            icon: const Icon(Icons.palette_outlined),
            label: const Text(ArabicStrings.customColor),
          ),
        ),
      ],
    );
  }
}

class _HeroSceneSection extends ConsumerStatefulWidget {
  const _HeroSceneSection({required this.settings});

  final AppSettings settings;

  @override
  ConsumerState<_HeroSceneSection> createState() => _HeroSceneSectionState();
}

class _HeroSceneSectionState extends ConsumerState<_HeroSceneSection> {
  DayTimespan _preview = DayTimespan.preDawn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = widget.settings;
    final notifier = ref.read(settingsProvider.notifier);
    final isMinimal = settings.heroSceneStyle == HeroSceneStyle.minimalGradient;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ArabicStrings.heroSceneSection,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<HeroSceneStyle>(
            segments: [
              for (final style in HeroSceneStyle.values)
                ButtonSegment(value: style, label: Text(style.labelAr)),
            ],
            selected: {settings.heroSceneStyle},
            showSelectedIcon: false,
            onSelectionChanged: (value) =>
                notifier.setHeroSceneStyle(value.first),
          ),
        ),
        const SizedBox(height: 4),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(ArabicStrings.heroSceneAnimatedLabel),
          value: settings.heroSceneAnimated && !isMinimal,
          onChanged: isMinimal
              ? null
              : (value) => notifier.setHeroSceneAnimated(value),
        ),
        const SizedBox(height: 6),
        Text(
          ArabicStrings.heroScenePreview,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 110,
          child: HeroSceneBackground(
            timespan: _preview,
            progress: 0.5,
            style: settings.heroSceneStyle,
            animated: settings.heroSceneAnimated && !isMinimal,
            borderRadius: BorderRadius.circular(16),
            child: Center(
              child: Text(
                _preview.labelAr,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: DayTimespan.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, index) {
              final span = DayTimespan.values[index];
              return ChoiceChip(
                label: Text(span.labelAr),
                selected: _preview == span,
                onSelected: (_) => setState(() => _preview = span),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SunnahSettingsSection extends ConsumerWidget {
  const _SunnahSettingsSection({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notifier = ref.read(settingsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ArabicStrings.sunnahSubtitleNote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(ArabicStrings.sunnahEnableTracking),
          value: settings.sunnahEnabled,
          onChanged: notifier.setSunnahEnabled,
        ),
        if (settings.sunnahEnabled) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(ArabicStrings.sunnahShowNonConfirmed),
            subtitle: const Text(ArabicStrings.sunnahShowNonConfirmedDesc),
            value: settings.sunnahShowNonConfirmed,
            onChanged: notifier.setSunnahShowNonConfirmed,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(ArabicStrings.sunnahShowDailyCard),
            subtitle: const Text(ArabicStrings.sunnahShowDailyCardDesc),
            value: settings.sunnahShowDailyNawafilCard,
            onChanged: notifier.setSunnahShowDailyNawafilCard,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(ArabicStrings.sunnahShowWitrAfterIsha),
            value: settings.sunnahShowWitrAfterIsha,
            onChanged: notifier.setSunnahShowWitrAfterIsha,
          ),
          const SizedBox(height: 4),
          Theme(
            data: theme.copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 6),
              leading: Icon(
                Icons.tune_rounded,
                color: theme.colorScheme.primary,
              ),
              title: Text(
                ArabicStrings.sunnahCustomize,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              children: [
                for (final category in [
                  SunnahCategory.rawatibConfirmed,
                  SunnahCategory.rawatibNonConfirmed,
                  SunnahCategory.dailyNawafil,
                ]) ...[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 2),
                      child: Text(
                        category.nameAr,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  for (final type in SunnahCatalog.byCategory(category))
                    _SunnahSettingRow(
                      type: type,
                      settings: settings,
                      notifier: notifier,
                    ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SunnahSettingRow extends StatelessWidget {
  const _SunnahSettingRow({
    required this.type,
    required this.settings,
    required this.notifier,
  });

  final SunnahType type;
  final AppSettings settings;
  final SettingsNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = !settings.sunnahDisabledKeys.contains(type.dbKey);
    final rakahs =
        settings.sunnahDefaultRakahs[type.dbKey] ?? type.defaultRakahs;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              type.nameAr,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (type.isFlexible && enabled)
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: rakahs - type.rakahStep >= type.minRakahs
                  ? () => notifier.setSunnahDefaultRakahs(
                      type,
                      rakahs - type.rakahStep,
                    )
                  : null,
              icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
            ),
          if (type.isFlexible && enabled)
            SizedBox(
              width: 26,
              child: Text(
                '$rakahs',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          if (type.isFlexible && enabled)
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: rakahs + type.rakahStep <= type.maxRakahs
                  ? () => notifier.setSunnahDefaultRakahs(
                      type,
                      rakahs + type.rakahStep,
                    )
                  : null,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
            ),
          Switch(
            value: enabled,
            onChanged: (value) => notifier.setSunnahEnabledKey(type, value),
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

class _PrayerSection extends ConsumerWidget {
  const _PrayerSection({
    required this.settings,
    required this.onEditLocation,
    required this.onPickAudio,
    required this.onResetAudio,
  });

  final AppSettings settings;
  final Future<void> Function() onEditLocation;
  final Future<void> Function() onPickAudio;
  final VoidCallback onResetAudio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notifier = ref.read(settingsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.place_rounded),
          title: Text(
            settings.locationName,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            '${settings.latitude.toStringAsFixed(4)}, '
            '${settings.longitude.toStringAsFixed(4)}',
          ),
          trailing: IconButton(
            tooltip: ArabicStrings.editLocation,
            onPressed: onEditLocation,
            icon: const Icon(Icons.edit_rounded),
          ),
        ),
        const SizedBox(height: 4),
        DropdownButtonFormField<String>(
          initialValue: settings.calculationMethod,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: ArabicStrings.calculationMethod,
            prefixIcon: Icon(Icons.calculate_outlined),
          ),
          items: [
            for (final entry in _calculationMethods.entries)
              DropdownMenuItem(
                value: entry.key,
                child: _DropdownLabel(entry.value),
              ),
          ],
          onChanged: (value) {
            if (value != null) notifier.setCalculationMethod(value);
          },
        ),
        const SizedBox(height: 12),
        Text(
          ArabicStrings.madhab,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          ArabicStrings.madhabHint,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(
              value: 'shafi',
              label: Text(ArabicStrings.madhabShafi),
            ),
            ButtonSegment(
              value: 'hanafi',
              label: Text(ArabicStrings.madhabHanafi),
            ),
          ],
          selected: {settings.madhab},
          showSelectedIcon: false,
          onSelectionChanged: (value) => notifier.setMadhab(value.first),
        ),
        const Divider(height: 28),
        Text(
          ArabicStrings.perPrayerOffsets,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        for (final prayer in PrayerType.values)
          _OffsetRow(
            prayer: prayer,
            value: settings.prayerAdjustments[prayer] ?? 0,
            onChanged: (value) => notifier.setAdjustment(prayer, value),
          ),
        const Divider(height: 28),
        DropdownButtonFormField<int>(
          initialValue: settings.repeatIntervalMinutes,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: ArabicStrings.repeatInterval,
            prefixIcon: Icon(Icons.repeat_rounded),
          ),
          items: const [
            DropdownMenuItem(
              value: 10,
              child: _DropdownLabel('10 دقائق'),
            ),
            DropdownMenuItem(
              value: 15,
              child: _DropdownLabel('15 دقيقة'),
            ),
            DropdownMenuItem(
              value: 20,
              child: _DropdownLabel('20 دقيقة'),
            ),
            DropdownMenuItem(
              value: 30,
              child: _DropdownLabel('30 دقيقة'),
            ),
          ],
          onChanged: (value) {
            if (value != null) notifier.setRepeatInterval(value);
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: settings.preReminderMinutes,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: ArabicStrings.preReminder,
            prefixIcon: Icon(Icons.notifications_active_outlined),
          ),
          items: const [
            DropdownMenuItem(
              value: 0,
              child: _DropdownLabel(ArabicStrings.disabled),
            ),
            DropdownMenuItem(
              value: 5,
              child: _DropdownLabel('5 دقائق'),
            ),
            DropdownMenuItem(
              value: 10,
              child: _DropdownLabel('10 دقائق'),
            ),
            DropdownMenuItem(
              value: 15,
              child: _DropdownLabel('15 دقيقة'),
            ),
            DropdownMenuItem(
              value: 20,
              child: _DropdownLabel('20 دقيقة'),
            ),
          ],
          onChanged: (value) {
            if (value != null) notifier.setPreReminder(value);
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<FajrCutoffMode>(
          initialValue: settings.fajrCutoffMode,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: ArabicStrings.fajrCutoff,
            prefixIcon: Icon(Icons.wb_twilight_rounded),
          ),
          items: const [
            DropdownMenuItem(
              value: FajrCutoffMode.sunrise,
              child: _DropdownLabel(ArabicStrings.fajrCutoffSunrise),
            ),
            DropdownMenuItem(
              value: FajrCutoffMode.dhuhr,
              child: _DropdownLabel(ArabicStrings.fajrCutoffDhuhr),
            ),
          ],
          onChanged: (value) {
            if (value != null) notifier.setFajrCutoff(value);
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<IshaNagCutoffMode>(
          initialValue: settings.ishaNagCutoffMode,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: ArabicStrings.ishaCutoff,
            helperText: ArabicStrings.ishaCutoffMidnightHint,
            prefixIcon: Icon(Icons.nightlight_round),
          ),
          items: const [
            DropdownMenuItem(
              value: IshaNagCutoffMode.islamicMidnight,
              child: _DropdownLabel(ArabicStrings.ishaCutoffMidnight),
            ),
            DropdownMenuItem(
              value: IshaNagCutoffMode.fajr,
              child: _DropdownLabel(ArabicStrings.ishaCutoffFajr),
            ),
          ],
          onChanged: (value) {
            if (value != null) notifier.setIshaNagCutoff(value);
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: settings.maxRepeatsPerPrayer,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: ArabicStrings.maxRepeats,
            prefixIcon: Icon(Icons.filter_9_plus_rounded),
          ),
          items: const [
            DropdownMenuItem(
              value: 0,
              child: _DropdownLabel(ArabicStrings.unlimited),
            ),
            DropdownMenuItem(
              value: 3,
              child: _DropdownLabel('3 مرات'),
            ),
            DropdownMenuItem(
              value: 5,
              child: _DropdownLabel('5 مرات'),
            ),
            DropdownMenuItem(
              value: 8,
              child: _DropdownLabel('8 مرات'),
            ),
          ],
          onChanged: (value) {
            if (value != null) notifier.setMaxRepeats(value);
          },
        ),
        const Divider(height: 28),
        Text(
          ArabicStrings.alertModes,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        for (final prayer in PrayerType.values)
          _AlertModeRow(
            prayer: prayer,
            mode:
                settings.prayerAlertModes[prayer] ??
                PrayerAlertMode.notification,
            onChanged: (mode) => notifier.setAlertMode(prayer, mode),
          ),
        const Divider(height: 28),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(ArabicStrings.strictAlarmClock),
          subtitle: const Text(ArabicStrings.strictAlarmClockDesc),
          value: settings.strictAlarmClockNotifications,
          onChanged: (value) => notifier.setStrictAlarmClock(value),
        ),
        const Divider(height: 28),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.music_note_rounded),
          title: const Text(ArabicStrings.alarmAudio),
          subtitle: Text(
            settings.customAlarmAudioPath.isEmpty
                ? ArabicStrings.defaultSystemSound
                : settings.customAlarmAudioPath.split('/').last,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: onPickAudio,
                child: const Text(ArabicStrings.chooseAudioFile),
              ),
              if (settings.customAlarmAudioPath.isNotEmpty)
                IconButton(
                  tooltip: ArabicStrings.disabled,
                  onPressed: onResetAudio,
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
        ),
        const Divider(height: 28),
        Text(
          ArabicStrings.hijriOffset,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Slider(
                value: settings.hijriOffsetDays.toDouble(),
                min: -2,
                max: 2,
                divisions: 4,
                label: settings.hijriOffsetDays >= 0
                    ? '+${settings.hijriOffsetDays}'
                    : '${settings.hijriOffsetDays}',
                onChanged: (value) => notifier.setHijriOffset(value.round()),
              ),
            ),
            SizedBox(
              width: 40,
              child: Text(
                settings.hijriOffsetDays >= 0
                    ? '+${settings.hijriOffsetDays}'
                    : '${settings.hijriOffsetDays}',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _HealthSection extends StatelessWidget {
  const _HealthSection({
    required this.health,
    required this.loading,
    required this.onRefresh,
    required this.onRequestAll,
    required this.onRequest,
    required this.onOpenSettings,
  });

  final PermissionHealth? health;
  final bool loading;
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

// ---------------------------------------------------------------------------
// Small widgets
// ---------------------------------------------------------------------------

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _PresetSwatch extends StatelessWidget {
  const _PresetSwatch({
    required this.color,
    required this.tooltip,
    required this.selected,
    required this.onTap,
    this.isCustom = false,
  });

  final Color color;
  final String tooltip;
  final bool selected;
  final Future<void> Function() onTap;
  final bool isCustom;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(40),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 48,
          height: 48,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected
                  ? Theme.of(context).colorScheme.onSurface
                  : Colors.transparent,
              width: 3,
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.45),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: selected
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                : isCustom
                ? const Icon(Icons.palette_rounded, color: Colors.white, size: 20)
                : null,
          ),
        ),
      ),
    );
  }
}

class _OffsetRow extends StatelessWidget {
  const _OffsetRow({
    required this.prayer,
    required this.value,
    required this.onChanged,
  });

  final PrayerType prayer;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(
              prayer.nameAr,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: value > -30 ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                value == 0 ? '0' : (value > 0 ? '+$value' : '$value'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: value < 30 ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
          SizedBox(
            width: 34,
            child: Text(
              ArabicStrings.minuteShort,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps long Arabic dropdown labels inside their allotted width.
class _DropdownLabel extends StatelessWidget {
  const _DropdownLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _AlertModeRow extends StatelessWidget {
  const _AlertModeRow({
    required this.prayer,
    required this.mode,
    required this.onChanged,
  });

  final PrayerType prayer;
  final PrayerAlertMode mode;
  final ValueChanged<PrayerAlertMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final icon = switch (mode) {
      PrayerAlertMode.notification => Icons.notifications_active_outlined,
      PrayerAlertMode.fullscreenAlarm => Icons.alarm_rounded,
      PrayerAlertMode.silent => Icons.notifications_off_outlined,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 8),
          SizedBox(
            width: 64,
            child: Text(
              prayer.nameAr,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            child: DropdownButtonFormField<PrayerAlertMode>(
              initialValue: mode,
              isExpanded: true,
              isDense: true,
              decoration: const InputDecoration(isDense: true),
              items: [
                for (final option in PrayerAlertMode.values)
                  DropdownMenuItem(
                    value: option,
                    child: _DropdownLabel(option.nameAr),
                  ),
              ],
              onChanged: (value) {
                if (value != null) onChanged(value);
              },
            ),
          ),
        ],
      ),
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
              granted ? ArabicStrings.healthGranted : ArabicStrings.healthMissing,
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _HsvSlider extends StatelessWidget {
  const _HsvSlider({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        Slider(
          value: value.clamp(0, max).toDouble(),
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 44),
            const SizedBox(height: 12),
            const Text(ArabicStrings.errorGeneric, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
              child: const Text(ArabicStrings.retry),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationInput {
  const _LocationInput({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final double latitude;
  final double longitude;
}

class _LocationDialog extends StatefulWidget {
  const _LocationDialog({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final double latitude;
  final double longitude;

  @override
  State<_LocationDialog> createState() => _LocationDialogState();
}

class _LocationDialogState extends State<_LocationDialog> {
  late final TextEditingController _name;
  late final TextEditingController _latitude;
  late final TextEditingController _longitude;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.name);
    _latitude = TextEditingController(
      text: widget.latitude.toStringAsFixed(4),
    );
    _longitude = TextEditingController(
      text: widget.longitude.toStringAsFixed(4),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final latitude = double.tryParse(_latitude.text.trim());
    final longitude = double.tryParse(_longitude.text.trim());
    if (name.isEmpty ||
        latitude == null ||
        longitude == null ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      setState(() => _error = ArabicStrings.invalidCoordinates);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(
      _LocationInput(name: name, latitude: latitude, longitude: longitude),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(ArabicStrings.editLocation),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: ArabicStrings.locationName,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _latitude,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                labelText: ArabicStrings.latitude,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _longitude,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(
                labelText: ArabicStrings.longitude,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(ArabicStrings.cancel),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text(ArabicStrings.save),
        ),
      ],
    );
  }
}
