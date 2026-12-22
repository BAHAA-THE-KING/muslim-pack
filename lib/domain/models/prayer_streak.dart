import '../../core/utils/date_keys.dart';
import '../../services/prayer_time_service.dart';
import 'app_settings.dart';
import 'daily_prayer_entry.dart';
import 'enums.dart';

/// Current and best golden / silver fard-prayer streaks.
class PrayerStreakSummary {
  const PrayerStreakSummary({
    required this.goldCurrent,
    required this.goldBest,
    required this.silverCurrent,
    required this.silverBest,
    required this.silverPending,
    this.lastBreakReasonAr,
  });

  static const empty = PrayerStreakSummary(
    goldCurrent: 0,
    goldBest: 0,
    silverCurrent: 0,
    silverBest: 0,
    silverPending: false,
  );

  final int goldCurrent;
  final int goldBest;
  final int silverCurrent;
  final int silverBest;

  /// True when the latest silver slot is a timely Qada waiting on the next fard.
  final bool silverPending;
  final String? lastBreakReasonAr;
}

class _StreakSlot {
  const _StreakSlot({
    required this.dateKey,
    required this.prayer,
    required this.status,
    required this.window,
    this.completedAt,
  });

  final String dateKey;
  final PrayerType prayer;
  final PrayerStatus status;
  final ComputedPrayerWindow window;
  final DateTime? completedAt;

  bool get isSettled =>
      status == PrayerStatus.doneOnTime ||
      status == PrayerStatus.qadaDone ||
      status == PrayerStatus.missed;
}

/// Pure streak math over resolved fard slots. Counts prayers, not days.
class PrayerStreakCalculator {
  const PrayerStreakCalculator._();

  static PrayerStreakSummary compute({
    required AppSettings settings,
    required List<DailyPrayerEntry> entries,
    required DateTime now,
  }) {
    final startKey = settings.trackingStartDate;
    final todayKey = DateKeys.todayKey(now);
    if (startKey.compareTo(todayKey) > 0) return PrayerStreakSummary.empty;

    final timeService = PrayerTimeService(settings);
    final byKey = <String, DailyPrayerEntry>{
      for (final entry in entries)
        '${entry.dateKey}|${entry.prayer.dbKey}': entry,
    };
    final slots = <_StreakSlot>[];
    var cursor = DateKeys.fromDateKey(startKey);
    final lastDay = DateKeys.fromDateKey(todayKey);
    while (!cursor.isAfter(lastDay)) {
      final dateKey = DateKeys.toDateKey(cursor);
      final windows = timeService.windowsForDate(cursor);
      for (final prayer in PrayerType.values) {
        final entry = byKey['$dateKey|${prayer.dbKey}'];
        final window = windows[prayer]!;
        slots.add(
          _StreakSlot(
            dateKey: dateKey,
            prayer: prayer,
            status: entry?.status ?? _resolveMissing(window, now),
            window: window,
            completedAt: entry?.completedAt,
          ),
        );
      }
      cursor = cursor.add(const Duration(days: 1));
    }

    var goldRun = 0;
    var silverRun = 0;
    var goldBest = 0;
    var silverBest = 0;
    String? lastBreakReasonAr;

    for (var i = 0; i < slots.length; i++) {
      final slot = slots[i];
      if (!slot.isSettled) break;
      final effect = _effect(
        slots: slots,
        index: i,
        timeService: timeService,
        now: now,
      );
      if (effect.extendsGold) {
        goldRun++;
      } else {
        goldRun = 0;
      }
      if (effect.extendsSilver) {
        silverRun++;
      } else {
        silverRun = 0;
        lastBreakReasonAr = effect.breakReasonAr;
      }
      if (goldRun > goldBest) goldBest = goldRun;
      if (silverRun > silverBest) silverBest = silverRun;
    }

    var lastSettled = -1;
    for (var i = 0; i < slots.length; i++) {
      if (!slots[i].isSettled) break;
      lastSettled = i;
    }

    var goldCurrent = 0;
    var silverCurrent = 0;
    var silverPending = false;
    if (lastSettled >= 0) {
      for (var i = lastSettled; i >= 0; i--) {
        final effect = _effect(
          slots: slots,
          index: i,
          timeService: timeService,
          now: now,
        );
        if (!effect.extendsGold) break;
        goldCurrent++;
      }
      for (var i = lastSettled; i >= 0; i--) {
        final effect = _effect(
          slots: slots,
          index: i,
          timeService: timeService,
          now: now,
        );
        if (!effect.extendsSilver) break;
        silverCurrent++;
        if (i == lastSettled && slots[i].status == PrayerStatus.qadaDone) {
          silverPending = effect.silverPending;
        }
      }
    }

    return PrayerStreakSummary(
      goldCurrent: goldCurrent,
      goldBest: goldBest,
      silverCurrent: silverCurrent,
      silverBest: silverBest,
      silverPending: silverPending,
      lastBreakReasonAr: lastBreakReasonAr,
    );
  }

