import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../core/constants/arabic_strings.dart';
import '../../core/theme/prayer_status_colors.dart';
import '../../core/utils/hijri_converter.dart';
import '../../domain/models/daily_prayer_entry.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/qada_models.dart';
import '../../providers/app_providers.dart';
import '../../services/prayer_time_service.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final todayAsync = ref.watch(todayProvider);
    return todayAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ErrorView(
        message: error.toString(),
        onRetry: () => ref.invalidate(todayProvider),
      ),
      data: (state) => _TodayBody(state: state, now: _now),
    );
  }
}

class _TodayBody extends ConsumerWidget {
  const _TodayBody({required this.state, required this.now});

  final TodayState state;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final hijri = HijriDate.fromGregorian(
      now,
      offsetDays: state.settings.hijriOffsetDays,
    );
    final gregorian = DateFormat('EEEE، d MMMM y', 'ar').format(now);

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(todayProvider.notifier).refresh();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _Header(
            location: state.settings.locationName,
            gregorian: gregorian,
            hijri: hijri.formatted,
          ),
          const SizedBox(height: 14),
          if (state.crossMidnightIshaPending) ...[
            _CrossMidnightBanner(state: state),
            const SizedBox(height: 12),
          ],
          _HeroCard(state: state, now: now),
          const SizedBox(height: 18),
          Text(
            ArabicStrings.todayTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          _PrayerTimeline(state: state),
          if (state.debt.hasDebt) ...[
            const SizedBox(height: 20),
            _QuickQadaCard(debt: state.debt),
          ],
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.location,
    required this.gregorian,
    required this.hijri,
  });

  final String location;
  final String gregorian;
  final String hijri;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                gregorian,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                hijri,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        Container(
          constraints: const BoxConstraints(maxWidth: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: theme.colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.place_rounded,
                size: 18,
                color: theme.colorScheme.onSecondaryContainer,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  location.isEmpty ? ArabicStrings.todayLocationUnavailable : location,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CrossMidnightBanner extends ConsumerWidget {
  const _CrossMidnightBanner({required this.state});

  final TodayState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = state.active!;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.nightlight_round,
                color: theme.colorScheme.onTertiaryContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ArabicStrings.crossMidnightIsha,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onTertiaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                PrayerTimeService.formatTime(active.window.startAt),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onTertiaryContainer,
                ),
              ),
              const Spacer(),
              FilledButton.tonalIcon(
                onPressed: () => _markDone(
                  context,
                  ref,
                  PrayerType.isha,
                  active.dateKey,
                ),
                icon: const Icon(Icons.check_rounded),
                label: const Text(ArabicStrings.prayedIsha),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroCard extends ConsumerWidget {
  const _HeroCard({required this.state, required this.now});

  final TodayState state;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final active = state.active;
    final isCrossMidnight = state.hasCrossMidnightIsha;

    if (isCrossMidnight && !state.crossMidnightIshaPending) {
      // Fall through to the next upcoming prayer once tonight's Isha is done.
    }

    final PrayerType prayer;
    final ComputedPrayerWindow window;
    final bool isActive;
    if (active != null && !(isCrossMidnight && !state.crossMidnightIshaPending)) {
      prayer = active.prayer;
      window = active.window;
      isActive = true;
    } else {
      prayer = state.nextWindow.prayer;
      window = state.nextWindow;
      isActive = false;
    }

    final target = isActive
        ? (now.isBefore(window.nagCutoffAt)
              ? window.nagCutoffAt
              : window.missedCutoffAt)
        : window.startAt;
    final remaining = target.difference(now);
    final countdown = _formatCountdown(remaining);

    final title = isActive
        ? ArabicStrings.activePrayer
        : ArabicStrings.nextPrayer;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            theme.colorScheme.primaryContainer,
            theme.colorScheme.secondaryContainer,
          ],
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                title,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const Spacer(),
              Icon(
                isActive ? Icons.notifications_active_rounded : Icons.schedule_rounded,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              prayer.nameAr,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              PrayerTimeService.formatTime(window.startAt),
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isActive ? ArabicStrings.timeLeft : ArabicStrings.nextReminderAt,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            countdown,
            textDirection: TextDirection.ltr,
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: theme.colorScheme.onPrimaryContainer,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (isActive) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _markDone(
                  context,
                  ref,
                  prayer,
                  active!.dateKey,
                ),
                icon: const Icon(Icons.check_circle_rounded),
                label: Text('${ArabicStrings.markPrayerDone} (${prayer.nameAr})'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PrayerTimeline extends ConsumerWidget {
  const _PrayerTimeline({required this.state});

  final TodayState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = <Widget>[];
    for (final prayer in PrayerType.values) {
      rows.add(
        _PrayerRow(
          prayer: prayer,
          window: state.windows[prayer]!,
          status: state.statusFor(prayer),
          alertMode:
              state.settings.prayerAlertModes[prayer] ??
              PrayerAlertMode.notification,
          dateKey: state.dateKey,
          now: state.now,
        ),
      );
      if (prayer == PrayerType.fajr) {
        rows.add(
          _SunriseRow(
            sunrise: state.sunrise,
          ),
        );
      }
    }
    return Column(children: rows);
  }
}

class _PrayerRow extends ConsumerWidget {
  const _PrayerRow({
    required this.prayer,
    required this.window,
    required this.status,
    required this.alertMode,
    required this.dateKey,
    required this.now,
  });

  final PrayerType prayer;
  final ComputedPrayerWindow window;
  final PrayerStatus status;
  final PrayerAlertMode alertMode;
  final String dateKey;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.prayerStatusColors;
    final color = _statusColor(status, colors);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                  Row(
                    children: [
                      Text(
                        prayer.nameAr,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        PrayerTimeService.formatTime(window.startAt),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    status.nameAr,
                    style: theme.textTheme.labelSmall?.copyWith(color: color),
                  ),
                ],
              ),
            ),
            _AlertModeButton(prayer: prayer, mode: alertMode),
            const SizedBox(width: 6),
            _TrailingStatus(
              prayer: prayer,
              status: status,
              dateKey: dateKey,
              window: window,
              now: now,
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(PrayerStatus status, PrayerStatusColors colors) {
    switch (status) {
      case PrayerStatus.doneOnTime:
        return colors.doneOnTime;
      case PrayerStatus.qadaDone:
        return colors.qadaDone;
      case PrayerStatus.missed:
        return colors.missed;
      case PrayerStatus.activePending:
        return colors.activePending;
      case PrayerStatus.upcoming:
        return colors.upcoming;
    }
  }
}

class _SunriseRow extends StatelessWidget {
  const _SunriseRow({required this.sunrise});

  final DateTime sunrise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(34, 0, 12, 8),
      child: Row(
        children: [
          Icon(
            Icons.wb_sunny_outlined,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Text(
            ArabicStrings.sunrise,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const Spacer(),
          Text(
            PrayerTimeService.formatTime(sunrise),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertModeButton extends ConsumerWidget {
  const _AlertModeButton({required this.prayer, required this.mode});

  final PrayerType prayer;
  final PrayerAlertMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final icon = switch (mode) {
      PrayerAlertMode.notification => Icons.notifications_active_outlined,
      PrayerAlertMode.fullscreenAlarm => Icons.alarm_rounded,
      PrayerAlertMode.silent => Icons.notifications_off_outlined,
    };
    return IconButton(
      tooltip: mode.nameAr,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 20),
      onPressed: () => _showAlertModePicker(context, ref, prayer, mode),
    );
  }
}

class _TrailingStatus extends ConsumerWidget {
  const _TrailingStatus({
    required this.prayer,
    required this.status,
    required this.dateKey,
    required this.window,
    required this.now,
  });

  final PrayerType prayer;
  final PrayerStatus status;
  final String dateKey;
  final ComputedPrayerWindow window;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.prayerStatusColors;
    switch (status) {
      case PrayerStatus.upcoming:
        return Icon(
          Icons.schedule_rounded,
          size: 20,
          color: colors.upcoming,
        );
      case PrayerStatus.activePending:
        return FilledButton.tonal(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 34),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            visualDensity: VisualDensity.compact,
          ),
          onPressed: () => _markDone(context, ref, prayer, dateKey),
          child: const Text(ArabicStrings.prayed),
        );
      case PrayerStatus.doneOnTime:
      case PrayerStatus.qadaDone:
        return ActionChip(
          visualDensity: VisualDensity.compact,
          avatar: Icon(Icons.check_circle_rounded, size: 18, color: colors.doneOnTime),
          label: const Text(ArabicStrings.statusDoneOnTime),
          onPressed: () => _undoDone(context, ref, prayer, dateKey),
        );
      case PrayerStatus.missed:
        return ActionChip(
          visualDensity: VisualDensity.compact,
          avatar: Icon(Icons.error_outline_rounded, size: 18, color: colors.missed),
          label: const Text(ArabicStrings.missedBadge),
          onPressed: () => _showResolveSheet(context, ref, prayer, dateKey),
        );
    }
  }
}

class _QuickQadaCard extends ConsumerWidget {
  const _QuickQadaCard({required this.debt});

  final QadaGlobalSummary debt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.fact_check_rounded, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  '${ArabicStrings.totalDebt}: ${debt.totalRemaining} ${ArabicStrings.prayerWord}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in debt.items)
                  if (item.totalCount > 0)
                    ActionChip(
                      avatar: const Icon(Icons.remove_circle_outline, size: 16),
                      label: Text('${item.prayer.nameAr} -1'),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final result = await ref
                            .read(qadaProvider.notifier)
                            .payOne(item.prayer);
                        if (!context.mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              result.healedDateKey != null
                                  ? ArabicStrings.qadaHealedCalendar
                                        .replaceFirst('%s', item.prayer.nameAr)
                                        .replaceFirst('%s', result.healedDateKey!)
                                  : ArabicStrings.qadaPaidCustom.replaceFirst(
                                      '%s',
                                      item.prayer.nameAr,
                                    ),
                            ),
                            action: SnackBarAction(
                              label: ArabicStrings.undo,
                              onPressed: () => ref
                                  .read(qadaProvider.notifier)
                                  .undo(filterPrayer: item.prayer),
                            ),
                          ),
                        );
                      },
                    ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _markDone(
  BuildContext context,
  WidgetRef ref,
  PrayerType prayer,
  String dateKey,
) async {
  final messenger = ScaffoldMessenger.of(context);
  await ref.read(todayProvider.notifier).markDone(prayer, dateKey: dateKey);
  if (!context.mounted) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        ArabicStrings.celebrationDone.replaceFirst('%s', prayer.nameAr),
      ),
      action: SnackBarAction(
        label: ArabicStrings.undo,
        onPressed: () =>
            ref.read(todayProvider.notifier).undoDone(prayer, dateKey: dateKey),
      ),
    ),
  );
}

