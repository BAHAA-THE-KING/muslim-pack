import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/arabic_strings.dart';
import '../../../core/theme/theme_presets.dart';
import '../../../domain/models/app_settings.dart';
import '../../../providers/app_providers.dart';
import '../../today/hero_scene/day_cycle_view.dart';
import '../../today/hero_scene/hero_scene_background.dart';
import '../widgets/settings_shared.dart';

class AppearanceSettingsPage extends ConsumerWidget {
  const AppearanceSettingsPage({super.key, required this.settings});

  final AppSettings settings;

  Future<void> _openColorDialog(
    BuildContext context,
    WidgetRef ref,
    Color initial,
  ) async {
    var hsv = HSVColor.fromColor(initial);
    final selected = await showDialog<Color>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final preview = hsv.toColor();
          final labelColor = preview.computeLuminance() > 0.55
              ? Colors.black
              : Colors.white;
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
                  SettingsHsvSlider(
                    label: 'تدرّج اللون',
                    value: hsv.hue,
                    max: 360,
                    onChanged: (value) =>
                        setDialogState(() => hsv = hsv.withHue(value)),
                  ),
                  SettingsHsvSlider(
                    label: 'التشبّع',
                    value: hsv.saturation,
                    max: 1,
                    onChanged: (value) =>
                        setDialogState(() => hsv = hsv.withSaturation(value)),
                  ),
                  SettingsHsvSlider(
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
    if (selected == null || !context.mounted) return;
    await ref
        .read(settingsProvider.notifier)
        .setThemePreset(
          ThemePresets.customId,
          ThemePresets.colorToHex(selected),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () => ref.read(settingsProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          SettingsSectionCard(
            children: [
              _ThemeSection(settings: settings),
              const Divider(height: 28),
              _AppearanceSection(
                settings: settings,
                onCustomColor: () => _openColorDialog(
                  context,
                  ref,
                  ThemePresets.hexToColor(settings.themeSeedHex),
                ),
              ),
              const Divider(height: 28),
              _HeroSceneSection(animated: settings.heroSceneAnimated),
              const Divider(height: 28),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(ArabicStrings.calendarTierToggle),
                value: settings.calendarTierStylesEnabled,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setCalendarTierStylesEnabled(value),
              ),
              const Divider(height: 1),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(ArabicStrings.shamiMonthNamesToggle),
                subtitle: const Text(ArabicStrings.shamiMonthNamesDesc),
                value: settings.useShamiMonthNames,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .setUseShamiMonthNames(value),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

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
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w800),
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
              ButtonSegment(
                value: 'light',
                label: Text(ArabicStrings.themeLight),
              ),
              ButtonSegment(
                value: 'dark',
                label: Text(ArabicStrings.themeDark),
              ),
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
              SettingsPresetSwatch(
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
            SettingsPresetSwatch(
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

class _HeroSceneSection extends StatelessWidget {
  const _HeroSceneSection({required this.animated});

  final bool animated;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = dayCycleProgress();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ArabicStrings.heroSceneSection,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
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
          height: 180,
          child: HeroSceneBackground(
            progress: progress,
            animated: animated,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: Text(
                  ArabicStrings.heroScenePreview,
                  style: TextStyle(
                    color: dayCycleForeground(progress),
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    shadows: dayCycleTextShadows,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
