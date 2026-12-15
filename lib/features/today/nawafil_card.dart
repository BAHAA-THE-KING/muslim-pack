import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/arabic_strings.dart';
import '../../core/utils/date_keys.dart';
import '../../domain/models/sunnah_models.dart';
import '../../providers/app_providers.dart';
import 'sunnah_widgets.dart';

/// Daily & occasional Nawafil card shown below the prayer timeline.
class NawafilCard extends ConsumerWidget {
  const NawafilCard({super.key, required this.state});

  final TodayState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = state.settings;
    if (!settings.sunnahEnabled || !settings.sunnahShowDailyNawafilCard) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final isFriday =
        DateKeys.fromDateKey(state.dateKey).weekday == DateTime.friday;

    // When Witr is attached under Isha, keep it only there (not also here).
    final hideWitrInDaily = settings.sunnahShowWitrAfterIsha;
    final daily = SunnahCatalog.dailyNawafil
        .where(
          (type) =>
              !settings.sunnahDisabledKeys.contains(type.dbKey) &&
              !(hideWitrInDaily && type == SunnahType.witr),
        )
        .toList();
    final loggedOccasional = state.sunnahEntries.values
        .where(
          (entry) => entry.sunnah.category == SunnahCategory.occasionalNawafil,
        )
        .toList()
      ..sort((a, b) => a.sunnah.index.compareTo(b.sunnah.index));
    final totalRakahs = state.sunnahEntries.values.fold<int>(
      0,
      (sum, entry) => sum + entry.rakahs,
    );

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ArabicStrings.nawafilCardTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (totalRakahs > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$totalRakahs ${ArabicStrings.rakahShortSuffix}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final type in daily)
                    _DailyNafl(
                      type: type,
                      state: state,
                      isFriday: isFriday,
                    ),
                ],
              ),
              if (loggedOccasional.isNotEmpty) ...[
                const SizedBox(height: 8),
                Divider(
                  height: 14,
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.5,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final entry in loggedOccasional)
                      SunnahChip(
                        sunnah: entry.sunnah,
                        entry: entry,
                        isFriday: isFriday,
                        defaultRakahs: settings
                                .sunnahDefaultRakahs[entry.sunnah.dbKey] ??
                            entry.sunnah.defaultRakahs,
                        dateKey: state.dateKey,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () =>
                      showNawafilPickerSheet(context, dateKey: state.dateKey),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text(ArabicStrings.nawafilAddOther),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyNafl extends StatelessWidget {
  const _DailyNafl({
    required this.type,
    required this.state,
    required this.isFriday,
  });

  final SunnahType type;
  final TodayState state;
  final bool isFriday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = SunnahCatalog.isDailyNaflActiveNow(
      type,
      state.times,
      state.now,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SunnahChip(
          sunnah: type,
          entry: state.sunnahFor(type),
          isFriday: isFriday,
          defaultRakahs:
              state.settings.sunnahDefaultRakahs[type.dbKey] ??
              type.defaultRakahs,
          dateKey: state.dateKey,
          activeNow: active,
        ),
        if (active)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 10, top: 1),
            child: Text(
              ArabicStrings.nawafilActiveNow,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
      ],
    );
  }
}