Future<void> _undoDone(
  BuildContext context,
  WidgetRef ref,
  PrayerType prayer,
  String dateKey,
) async {
  final messenger = ScaffoldMessenger.of(context);
  await ref.read(todayProvider.notifier).undoDone(prayer, dateKey: dateKey);
  if (!context.mounted) return;
  messenger.showSnackBar(
    const SnackBar(content: Text(ArabicStrings.prayedOnTimeCorrection)),
  );
}

Future<void> _showAlertModePicker(
  BuildContext context,
  WidgetRef ref,
  PrayerType prayer,
  PrayerAlertMode current,
) async {
  final selected = await showModalBottomSheet<PrayerAlertMode>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              '${ArabicStrings.alertModes} - ${prayer.nameAr}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          for (final mode in PrayerAlertMode.values)
            ListTile(
              leading: Icon(switch (mode) {
                PrayerAlertMode.notification => Icons.notifications_active_outlined,
                PrayerAlertMode.fullscreenAlarm => Icons.alarm_rounded,
                PrayerAlertMode.silent => Icons.notifications_off_outlined,
              }),
              title: Text(mode.nameAr),
              trailing: current == mode
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.of(context).pop(mode),
            ),
        ],
      ),
    ),
  );
  if (selected != null) {
    await ref.read(todayProvider.notifier).setAlertMode(prayer, selected);
  }
}

Future<void> _showResolveSheet(
  BuildContext context,
  WidgetRef ref,
  PrayerType prayer,
  String dateKey,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final mode = await showModalBottomSheet<SpecificResolveMode>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              '${ArabicStrings.resolvePrayerTitle} - ${prayer.nameAr}',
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
  await ref.read(todayProvider.notifier).resolveMissed(
    dateKey: dateKey,
    prayer: prayer,
    mode: mode,
  );
  if (!context.mounted) return;
  messenger.showSnackBar(
    const SnackBar(content: Text(ArabicStrings.resolveDone)),
  );
}

String _formatCountdown(Duration duration) {
  final safe = duration.isNegative ? Duration.zero : duration;
  final hours = safe.inHours;
  final minutes = safe.inMinutes.remainder(60);
  final seconds = safe.inSeconds.remainder(60);
  return '${hours.toString().padLeft(2, '0')}:'
      '${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}';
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
