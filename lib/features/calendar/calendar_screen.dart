import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/arabic_strings.dart';
import '../../core/theme/calendar_tier_styles.dart';
import '../../core/theme/prayer_status_colors.dart';
import '../../core/utils/date_keys.dart';
import '../../core/utils/hijri_converter.dart';
import '../../core/utils/month_names.dart';
import '../../domain/models/calendar_day_tier.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/sunnah_models.dart';
import '../../providers/app_providers.dart';
import 'calendar_sunnah_stars.dart';
import 'day_detail_sheet.dart';

class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  static const List<String> _weekdays = [
    'السبت',
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(calendarProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, size: 44),
              const SizedBox(height: 12),
              Text(
                '${ArabicStrings.errorGeneric}\n$error',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => ref.invalidate(calendarProvider),
                child: const Text(ArabicStrings.retry),
              ),
            ],
          ),
        ),
      ),
      data: (state) => _CalendarBody(state: state, weekdays: _weekdays),
    );
  }
}

class _CalendarBody extends ConsumerStatefulWidget {
  const _CalendarBody({required this.state, required this.weekdays});

  final CalendarState state;
  final List<String> weekdays;

  @override
  ConsumerState<_CalendarBody> createState() => _CalendarBodyState();
}

class _CalendarBodyState extends ConsumerState<_CalendarBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer;
  bool _animating = false;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4500),
    );
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  void _syncShimmer(bool shouldAnimate) {
    if (shouldAnimate == _animating) return;
    _animating = shouldAnimate;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_animating) {
        _shimmer.repeat();
      } else {
        _shimmer.stop();
      }
    });
  }

  /// Empty cells before day 1 when the week starts on Saturday.
  /// Dart's `%` keeps a negative sign, so add `+ 7` before normalizing.
  static int _leadingBlanks(DateTime firstOfMonth) {
    return (firstOfMonth.weekday - DateTime.saturday + 7) % 7;
  }

  Future<void> _pickMonth(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: widget.state.month,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: ArabicStrings.pickMonth,
      cancelText: ArabicStrings.cancel,
      confirmText: ArabicStrings.save,
      locale: const Locale('ar'),
    );
    if (picked == null) return;
    await ref.read(calendarProvider.notifier).goToMonth(picked);
  }

  Map<String, CalendarDayTier> _resolveTiers(CalendarState state) {
    final result = <String, CalendarDayTier>{};
    final first = DateKeys.firstDayOfMonth(state.month);
    final days = DateKeys.daysInMonth(first.year, first.month);
    for (var day = 1; day <= days; day++) {
      final date = DateTime(first.year, first.month, day);
      final key = DateKeys.toDateKey(date);
      result[key] = CalendarDayTierResolver.resolve(
        tracked: state.isTracked(key),
        statuses: state.statusesFor(key),
        completedSunnahs: state.sunnahsFor(key).keys.toSet(),
        settings: state.settings,
        date: date,
      );
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final theme = Theme.of(context);
    final monthTitle = GregorianMonthNames.formatMonthYear(
      state.month,
      useShamiNames: state.settings.useShamiMonthNames,
    );
    final first = DateKeys.firstDayOfMonth(state.month);
    final last = DateKeys.lastDayOfMonth(state.month);
    final h1 = HijriDate.fromGregorian(
      first,
      offsetDays: state.settings.hijriOffsetDays,
    );
    final h2 = HijriDate.fromGregorian(
      last,
      offsetDays: state.settings.hijriOffsetDays,
    );
    final hijriSubtitle = h1.month == h2.month
        ? '${h2.monthName} ${h2.year} هـ'
        : '${h1.monthName} - ${h2.monthName} ${h2.year} هـ';

    final leading = _leadingBlanks(first);
    final days = DateKeys.daysInMonth(first.year, first.month);
    final tiers = _resolveTiers(state);
    final hasMythic = tiers.values.contains(CalendarDayTier.mythic);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final shouldAnimate = hasMythic && !reduceMotion;
    _syncShimmer(shouldAnimate);
    final shimmer = shouldAnimate ? _shimmer : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        // RTL Row: first child sits on the right, last on the left.
        // arrow_back / arrow_forward use matchTextDirection so they flip in RTL.
        Row(
          children: [
            IconButton(
              tooltip: ArabicStrings.previous,
              onPressed: () =>
                  ref.read(calendarProvider.notifier).changeMonth(-1),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _pickMonth(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 8,
                  ),
                  child: Column(
                    children: [
                      Text(
                        monthTitle,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        hijriSubtitle,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: ArabicStrings.next,
              onPressed: () =>
                  ref.read(calendarProvider.notifier).changeMonth(1),
              icon: const Icon(Icons.arrow_forward_ios_rounded, size: 18),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => ref.read(calendarProvider.notifier).goToToday(),
            icon: const Icon(Icons.today_rounded, size: 18),
            label: const Text(ArabicStrings.goToToday),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _SummaryChip(
              label: ArabicStrings.summaryOnTime,
              value: state.doneOnTimeCount,
              color: context.prayerStatusColors.doneOnTime,
            ),
            _SummaryChip(
              label: ArabicStrings.summaryQada,
              value: state.qadaDoneCount,
              color: context.prayerStatusColors.qadaDone,
            ),
            _SummaryChip(
              label: ArabicStrings.summaryMissed,
              value: state.missedCount,
              color: context.prayerStatusColors.missed,
            ),
            _SummaryChip(
              label: ArabicStrings.streakGold,
              value: state.streak.goldCurrent,
              color: const Color(0xFFD4A017),
            ),
            if (state.streak.silverCurrent != state.streak.goldCurrent)
              _SummaryChip(
                label: ArabicStrings.streakSilver,
                value: state.streak.silverCurrent,
                color: const Color(0xFF6B7280),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            for (final day in widget.weekdays)
              Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 6,
            crossAxisSpacing: 3,
            childAspectRatio: 0.78,
          ),
          itemCount: leading + days,
          itemBuilder: (context, index) {
            if (index < leading) return const SizedBox.shrink();
            final dayNumber = index - leading + 1;
            final date = DateTime(first.year, first.month, dayNumber);
            final dateKey = DateKeys.toDateKey(date);
            final tier = tiers[dateKey] ?? CalendarDayTier.none;
            return _DayCell(
              dateKey: dateKey,
              dayNumber: dayNumber,
              isToday: DateKeys.isSameDay(date, state.now),
              tracked: state.isTracked(dateKey),
              statuses: state.statusesFor(dateKey),
              sunnahs: state.settings.sunnahEnabled
                  ? state.sunnahsFor(dateKey).keys.toSet()
                  : const <SunnahType>{},
              tier: tier,
              shimmer: tier == CalendarDayTier.mythic ? shimmer : null,
            );
          },
        ),
        const SizedBox(height: 16),
        _Legend(
          tiersEnabled: state.settings.calendarTierStylesEnabled,
          sunnahStarsEnabled: state.settings.sunnahEnabled,
        ),
        const SizedBox(height: 6),
        Text(
          ArabicStrings.tapDayToInspect,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.dateKey,
    required this.dayNumber,
    required this.isToday,
    required this.tracked,
    required this.statuses,
    required this.sunnahs,
    required this.tier,
    required this.shimmer,
  });

  final String dateKey;
  final int dayNumber;
  final bool isToday;
  final bool tracked;
  final Map<PrayerType, PrayerStatus> statuses;
  final Set<SunnahType> sunnahs;
  final CalendarDayTier tier;
  final Animation<double>? shimmer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.prayerStatusColors;
    final palette = context.calendarTierPalette;
    final style = palette.styleFor(tier);
    final hasTier = tier != CalendarDayTier.none;

    final borderColor = hasTier
        ? (style.borderColor ??
              style.borderGradient?.first ??
              theme.colorScheme.primary)
        : isToday
        ? theme.colorScheme.primary
        : theme.colorScheme.outlineVariant.withValues(alpha: 0.6);
    final borderWidth = hasTier
        ? style.borderWidth
        : isToday
        ? 1.6
        : 1.0;

    final dayNumberWidget = _DayNumber(
      dayNumber: dayNumber,
      isToday: isToday,
      tracked: tracked,
    );

    final content = Stack(
      children: [
        if (sunnahs.isNotEmpty)
          Positioned.fill(
            child: CalendarSunnahStars(dateKey: dateKey, sunnahs: sunnahs),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          child: Column(
            children: [
              dayNumberWidget,
              const Spacer(),
              Row(
                children: [
                  for (final prayer in PrayerType.values)
                    Expanded(
                      child: Container(
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 0.5),
                        decoration: BoxDecoration(
                          color: tracked
                              ? _statusColor(statuses[prayer], colors)
                              : colors.upcoming.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(3),
                          border: statuses[prayer] == PrayerStatus.qadaDone
                              ? Border.all(
                                  color: colors.qadaDoneBorder,
                                  width: 0.8,
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (style.accentIcon != null)
          PositionedDirectional(
            top: 2,
            end: 3,
            child: Icon(
              style.accentIcon,
              size: tier == CalendarDayTier.rare ? 6 : 9,
              color: style.accentColor,
            ),
          ),
      ],
    );

    final decorated = Container(
      decoration: BoxDecoration(
        color: style.fillGradient == null
            ? (style.fillColor ?? theme.colorScheme.surfaceContainerLow)
            : null,
        gradient: style.fillGradient == null
            ? null
            : LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: style.fillGradient!,
              ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: style.glowColor == null
            ? null
            : [
                BoxShadow(
                  color: style.glowColor!,
                  blurRadius: style.glowBlur,
                  spreadRadius: 0.5,
                ),
              ],
      ),
      child: content,
    );

    final framed = tier == CalendarDayTier.mythic
        ? MythicFrame(
            style: style,
            shimmer: shimmer,
            radius: 12,
            child: decorated,
          )
        : decorated;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => showDayDetailSheet(context, dateKey),
      child: framed,
    );
  }

  Color _statusColor(PrayerStatus? status, PrayerStatusColors colors) {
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
      case null:
        return colors.upcoming;
    }
  }
}

class _DayNumber extends StatelessWidget {
  const _DayNumber({
    required this.dayNumber,
    required this.isToday,
    required this.tracked,
  });

  final int dayNumber;
  final bool isToday;
  final bool tracked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = Text(
      '$dayNumber',
      style: theme.textTheme.labelMedium?.copyWith(
        fontWeight: isToday ? FontWeight.w900 : FontWeight.w600,
        color: isToday
            ? theme.colorScheme.onPrimary
            : tracked
            ? theme.colorScheme.onSurface
            : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
      ),
    );
    if (!isToday) return text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: text,
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.tiersEnabled, required this.sunnahStarsEnabled});

  final bool tiersEnabled;
  final bool sunnahStarsEnabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.prayerStatusColors;
    final palette = context.calendarTierPalette;
    final statusItems = <(String, Color)>[
      (ArabicStrings.statusDoneOnTime, colors.doneOnTime),
      (ArabicStrings.statusQadaDone, colors.qadaDone),
      (ArabicStrings.statusMissed, colors.missed),
      (ArabicStrings.statusActivePending, colors.activePending),
    ];
    final tierItems = <(String, CalendarDayTier)>[
      (ArabicStrings.calendarTierLegendRare, CalendarDayTier.rare),
      (ArabicStrings.calendarTierLegendEpic, CalendarDayTier.epic),
      (ArabicStrings.calendarTierLegendLegendary, CalendarDayTier.legendary),
      (ArabicStrings.calendarTierLegendMythic, CalendarDayTier.mythic),
    ];
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: [
        for (final item in statusItems)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: item.$2,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 5),
              Text(item.$1, style: const TextStyle(fontSize: 11)),
            ],
          ),
        if (sunnahStarsEnabled)
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.star_rounded, size: 12, color: Color(0xFFF5C542)),
              SizedBox(width: 5),
              Text(
                ArabicStrings.calendarSunnahStarsLegend,
                style: TextStyle(fontSize: 11),
              ),
            ],
          ),
        if (tiersEnabled)
          for (final item in tierItems)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors:
                          palette.styleFor(item.$2).fillGradient ??
                          [
                            palette.styleFor(item.$2).borderColor ??
                                Theme.of(context).colorScheme.outline,
                            Theme.of(context).colorScheme.outline,
                          ],
                    ),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color:
                          palette.styleFor(item.$2).borderColor ??
                          Theme.of(context).colorScheme.outline,
                      width: 1,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Text(item.$1, style: const TextStyle(fontSize: 11)),
              ],
            ),
      ],
    );
  }
}
