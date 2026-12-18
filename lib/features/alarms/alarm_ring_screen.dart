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
    final prayerName = payload == null
        ? ''
        : payload.prayer.nameForDateKey(payload.dateKey);
    final title = prayerName.isEmpty
        ? ArabicStrings.appName
        : ArabicStrings.alarmTimeFor.replaceFirst('%s', prayerName);
    final reminderNumber = (payload?.slot ?? 0) + 1;
    final clock = DateFormat.Hm('ar').format(_now);

    String? sunnahHint;
    final settings = ref.watch(settingsProvider).value;
    if (payload != null && settings != null && settings.sunnahEnabled) {
      final entries = ref
          .watch(sunnahEntriesForDateProvider(payload.dateKey))
          .value;
      if (entries != null) {
        final isFriday =
            DateKeys.fromDateKey(payload.dateKey).weekday == DateTime.friday;
        final remaining = SunnahCatalog.remainingLinkedForPrayer(
          payload.prayer,
          settings,
          isFriday: isFriday,
          completed: entries.keys.toSet(),
        );
        final hint = SunnahCatalog.formatLinkedHint(
          remaining,
          isFriday: isFriday,
        );
        if (hint.isNotEmpty) sunnahHint = hint;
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
                  payload == null || payload.slot == 0
                      ? ArabicStrings.alarmBody
                      : ArabicStrings.alarmReminderNumber.replaceFirst(
                          '%s',
                          reminderNumber.toString(),
                        ),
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
                    label: const Text(ArabicStrings.alarmPrayedButton),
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
        await ref
            .read(todayProvider.notifier)
            .markDone(payload.prayer, dateKey: payload.dateKey);
      } catch (_) {
        // Still close the screen if persistence fails.
      }
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _snooze() async {
    if (_handled) return;
    _handled = true;
    await _stopAlarm();
    try {
      await ref.read(reminderSchedulerProvider).rescheduleAll();
    } catch (_) {
      // Scheduling is best-effort.
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }
}

class _AlarmPayload {
  const _AlarmPayload({
    required this.dateKey,
    required this.prayer,
    required this.slot,
  });

  final String dateKey;
  final PrayerType prayer;
  final int slot;

  static _AlarmPayload? parse(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map) return null;
      final dateKey = decoded['dateKey'];
      final prayerKey = decoded['prayer'];
      if (dateKey is! String || prayerKey is! String) return null;
      final prayer = PrayerType.tryFromDbKey(prayerKey);
      if (prayer == null) return null;
      return _AlarmPayload(
        dateKey: dateKey,
        prayer: prayer,
        slot: (decoded['slot'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }
}
