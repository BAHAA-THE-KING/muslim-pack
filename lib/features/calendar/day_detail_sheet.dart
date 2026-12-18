import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/arabic_strings.dart';
import '../../core/theme/prayer_status_colors.dart';
import '../../core/utils/date_keys.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/daily_prayer_entry.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/sunnah_models.dart';
import '../../providers/app_providers.dart';
import '../../services/prayer_time_service.dart';
import '../today/sunnah_widgets.dart';

Future<void> showDayDetailSheet(BuildContext context, String dateKey) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => DayDetailSheet(dateKey: dateKey),
  );
}

class DayDetailSheet extends ConsumerWidget {
  const DayDetailSheet({super.key, required this.dateKey});

  final String dateKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(calendarProvider);
    final theme = Theme.of(context);
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.all(24),
        child: Text('${ArabicStrings.errorGeneric}\n$error'),
      ),
      data: (state) {
        final now = state.now;
        final isFriday =
            DateKeys.fromDateKey(dateKey).weekday == DateTime.friday;
        final settings = state.settings;
        final sunnahSection = settings.sunnahEnabled
            ? _SunnahSection(
                dateKey: dateKey,
                isFriday: isFriday,
                state: state,
                settings: settings,
              )
            : null;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${ArabicStrings.dayDetails} - $dateKey',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                for (final prayer in PrayerType.values)
                  _DayPrayerTile(
                    dateKey: dateKey,
                    prayer: prayer,
                    status: state.statusFor(dateKey, prayer),
                    window: PrayerTimeService(state.settings).getWindow(
                      dateKey,
                      prayer,
                    ),
                    now: now,
                    tracked: state.isTracked(dateKey),
                  ),
                if (sunnahSection != null) ...[
                  const SizedBox(height: 12),
                  Divider(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.6,
                    ),
                  ),
                  sunnahSection,
                ],
                const SizedBox(height: 8),
                Text(
                  ArabicStrings.tapDayToInspect,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Sunnah section for one calendar day. Toggling uses the calendar notifier so
/// the transaction and the sheet stay in sync.
class _SunnahSection extends ConsumerWidget {
  const _SunnahSection({
    required this.dateKey,
    required this.isFriday,
    required this.state,
    required this.settings,
  });

  final String dateKey;
  final bool isFriday;
  final CalendarState state;
  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final entries = state.sunnahsFor(dateKey);
    final linked = <SunnahType>[
      for (final prayer in PrayerType.values)
        ...SunnahCatalog.linkedForPrayer(
          prayer,
          settings,
          isFriday: isFriday,
        ),
    ];
    // Witr can appear under Isha when sunnahShowWitrAfterIsha is on; keep it
    // only in the linked strip so it is not shown twice.
    final linkedKeys = {for (final type in linked) type.dbKey};
    final daily = SunnahCatalog.dailyNawafil.where(
      (type) =>
          !settings.sunnahDisabledKeys.contains(type.dbKey) &&
          !linkedKeys.contains(type.dbKey),
    );
    final occasional = SunnahCatalog.occasionalNawafil.where(
      (type) => !settings.sunnahDisabledKeys.contains(type.dbKey),
    );

    Widget chipFor(SunnahType type) {
      return SunnahChip(
        sunnah: type,
        entry: entries[type],
        isFriday: isFriday,
        defaultRakahs:
            settings.sunnahDefaultRakahs[type.dbKey] ?? type.defaultRakahs,
        dateKey: dateKey,
        onToggle: () =>
            ref.read(calendarProvider.notifier).toggleSunnah(dateKey, type),
        onSetRakahs: (rakahs) => ref
            .read(calendarProvider.notifier)
            .setSunnahRakahs(dateKey, type, rakahs),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              size: 18,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 6),
            Text(
              ArabicStrings.sunnahAndRawatib,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        if (linked.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [for (final type in linked) chipFor(type)],
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [for (final type in daily) chipFor(type)],
        ),
        if (occasional.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            ArabicStrings.sunnahOccasionalLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [for (final type in occasional) chipFor(type)],
          ),
        ],
      ],
    );
  }
}

