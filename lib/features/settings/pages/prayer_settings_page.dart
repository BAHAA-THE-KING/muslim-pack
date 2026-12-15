import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/arabic_strings.dart';
import '../../../domain/models/app_settings.dart';
import '../../../domain/models/enums.dart';
import '../../../providers/app_providers.dart';
import '../widgets/settings_shared.dart';

class PrayerSettingsPage extends ConsumerStatefulWidget {
  const PrayerSettingsPage({super.key, required this.settings});

  final AppSettings settings;

  @override
  ConsumerState<PrayerSettingsPage> createState() => _PrayerSettingsPageState();
}

class _PrayerSettingsPageState extends ConsumerState<PrayerSettingsPage> {
  Future<void> _editLocation() async {
    final settings = widget.settings;
    final result = await showDialog<_LocationInput>(
      context: context,
      builder: (context) => _LocationDialog(
        name: settings.locationName,
        latitude: settings.latitude,
        longitude: settings.longitude,
      ),
    );
    if (result == null || !mounted) return;

    await ref
        .read(settingsProvider.notifier)
        .setLocation(
          name: result.name,
          latitude: result.latitude,
          longitude: result.longitude,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text(ArabicStrings.settingsSaved)));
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
              _PrayerSection(
                settings: widget.settings,
                onEditLocation: _editLocation,
                onPickAudio: _pickAudioFile,
                onResetAudio: () =>
                    ref.read(settingsProvider.notifier).setCustomAudio(''),
              ),
            ],
          ),
        ],
      ),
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
            for (final entry in settingsCalculationMethods.entries)
              DropdownMenuItem(
                value: entry.key,
                child: SettingsDropdownLabel(entry.value),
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
              child: SettingsDropdownLabel('10 دقائق'),
            ),
            DropdownMenuItem(
              value: 15,
              child: SettingsDropdownLabel('15 دقيقة'),
            ),
            DropdownMenuItem(
              value: 20,
              child: SettingsDropdownLabel('20 دقيقة'),
            ),
            DropdownMenuItem(
              value: 30,
              child: SettingsDropdownLabel('30 دقيقة'),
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
              child: SettingsDropdownLabel(ArabicStrings.disabled),
            ),
            DropdownMenuItem(value: 5, child: SettingsDropdownLabel('5 دقائق')),
            DropdownMenuItem(
              value: 10,
              child: SettingsDropdownLabel('10 دقائق'),
            ),
            DropdownMenuItem(
              value: 15,
              child: SettingsDropdownLabel('15 دقيقة'),
            ),
            DropdownMenuItem(
              value: 20,
              child: SettingsDropdownLabel('20 دقيقة'),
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
              child: SettingsDropdownLabel(ArabicStrings.fajrCutoffSunrise),
            ),
            DropdownMenuItem(
              value: FajrCutoffMode.dhuhr,
              child: SettingsDropdownLabel(ArabicStrings.fajrCutoffDhuhr),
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
              child: SettingsDropdownLabel(ArabicStrings.ishaCutoffMidnight),
            ),
            DropdownMenuItem(
              value: IshaNagCutoffMode.fajr,
              child: SettingsDropdownLabel(ArabicStrings.ishaCutoffFajr),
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
              child: SettingsDropdownLabel(ArabicStrings.unlimited),
            ),
            DropdownMenuItem(value: 3, child: SettingsDropdownLabel('3 مرات')),
            DropdownMenuItem(value: 5, child: SettingsDropdownLabel('5 مرات')),
            DropdownMenuItem(value: 8, child: SettingsDropdownLabel('8 مرات')),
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
                    child: SettingsDropdownLabel(option.nameAr),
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
    _latitude = TextEditingController(text: widget.latitude.toStringAsFixed(4));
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
    Navigator.of(
      context,
    ).pop(_LocationInput(name: name, latitude: latitude, longitude: longitude));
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
        FilledButton(onPressed: _save, child: const Text(ArabicStrings.save)),
      ],
    );
  }
}