  static PrayerStatus _resolveMissing(
    ComputedPrayerWindow window,
    DateTime now,
  ) {
    if (now.isBefore(window.startAt)) return PrayerStatus.upcoming;
    if (now.isBefore(window.missedCutoffAt)) return PrayerStatus.activePending;
    return PrayerStatus.missed;
  }

  static _SlotEffect _effect({
    required List<_StreakSlot> slots,
    required int index,
    required PrayerTimeService timeService,
    required DateTime now,
  }) {
    final slot = slots[index];
    switch (slot.status) {
      case PrayerStatus.doneOnTime:
        return const _SlotEffect(extendsGold: true, extendsSilver: true);
      case PrayerStatus.missed:
        return const _SlotEffect(
          extendsGold: false,
          extendsSilver: false,
          breakReasonAr: 'انقطعت السلسلة بصلاة فائتة.',
        );
      case PrayerStatus.qadaDone:
        final silver = _silverQada(
          slots: slots,
          index: index,
          timeService: timeService,
          now: now,
        );
        return _SlotEffect(
          extendsGold: false,
          extendsSilver: silver.ok,
          silverPending: silver.pending,
          breakReasonAr: silver.ok
              ? 'الذهبي ينقطع بالقضاء، والفضي يستمر إذا اكتملت شروطه.'
              : 'القضاء لم يحقق شروط السلسلة الفضية.',
        );
      case PrayerStatus.upcoming:
      case PrayerStatus.activePending:
        return const _SlotEffect(extendsGold: false, extendsSilver: false);
    }
  }

  static _SilverQada _silverQada({
    required List<_StreakSlot> slots,
    required int index,
    required PrayerTimeService timeService,
    required DateTime now,
  }) {
    if (index == 0) return const _SilverQada(ok: false, pending: false);
    final slot = slots[index];
    final previous = slots[index - 1];
    if (previous.status != PrayerStatus.doneOnTime) {
      return const _SilverQada(ok: false, pending: false);
    }
    final completedAt = slot.completedAt;
    if (completedAt == null) {
      return const _SilverQada(ok: false, pending: false);
    }

    late final PrayerStatus nextStatus;
    late final ComputedPrayerWindow nextWindow;
    if (index + 1 < slots.length) {
      final next = slots[index + 1];
      nextStatus = next.status;
      nextWindow = next.window;
    } else {
      final nextDay = DateKeys.fromDateKey(slot.dateKey)
          .add(const Duration(days: 1));
      nextWindow = timeService.getWindow(
        DateKeys.toDateKey(nextDay),
        PrayerType.fajr,
      );
      nextStatus = _resolveMissing(nextWindow, now);
    }

    final inNextWindow =
        !completedAt.isBefore(nextWindow.startAt) &&
        completedAt.isBefore(nextWindow.missedCutoffAt);
    if (!inNextWindow) return const _SilverQada(ok: false, pending: false);

    if (nextStatus == PrayerStatus.doneOnTime) {
      return const _SilverQada(ok: true, pending: false);
    }
    if (nextStatus == PrayerStatus.upcoming ||
        nextStatus == PrayerStatus.activePending) {
      return const _SilverQada(ok: true, pending: true);
    }
    return const _SilverQada(ok: false, pending: false);
  }
}

class _SlotEffect {
  const _SlotEffect({
    required this.extendsGold,
    required this.extendsSilver,
    this.silverPending = false,
    this.breakReasonAr,
  });

  final bool extendsGold;
  final bool extendsSilver;
  final bool silverPending;
  final String? breakReasonAr;
}

class _SilverQada {
  const _SilverQada({required this.ok, required this.pending});

  final bool ok;
  final bool pending;
}
