import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/arabic_strings.dart';
import '../../core/theme/prayer_status_colors.dart';
import '../../core/utils/date_keys.dart';
import '../../core/utils/hijri_converter.dart';
import '../../core/utils/month_names.dart';
import '../../domain/models/daily_prayer_entry.dart';
import '../../domain/models/day_timespan.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/qada_models.dart';
import '../../domain/models/sunnah_models.dart';
import '../../providers/app_providers.dart';
import '../../services/prayer_time_service.dart';
import 'hero_scene/day_cycle_view.dart';
import 'hero_scene/hero_scene_background.dart';
import 'hero_scene/hero_scene_palettes.dart';
import 'nawafil_card.dart';
import 'prayer_streak_card.dart';
import 'sunnah_widgets.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todayAsync = ref.watch(todayProvider);
    return todayAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ErrorView(
        message: error.toString(),
        onRetry: () => ref.invalidate(todayProvider),
      ),
      data: (state) => _TodayBody(state: state),
    );
  }
}

class _TodayBody extends ConsumerWidget {
  const _TodayBody({required this.state});

  final TodayState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final hijri = HijriDate.fromGregorian(
      now,
      offsetDays: state.settings.hijriOffsetDays,
    );
    final gregorian = GregorianMonthNames.formatFullDate(
      now,
      useShamiNames: state.settings.useShamiMonthNames,
    );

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
          const SizedBox(height: 12),
          PrayerStreakCard(summary: state.streak),
          const SizedBox(height: 14),
          if (state.crossMidnightIshaPending) ...[
            _CrossMidnightBanner(state: state),
            const SizedBox(height: 12),
          ],
          _HeroCard(state: state),
          const SizedBox(height: 18),
          Text(
            ArabicStrings.todayTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          _PrayerTimeline(state: state),
          NawafilCard(state: state),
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
                  location.isEmpty
                      ? ArabicStrings.todayLocationUnavailable
                      : location,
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
                onPressed: () =>
                    _markDone(context, ref, PrayerType.isha, active.dateKey),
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

class _HeroCard extends ConsumerStatefulWidget {
  const _HeroCard({required this.state});

  final TodayState state;

  @override
  ConsumerState<_HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends ConsumerState<_HeroCard> {
  Timer? _ticker;
  late int _dayProgress;

  @override
  void initState() {
    super.initState();
    _dayProgress = dayCycleProgress();
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted) return;
      final next = dayCycleProgress();
      if (next != _dayProgress) {
        setState(() => _dayProgress = next);
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final theme = Theme.of(context);
    final isActive = state.activePrayerIsPending;
    final completedPrayer = state.recentlyCompletedActivePrayer;

    final PrayerType prayer;
    final ComputedPrayerWindow window;
    final DateTime target;
    final String title;
    String? activeDateKey;
    late final String displayDateKey;

    if (isActive) {
      final active = state.active!;
      prayer = active.prayer;
      window = active.window;
      activeDateKey = active.dateKey;
      displayDateKey = active.dateKey;
      target = state.now.isBefore(window.nagCutoffAt)
          ? window.nagCutoffAt
          : window.missedCutoffAt;
      title = ArabicStrings.activePrayer;
    } else {
      prayer = state.nextWindow.prayer;
      window = state.nextWindow;
      displayDateKey = window.dateKey;
      target = window.startAt;
      title = ArabicStrings.nextPrayer;
    }

    final style = state.settings.heroSceneStyle;
    final animated = state.settings.heroSceneAnimated && style.canAnimate;
    final span = DayTimespanResolver.resolve(
      now: state.now,
      today: state.times,
      yesterday: state.yesterdayTimes,
    );
    final foreground = style.usesDayCycle
        ? dayCycleForeground(_dayProgress)
        : HeroScenePalettes.of(span.timespan, theme.brightness).foregroundColor;
    final shadows = style.usesDayCycle ? dayCycleTextShadows : null;

    return HeroSceneBackground(
      progress: _dayProgress,
      style: style,
      animated: animated,
      timespan: span.timespan,
      timespanProgress: span.progress,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: foreground.withValues(alpha: 0.92),
                      shadows: shadows,
                    ),
                  ),
                ),
                if (completedPrayer != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x4D000000),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: foreground.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 15,
                          color: foreground,
                          shadows: shadows,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          ArabicStrings.activePrayerCompleted.replaceFirst(
                            '%s',
                            completedPrayer.nameForDateKey(displayDateKey),
                          ),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w700,
                            shadows: shadows,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Icon(
                    isActive
                        ? Icons.notifications_active_rounded
                        : Icons.schedule_rounded,
                    color: foreground,
                    shadows: shadows,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                prayer.nameForDateKey(displayDateKey),
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: foreground,
                  shadows: shadows,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                PrayerTimeService.formatTime(window.startAt),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: foreground,
                  shadows: shadows,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isActive ? ArabicStrings.timeLeft : ArabicStrings.nextReminderAt,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: foreground.withValues(alpha: 0.88),
                shadows: shadows,
              ),
            ),
            const SizedBox(height: 4),
            _CountdownText(target: target, color: foreground, shadows: shadows),
            if (isActive) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () =>
                      _markDone(context, ref, prayer, activeDateKey!),
                  icon: const Icon(Icons.check_circle_rounded),
                  label: Text(
                    '${ArabicStrings.markPrayerDone} '
                    '(${prayer.nameForDateKey(displayDateKey)})',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Isolated 1-second ticker so the hero illustration never rebuilds per second.
class _CountdownText extends StatefulWidget {
  const _CountdownText({
    required this.target,
    required this.color,
    this.shadows,
  });

  final DateTime target;
  final Color color;
  final List<Shadow>? shadows;

  @override
  State<_CountdownText> createState() => _CountdownTextState();
}

class _CountdownTextState extends State<_CountdownText> {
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
    final remaining = widget.target.difference(_now);
    return Text(
      _formatCountdown(remaining),
      textDirection: TextDirection.ltr,
      style: Theme.of(context).textTheme.displaySmall?.copyWith(
        fontWeight: FontWeight.w900,
        color: widget.color,
        fontFeatures: const [FontFeature.tabularFigures()],
        shadows: widget.shadows,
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
      rows.add(_PrayerRow(state: state, prayer: prayer));
      if (prayer == PrayerType.fajr) {
        rows.add(_SunriseRow(sunrise: state.sunrise));
      }
    }
    return Column(children: rows);
  }
}

class _PrayerRow extends ConsumerWidget {
  const _PrayerRow({required this.state, required this.prayer});

  final TodayState state;
  final PrayerType prayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.prayerStatusColors;
    final window = state.windows[prayer]!;
    final status = state.statusFor(prayer);
    final alertMode =
        state.settings.prayerAlertModes[prayer] ?? PrayerAlertMode.notification;
    final dateKey = state.dateKey;
    final now = state.now;
    final color = _statusColor(status, colors);

    final isFriday = DateKeys.fromDateKey(dateKey).weekday == DateTime.friday;
    final settings = state.settings;
    final linked = settings.sunnahEnabled
        ? SunnahCatalog.linkedForPrayer(prayer, settings, isFriday: isFriday)
        : const <SunnahType>[];
    final showStrip =
        settings.sunnahEnabled && status.isCompleted && linked.isNotEmpty;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            prayer.nameForDateKey(dateKey),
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
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: color,
                        ),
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
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: AlignmentDirectional.topStart,
              child: showStrip
                  ? Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 20,
                        end: 2,
                        top: 6,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: theme.colorScheme.outlineVariant.withValues(
                              alpha: 0.35,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            ArabicStrings.sunnahLinkedLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (final type in linked)
                                SunnahChip(
                                  sunnah: type,
                                  entry: state.sunnahFor(type),
                                  isFriday: isFriday,
                                  defaultRakahs:
                                      settings.sunnahDefaultRakahs[type
                                          .dbKey] ??
                                      type.defaultRakahs,
                                  dateKey: dateKey,
                                ),
                            ],
                          ),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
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
        return Icon(Icons.schedule_rounded, size: 20, color: colors.upcoming);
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
          avatar: Icon(
            Icons.check_circle_rounded,
            size: 18,
            color: colors.doneOnTime,
          ),
          label: const Text(ArabicStrings.statusDoneOnTime),
          onPressed: () => _undoDone(context, ref, prayer, dateKey),
        );
      case PrayerStatus.missed:
        return ActionChip(
          visualDensity: VisualDensity.compact,
          avatar: Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: colors.missed,
          ),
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
                Icon(
                  Icons.fact_check_rounded,
                  color: theme.colorScheme.primary,
                ),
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
                                        .replaceFirst(
                                          '%s',
                                          result.healedDateKey!,
                                        )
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
        ArabicStrings.celebrationDone.replaceFirst(
          '%s',
          prayer.nameForDateKey(dateKey),
        ),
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
                PrayerAlertMode.notification =>
                  Icons.notifications_active_outlined,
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
              '${ArabicStrings.resolvePrayerTitle} - '
              '${prayer.nameForDateKey(dateKey)}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(dateKey),
          ),
          ListTile(
            leading: const Icon(Icons.check_circle_outline_rounded),
            title: const Text(ArabicStrings.prayedOnTimeCorrection),
            onTap: () =>
                Navigator.of(context)
                    .pop(SpecificResolveMode.prayedOnTimeCorrection),
          ),
          ListTile(
            leading: const Icon(Icons.replay_rounded),
            title: const Text(ArabicStrings.madeUpSpecificDayNow),
            onTap: () =>
                Navigator.of(context)
                    .pop(SpecificResolveMode.madeUpSpecificDayNow),
          ),
        ],
      ),
    ),
  );
  if (mode == null) return;
  await ref
      .read(todayProvider.notifier)
      .resolveMissed(dateKey: dateKey, prayer: prayer, mode: mode);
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