class _DayPrayerTile extends ConsumerWidget {
  const _DayPrayerTile({
    required this.dateKey,
    required this.prayer,
    required this.status,
    required this.window,
    required this.now,
    required this.tracked,
  });

  final String dateKey;
  final PrayerType prayer;
  final PrayerStatus status;
  final ComputedPrayerWindow window;
  final DateTime now;
  final bool tracked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.prayerStatusColors;
    final color = !tracked
        ? theme.colorScheme.outlineVariant
        : switch (status) {
            PrayerStatus.doneOnTime => colors.doneOnTime,
            PrayerStatus.qadaDone => colors.qadaDone,
            PrayerStatus.missed => colors.missed,
            PrayerStatus.activePending => colors.activePending,
            PrayerStatus.upcoming => colors.upcoming,
          };
    final start = window.startAt;
    final subtitle = tracked
        ? '${PrayerTimeService.formatTime(start)} • ${status.nameAr}'
        : PrayerTimeService.formatTime(start);
    final subtitleColor = tracked ? color : theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  prayer.nameForDateKey(dateKey),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(color: subtitleColor),
                ),
              ],
            ),
          ),
          _action(context, ref),
        ],
      ),
    );
  }

  Widget _action(BuildContext context, WidgetRef ref) {
    if (!tracked) return const SizedBox.shrink();
    switch (status) {
      case PrayerStatus.upcoming:
        return const Icon(Icons.schedule_rounded, size: 20);
      case PrayerStatus.activePending:
        return FilledButton.tonal(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 34),
            visualDensity: VisualDensity.compact,
          ),
          onPressed: () => ref
              .read(calendarProvider.notifier)
              .markDone(dateKey, prayer),
          child: const Text(ArabicStrings.prayed),
        );
      case PrayerStatus.doneOnTime:
        return ActionChip(
          visualDensity: VisualDensity.compact,
          avatar: const Icon(Icons.check_circle_rounded, size: 18),
          label: const Text(ArabicStrings.statusDoneOnTime),
          onPressed: () async {
            await ref
                .read(prayerRepositoryProvider)
                .deleteEntry(dateKey, prayer);
            await ref.read(calendarProvider.notifier).refresh();
          },
        );
      case PrayerStatus.qadaDone:
        return ActionChip(
          visualDensity: VisualDensity.compact,
          avatar: const Icon(Icons.verified_rounded, size: 18),
          label: const Text(ArabicStrings.statusQadaDone),
          onPressed: null,
        );
      case PrayerStatus.missed:
        return ActionChip(
          visualDensity: VisualDensity.compact,
          avatar: const Icon(Icons.error_outline_rounded, size: 18),
          label: const Text(ArabicStrings.resolvePrayerTitle),
          onPressed: () => _resolve(context, ref),
        );
    }
  }

  Future<void> _resolve(BuildContext context, WidgetRef ref) async {
    final mode = await showModalBottomSheet<SpecificResolveMode>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                '${ArabicStrings.resolvePrayerTitle} - '
                '${prayer.nameForDateKey(dateKey)}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(dateKey),
            ),
            ListTile(
              leading: const Icon(Icons.check_circle_outline_rounded),
              title: const Text(ArabicStrings.prayedOnTimeCorrection),
              onTap: () => Navigator.of(context).pop(
                SpecificResolveMode.prayedOnTimeCorrection,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.replay_rounded),
              title: const Text(ArabicStrings.madeUpSpecificDayNow),
              onTap: () => Navigator.of(context).pop(
                SpecificResolveMode.madeUpSpecificDayNow,
              ),
            ),
          ],
        ),
      ),
    );
    if (mode == null) return;
    await ref.read(calendarProvider.notifier).resolveMissed(
      dateKey: dateKey,
      prayer: prayer,
      mode: mode,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(ArabicStrings.resolveDone)),
    );
  }
}
