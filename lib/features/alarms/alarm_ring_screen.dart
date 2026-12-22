import 'dart:async';
import 'dart:convert';

import 'package:alarm/alarm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../core/constants/arabic_strings.dart';
import '../../core/utils/date_keys.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/sunnah_models.dart';
import '../../providers/app_providers.dart';

class AlarmRingScreen extends ConsumerStatefulWidget {
  const AlarmRingScreen({super.key, required this.alarm});

  final AlarmSettings alarm;

  @override
  ConsumerState<AlarmRingScreen> createState() => _AlarmRingScreenState();
}

class _AlarmRingScreenState extends ConsumerState<AlarmRingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  Timer? _clock;
  DateTime _now = DateTime.now();
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      lowerBound: 0.9,
      upperBound: 1.08,
    )..repeat(reverse: true);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  _AlarmPayload? get _payload => _AlarmPayload.parse(widget.alarm.payload);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final payload = _payload;
    final isFriday = payload == null
        ? false
        : DateKeys.fromDateKey(payload.dateKey).weekday == DateTime.friday;
    final title = _titleFor(payload, isFriday: isFriday);
    final reminderNumber = (payload?.slot ?? 0) + 1;
    final clock = DateFormat.Hm('ar').format(_now);
    final body = payload != null && payload.kind != _AlarmKind.prayer
        ? widget.alarm.notificationSettings.body
        : _bodyFor(payload, reminderNumber);

    // Before-fard Sunnahs stay tappable here so they can be logged while the
    // alarm is ringing. After completion it is too late for them, so the
    // follow-up reminder (and the hint on this page) only cover after-fard ones.
    String? sunnahHint;
    List<SunnahType> beforeSunnahs = const <SunnahType>[];
    final settings = ref.watch(settingsProvider).value;
    if (payload != null &&
        payload.kind == _AlarmKind.prayer &&
        payload.prayer != null &&
        settings != null &&
        settings.sunnahEnabled) {
      final entries = ref
          .watch(sunnahEntriesForDateProvider(payload.dateKey))
          .value;
      if (entries != null) {
        final completed = entries.keys.toSet();
        beforeSunnahs = SunnahCatalog.remainingBeforeFardForPrayer(
          payload.prayer!,
          settings,
          isFriday: isFriday,
          completed: completed,
        );
        final hint = SunnahCatalog.formatLinkedHint(
          SunnahCatalog.remainingAfterFardForPrayer(
            payload.prayer!,
            settings,
            isFriday: isFriday,
            completed: completed,
          ),
          isFriday: isFriday,
        );
        if (hint.isNotEmpty) sunnahHint = hint;
      }
    } else if (payload != null &&
        payload.kind == _AlarmKind.followup &&
        payload.prayer != null &&
        settings != null &&
        settings.sunnahEnabled) {
      final entries = ref
          .watch(sunnahEntriesForDateProvider(payload.dateKey))
          .value;
      if (entries != null) {
        final remaining = SunnahCatalog.remainingAfterFardForPrayer(
          payload.prayer!,
          settings,
          isFriday: isFriday,
          completed: entries.keys.toSet(),
        );
        if (remaining.isNotEmpty) {
          sunnahHint = remaining
              .map((type) => type.nameFor(isFriday: isFriday))
              .join(ArabicStrings.sunnahListSeparator);
        }
      }
    }

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                ScaleTransition(
                  scale: _pulse,
                  child: Container(
                    width: 132,
                    height: 132,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.primaryContainer,
                    ),
                    child: Icon(
                      Icons.mosque_rounded,
                      size: 72,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (sunnahHint != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    sunnahHint,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (beforeSunnahs.isNotEmpty)
                  AlarmBeforeSunnahChips(
                    sunnahs: beforeSunnahs,
                    isFriday: isFriday,
                    onLog: (sunnah) => ref
                        .read(todayProvider.notifier)
                        .toggleSunnah(sunnah, dateKey: payload!.dateKey),
                  ),
                const SizedBox(height: 8),
                Text(
                  clock,
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: theme.colorScheme.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 60),
                      backgroundColor: theme.colorScheme.primary,
                    ),
                    onPressed: _markPrayed,
                    icon: const Icon(Icons.check_circle_rounded),
                    label: Text(_doneLabel(payload, isFriday: isFriday)),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 54),
                    ),
                    onPressed: _snooze,
                    icon: const Icon(Icons.snooze_rounded),
                    label: Text(
                      ArabicStrings.alarmSnoozeButton.replaceFirst(
                        '%s',
                        _repeatInterval.toString(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int get _repeatInterval =>
      ref.read(settingsProvider).value?.repeatIntervalMinutes ?? 15;

  String _titleFor(_AlarmPayload? payload, {required bool isFriday}) {
    if (payload == null) return ArabicStrings.appName;
    switch (payload.kind) {
      case _AlarmKind.nafl:
        final name = payload.sunnah?.nameFor(isFriday: isFriday) ?? '';
        if (name.isEmpty) return ArabicStrings.appName;
        return ArabicStrings.notifSunnahTimedTitle.replaceFirst('%s', name);
      case _AlarmKind.followup:
        final prayer = payload.prayer;
        if (prayer == null) return ArabicStrings.appName;
        return ArabicStrings.notifSunnahFollowupTitle.replaceFirst(
          '%s',
          prayer.nameForDateKey(payload.dateKey),
        );
      case _AlarmKind.prayer:
        final prayer = payload.prayer;
        if (prayer == null) return ArabicStrings.appName;
        return ArabicStrings.alarmTimeFor.replaceFirst(
          '%s',
          prayer.nameForDateKey(payload.dateKey),
        );
    }
  }

  String _bodyFor(_AlarmPayload? payload, int reminderNumber) {
    if (payload == null || payload.slot == 0) return ArabicStrings.alarmBody;
    return ArabicStrings.alarmReminderNumber.replaceFirst(
      '%s',
      reminderNumber.toString(),
    );
  }

  String _doneLabel(_AlarmPayload? payload, {required bool isFriday}) {
    if (payload == null || payload.kind == _AlarmKind.prayer) {
      return ArabicStrings.alarmPrayedButton;
    }
    if (payload.kind == _AlarmKind.followup) {
      return ArabicStrings.alarmSunnahFollowupDoneButton;
    }
    final name = payload.sunnah?.nameFor(isFriday: isFriday) ?? '';
    return ArabicStrings.alarmSunnahDoneButton.replaceFirst('%s', name);
  }

  Future<void> _stopAlarm() async {
    try {
      await Alarm.stop(widget.alarm.id);
    } catch (_) {
      // Alarm may already be stopped.
    }
  }

  Future<void> _markPrayed() async {
    if (_handled) return;
    _handled = true;
    await _stopAlarm();
    final payload = _payload;
    if (payload != null) {
      try {
        await _completePayload(payload);
      } catch (_) {
        // Still close the screen if persistence fails.
      }
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _completePayload(_AlarmPayload payload) async {
    switch (payload.kind) {
      case _AlarmKind.prayer:
        final prayer = payload.prayer;
        if (prayer == null) return;
        await ref
            .read(todayProvider.notifier)
            .markDone(prayer, dateKey: payload.dateKey);
      case _AlarmKind.nafl:
        final sunnah = payload.sunnah;
        if (sunnah == null) return;
        final scheduler = ref.read(reminderSchedulerProvider);
        scheduler.markSunnahAlarmHandled(widget.alarm.id);
        final existing = await ref
            .read(sunnahRepositoryProvider)
            .getByDateKey(payload.dateKey);
        if (!existing.containsKey(sunnah)) {
          final settings =
              ref.read(settingsProvider).value ??
              await ref.read(settingsRepositoryProvider).getSettings();
          final rakahs =
              settings.sunnahDefaultRakahs[sunnah.dbKey] ?? sunnah.defaultRakahs;
          await ref
              .read(todayProvider.notifier)
              .setSunnahRakahs(sunnah, rakahs, dateKey: payload.dateKey);
        } else {
          await scheduler.cancelTimedNafl(payload.dateKey, sunnah);
          await scheduler.rescheduleAll();
        }
      case _AlarmKind.followup:
        final prayer = payload.prayer;
        if (prayer == null) return;
        final settings =
            ref.read(settingsProvider).value ??
            await ref.read(settingsRepositoryProvider).getSettings();
        final isFriday =
            DateKeys.fromDateKey(payload.dateKey).weekday == DateTime.friday;
        final completed =
            (await ref
                    .read(sunnahRepositoryProvider)
                    .getByDateKey(payload.dateKey))
                .keys
                .toSet();
        final remaining = SunnahCatalog.remainingAfterFardForPrayer(
          prayer,
          settings,
          isFriday: isFriday,
          completed: completed,
        );
        final now = DateTime.now();
        for (final type in remaining) {
          final rakahs =
              settings.sunnahDefaultRakahs[type.dbKey] ?? type.defaultRakahs;
          await ref
              .read(sunnahRepositoryProvider)
              .upsertRakahs(payload.dateKey, type, rakahs, now: now);
        }
        final scheduler = ref.read(reminderSchedulerProvider);
        await scheduler.cancelSunnahFollowup(payload.dateKey, prayer);
        if (remaining.contains(SunnahType.witr)) {
          await scheduler.cancelTimedNafl(payload.dateKey, SunnahType.witr);
        }
        scheduler.markSunnahAlarmHandled(widget.alarm.id);
        await scheduler.rescheduleAll(now: now);
        await ref.read(todayProvider.notifier).refresh();
        ref.invalidate(sunnahEntriesForDateProvider(payload.dateKey));
    }
  }

  Future<void> _snooze() async {
    if (_handled) return;
    _handled = true;
    await _stopAlarm();
    try {
      final payload = _payload;
      final scheduler = ref.read(reminderSchedulerProvider);
      if (payload != null && payload.kind != _AlarmKind.prayer) {
        scheduler.snoozeSunnahAlarm(
          widget.alarm.id,
          interval: Duration(minutes: _repeatInterval),
        );
      }
      await scheduler.rescheduleAll();
    } catch (_) {
      // Scheduling is best-effort.
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }
}

enum _AlarmKind { prayer, nafl, followup }

class _AlarmPayload {
  const _AlarmPayload({
    required this.kind,
    required this.dateKey,
    this.prayer,
    this.sunnah,
    this.slot = 0,
  });

  final _AlarmKind kind;
  final String dateKey;
  final PrayerType? prayer;
  final SunnahType? sunnah;
  final int slot;

  static _AlarmPayload? parse(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map) return null;
      final dateKey = decoded['dateKey'];
      if (dateKey is! String) return null;
      final action = decoded['action'];
      if (action == 'nafl_reminder') {
        final sunnahKey = decoded['sunnah'];
        if (sunnahKey is! String) return null;
        final sunnah = SunnahType.tryFromDbKey(sunnahKey);
        if (sunnah == null) return null;
        return _AlarmPayload(
          kind: _AlarmKind.nafl,
          dateKey: dateKey,
          sunnah: sunnah,
        );
      }
      final prayerKey = decoded['prayer'];
      if (prayerKey is! String) return null;
      final prayer = PrayerType.tryFromDbKey(prayerKey);
      if (prayer == null) return null;
      if (action == 'sunnah_followup') {
        return _AlarmPayload(
          kind: _AlarmKind.followup,
          dateKey: dateKey,
          prayer: prayer,
        );
      }
      return _AlarmPayload(
        kind: _AlarmKind.prayer,
        dateKey: dateKey,
        prayer: prayer,
        slot: (decoded['slot'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Unlogged Sunnahs that must still be done before the fard. They stay tappable
/// on the alarm screen so the user can log them before marking the prayer done.
class AlarmBeforeSunnahChips extends StatelessWidget {
  const AlarmBeforeSunnahChips({
    super.key,
    required this.sunnahs,
    required this.isFriday,
    required this.onLog,
  });

  final List<SunnahType> sunnahs;
  final bool isFriday;
  final Future<void> Function(SunnahType sunnah) onLog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        const SizedBox(height: 12),
        Text(
          ArabicStrings.alarmBeforePrayerSunnahs,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final sunnah in sunnahs)
              ActionChip(
                label: Text(sunnah.nameFor(isFriday: isFriday)),
                onPressed: () => onLog(sunnah),
              ),
          ],
        ),
      ],
    );
  }
}
