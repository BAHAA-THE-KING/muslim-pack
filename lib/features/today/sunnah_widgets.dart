import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/arabic_strings.dart';
import '../../core/utils/date_keys.dart';
import '../../domain/models/sunnah_models.dart';
import '../../providers/app_providers.dart';

/// A single interactive Sunnah chip used on the Today timeline, the Nawafil
/// card, and the Calendar day-detail sheet.
class SunnahChip extends ConsumerWidget {
  const SunnahChip({
    super.key,
    required this.sunnah,
    required this.entry,
    required this.isFriday,
    required this.defaultRakahs,
    this.dateKey,
    this.activeNow = false,
    this.onToggle,
    this.onSetRakahs,
  });

  final SunnahType sunnah;
  final DailySunnahEntry? entry;
  final bool isFriday;
  final int defaultRakahs;
  final String? dateKey;
  final bool activeNow;

  /// Optional overrides so the Calendar day sheet can mutate that day's record
  /// instead of always acting on today.
  final Future<void> Function()? onToggle;
  final Future<void> Function(int rakahs)? onSetRakahs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final done = entry != null;
    final label = done
        ? '${sunnah.nameFor(isFriday: isFriday)} (${entry!.rakahs})'
        : sunnah.nameFor(isFriday: isFriday);

    final chip = FilterChip(
      selected: done,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      avatar: activeNow
          ? Icon(
              Icons.circle,
              size: 8,
              color: theme.colorScheme.primary,
            )
          : null,
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: done ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      onSelected: (_) {
        HapticFeedback.selectionClick();
        final override = onToggle;
        if (override != null) {
          override();
          return;
        }
        ref
            .read(todayProvider.notifier)
            .toggleSunnah(sunnah, dateKey: dateKey);
      },
    );

    if (!sunnah.isFlexible) return chip;
    return GestureDetector(
      onLongPress: () => _editRakahs(context, ref),
      child: chip,
    );
  }

  Future<void> _editRakahs(BuildContext context, WidgetRef ref) async {
    final picked = await showRakahStepperSheet(
      context,
      title: '${sunnah.nameFor(isFriday: isFriday)} - ${ArabicStrings.rakahCount}',
      initial: entry?.rakahs ?? defaultRakahs,
      min: sunnah.minRakahs,
      max: sunnah.maxRakahs,
      step: sunnah.rakahStep,
    );
    if (picked == null) return;
    final override = onSetRakahs;
    if (override != null) {
      await override(picked);
      return;
    }
    await ref
        .read(todayProvider.notifier)
        .setSunnahRakahs(sunnah, picked, dateKey: dateKey);
  }
}

/// Compact rak'ah stepper bottom sheet.
Future<int?> showRakahStepperSheet(
  BuildContext context, {
  required String title,
  required int initial,
  required int min,
  required int max,
  required int step,
}) {
  return showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    builder: (_) => _RakahStepperSheet(
      title: title,
      initial: initial,
      min: min,
      max: max,
      step: step,
    ),
  );
}

class _RakahStepperSheet extends StatefulWidget {
  const _RakahStepperSheet({
    required this.title,
    required this.initial,
    required this.min,
    required this.max,
    required this.step,
  });

  final String title;
  final int initial;
  final int min;
  final int max;
  final int step;

  @override
  State<_RakahStepperSheet> createState() => _RakahStepperSheetState();
}

class _RakahStepperSheetState extends State<_RakahStepperSheet> {
  late int _value;

  @override
  void initState() {
    super.initState();
    _value = widget.initial.clamp(widget.min, widget.max);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  onPressed: _value - widget.step >= widget.min
                      ? () => setState(() => _value -= widget.step)
                      : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                const SizedBox(width: 18),
                Text(
                  '$_value',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(width: 18),
                IconButton.filledTonal(
                  onPressed: _value + widget.step <= widget.max
                      ? () => setState(() => _value += widget.step)
                      : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${ArabicStrings.rakahCount}: $_value ${ArabicStrings.rakahShortSuffix}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(_value),
                child: const Text(ArabicStrings.save),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet that lets the user record one of the occasional Nawafil for a
/// given day.
Future<void> showNawafilPickerSheet(
  BuildContext context, {
  String? dateKey,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _NawafilPickerSheet(dateKey: dateKey),
  );
}

class _NawafilPickerSheet extends ConsumerWidget {
  const _NawafilPickerSheet({this.dateKey});

  final String? dateKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider).value;
    if (settings == null) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final targetKey = dateKey ??
        ref.watch(todayProvider).value?.dateKey ??
        DateKeys.todayKey();
    final types = SunnahCatalog.occasionalNawafil
        .where((type) => !settings.sunnahDisabledKeys.contains(type.dbKey))
        .toList();

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(
              ArabicStrings.nawafilPickerTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            for (final type in types)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.auto_awesome_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: Text(type.nameAr),
                subtitle: Text(
                  '${ArabicStrings.rakahCount}: '
                  '${type.minRakahs == type.maxRakahs ? type.defaultRakahs : '${type.minRakahs} - ${type.maxRakahs}'}',
                ),
                trailing: const Icon(Icons.add_circle_outline_rounded),
                onTap: () => _add(context, ref, type, targetKey),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    SunnahType type,
    String targetKey,
  ) async {
    final settings = ref.read(settingsProvider).value;
    final defaultRakahs =
        settings?.sunnahDefaultRakahs[type.dbKey] ?? type.defaultRakahs;
    final picked = await showRakahStepperSheet(
      context,
      title: '${type.nameAr} - ${ArabicStrings.rakahCount}',
      initial: defaultRakahs,
      min: type.minRakahs,
      max: type.maxRakahs,
      step: type.rakahStep,
    );
    if (picked == null) return;
    await ref
        .read(todayProvider.notifier)
        .setSunnahRakahs(type, picked, dateKey: targetKey);
    if (context.mounted) Navigator.of(context).pop();
  }
}
