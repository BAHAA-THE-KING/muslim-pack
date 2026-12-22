import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_pack/core/utils/date_keys.dart';
import 'package:muslim_pack/domain/models/app_settings.dart';
import 'package:muslim_pack/domain/models/daily_prayer_entry.dart';
import 'package:muslim_pack/domain/models/enums.dart';
import 'package:muslim_pack/domain/models/prayer_streak.dart';
import 'package:muslim_pack/services/prayer_time_service.dart';

void main() {
  final settings = AppSettings.defaults().copyWith(
    trackingStartDate: '2026-06-11',
    onboarded: true,
  );
  final times = PrayerTimeService(settings);

  DailyPrayerEntry entry({
    required String dateKey,
    required PrayerType prayer,
    required PrayerStatus status,
    DateTime? completedAt,
  }) {
    final window = times.getWindow(dateKey, prayer);
    return DailyPrayerEntry(
      dateKey: dateKey,
      prayer: prayer,
      status: status,
      scheduledAt: window.startAt,
      windowEndAt: window.missedCutoffAt,
      completedAt: completedAt,
      updatedAt: completedAt ?? window.startAt,
    );
  }

  DailyPrayerEntry onTime(String dateKey, PrayerType prayer) {
    final window = times.getWindow(dateKey, prayer);
    return entry(
      dateKey: dateKey,
      prayer: prayer,
      status: PrayerStatus.doneOnTime,
      completedAt: window.startAt.add(const Duration(minutes: 8)),
    );
  }

  DailyPrayerEntry qada(
    String dateKey,
    PrayerType prayer, {
    required DateTime completedAt,
  }) {
    return entry(
      dateKey: dateKey,
      prayer: prayer,
      status: PrayerStatus.qadaDone,
      completedAt: completedAt,
    );
  }

  List<DailyPrayerEntry> onTimeDay(String dateKey) => [
    for (final prayer in PrayerType.values) onTime(dateKey, prayer),
  ];

  PrayerStreakSummary compute(List<DailyPrayerEntry> entries, DateTime now) {
    return PrayerStreakCalculator.compute(
      settings: settings,
      entries: entries,
      now: now,
    );
  }

  DateTime after(String dateKey, PrayerType prayer) {
    return times
        .getWindow(dateKey, prayer)
        .startAt
        .add(const Duration(minutes: 20));
  }

  test('gold grows across midnight from Isha into the next Fajr', () {
    final now = after('2026-06-12', PrayerType.fajr);
    final summary = compute([
      ...onTimeDay('2026-06-11'),
      onTime('2026-06-12', PrayerType.fajr),
    ], now);

    expect(summary.goldCurrent, 6);
    expect(summary.silverCurrent, 6);
    expect(summary.goldBest, 6);
  });

  test('late on-time correction still extends gold', () {
    final fajr = times.getWindow('2026-06-11', PrayerType.fajr);
    final now = after('2026-06-11', PrayerType.dhuhr);
    final summary = compute([
      entry(
        dateKey: '2026-06-11',
        prayer: PrayerType.fajr,
        status: PrayerStatus.doneOnTime,
        completedAt: fajr.missedCutoffAt.add(const Duration(hours: 2)),
      ),
      onTime('2026-06-11', PrayerType.dhuhr),
    ], now);

    expect(summary.goldCurrent, 2);
    expect(summary.silverCurrent, 2);
  });

  test('silver accepts one sandwiched timely Qada and gold resets', () {
    final asr = times.getWindow('2026-06-11', PrayerType.asr);
    final now = after('2026-06-11', PrayerType.asr);
    final summary = compute([
      onTime('2026-06-11', PrayerType.fajr),
      qada(
        '2026-06-11',
        PrayerType.dhuhr,
        completedAt: asr.startAt.add(const Duration(minutes: 5)),
      ),
      onTime('2026-06-11', PrayerType.asr),
    ], now);

    expect(summary.goldCurrent, 1);
    expect(summary.goldBest, 1);
    expect(summary.silverCurrent, 3);
    expect(summary.silverBest, 3);
    expect(summary.silverPending, isFalse);
  });

  test('silver rejects a Qada whose previous prayer was also Qada', () {
    final asr = times.getWindow('2026-06-11', PrayerType.asr);
    final maghrib = times.getWindow('2026-06-11', PrayerType.maghrib);
    final now = after('2026-06-11', PrayerType.maghrib);
    final summary = compute([
      onTime('2026-06-11', PrayerType.fajr),
      qada(
        '2026-06-11',
        PrayerType.dhuhr,
        completedAt: asr.startAt.add(const Duration(minutes: 4)),
      ),
      qada(
        '2026-06-11',
        PrayerType.asr,
        completedAt: maghrib.startAt.add(const Duration(minutes: 4)),
      ),
      onTime('2026-06-11', PrayerType.maghrib),
    ], now);

    expect(summary.silverCurrent, 1);
    expect(summary.goldCurrent, 1);
  });

  test('silver rejects a Qada whose next prayer was missed', () {
    final asr = times.getWindow('2026-06-11', PrayerType.asr);
    final now = after('2026-06-11', PrayerType.maghrib);
    final summary = compute([
      onTime('2026-06-11', PrayerType.fajr),
      qada(
        '2026-06-11',
        PrayerType.dhuhr,
        completedAt: asr.startAt.add(const Duration(minutes: 4)),
      ),
    ], now);

    expect(summary.silverCurrent, 0);
    expect(summary.goldCurrent, 0);
  });

  test('silver rejects a Qada whose next prayer is also Qada', () {
    final asr = times.getWindow('2026-06-11', PrayerType.asr);
    final maghrib = times.getWindow('2026-06-11', PrayerType.maghrib);
    final now = after('2026-06-11', PrayerType.maghrib);
    final summary = compute([
      onTime('2026-06-11', PrayerType.fajr),
      qada(
        '2026-06-11',
        PrayerType.dhuhr,
        completedAt: asr.startAt.add(const Duration(minutes: 4)),
      ),
      qada(
        '2026-06-11',
        PrayerType.asr,
        completedAt: maghrib.startAt.add(const Duration(minutes: 4)),
      ),
    ], now);

    expect(summary.silverCurrent, 0);
  });

  test('silver rejects a Qada completed after the next window ended', () {
    final maghrib = times.getWindow('2026-06-11', PrayerType.maghrib);
    final now = after('2026-06-11', PrayerType.asr);
    final summary = compute([
      onTime('2026-06-11', PrayerType.fajr),
      qada(
        '2026-06-11',
        PrayerType.dhuhr,
        completedAt: maghrib.startAt.add(const Duration(minutes: 4)),
      ),
      onTime('2026-06-11', PrayerType.asr),
    ], now);

    expect(summary.silverCurrent, 1);
    expect(summary.goldCurrent, 1);
  });

  test('silver rejects a Qada as the first tracked prayer', () {
    final dhuhr = times.getWindow('2026-06-11', PrayerType.dhuhr);
    final now = after('2026-06-11', PrayerType.dhuhr);
    final summary = compute([
      qada(
        '2026-06-11',
        PrayerType.fajr,
        completedAt: dhuhr.startAt.add(const Duration(minutes: 4)),
      ),
      onTime('2026-06-11', PrayerType.dhuhr),
    ], now);

    expect(summary.silverCurrent, 1);
    expect(summary.goldCurrent, 1);
  });

  test('silver stays pending while the next prayer is still open', () {
    final asr = times.getWindow('2026-06-11', PrayerType.asr);
    final now = asr.startAt.add(const Duration(minutes: 15));
    final summary = compute([
      onTime('2026-06-11', PrayerType.fajr),
      qada(
        '2026-06-11',
        PrayerType.dhuhr,
        completedAt: asr.startAt.add(const Duration(minutes: 5)),
      ),
    ], now);

    expect(summary.silverCurrent, 2);
    expect(summary.silverPending, isTrue);
    expect(summary.goldCurrent, 0);

    final confirmed = compute([
      onTime('2026-06-11', PrayerType.fajr),
      qada(
        '2026-06-11',
        PrayerType.dhuhr,
        completedAt: asr.startAt.add(const Duration(minutes: 5)),
      ),
      onTime('2026-06-11', PrayerType.asr),
    ], after('2026-06-11', PrayerType.asr));
    expect(confirmed.silverCurrent, 3);
    expect(confirmed.silverPending, isFalse);

    final broken = compute([
      onTime('2026-06-11', PrayerType.fajr),
      qada(
        '2026-06-11',
        PrayerType.dhuhr,
        completedAt: asr.startAt.add(const Duration(minutes: 5)),
      ),
    ], after('2026-06-11', PrayerType.maghrib));
    expect(broken.silverCurrent, 0);
    expect(broken.silverPending, isFalse);
  });

  test('an active pending prayer does not reset the current streak', () {
    final now = times
        .getWindow('2026-06-11', PrayerType.dhuhr)
        .startAt
        .add(const Duration(minutes: 10));
    final summary = compute([onTime('2026-06-11', PrayerType.fajr)], now);

    expect(summary.goldCurrent, 1);
    expect(summary.silverCurrent, 1);
  });

  test('best streaks survive a later break', () {
    final now = after('2026-06-11', PrayerType.maghrib);
    final summary = compute([
      onTime('2026-06-11', PrayerType.fajr),
      onTime('2026-06-11', PrayerType.dhuhr),
    ], now);

    expect(summary.goldBest, 2);
    expect(summary.silverBest, 2);
    expect(summary.goldCurrent, 0);
    expect(summary.silverCurrent, 0);
  });

  test('undoing a doneOnTime row recomputes the streak', () {
    final now = after('2026-06-11', PrayerType.asr);
    final before = compute([
      onTime('2026-06-11', PrayerType.fajr),
      onTime('2026-06-11', PrayerType.dhuhr),
    ], now);
    expect(before.goldCurrent, 2);

    final afterUndo = compute([onTime('2026-06-11', PrayerType.fajr)], now);
    expect(afterUndo.goldCurrent, 0);
    expect(afterUndo.goldBest, 1);
  });

  test('legacy qada without completedAt cannot keep silver', () {
    final now = after('2026-06-11', PrayerType.asr);
    final summary = compute([
      onTime('2026-06-11', PrayerType.fajr),
      entry(
        dateKey: '2026-06-11',
        prayer: PrayerType.dhuhr,
        status: PrayerStatus.qadaDone,
      ),
      onTime('2026-06-11', PrayerType.asr),
    ], now);

    expect(summary.silverCurrent, 1);
  });

  test('history before tracking start is ignored', () {
    final earlier = settings.copyWith(trackingStartDate: '2026-06-12');
    final now = after('2026-06-12', PrayerType.fajr);
    final summary = PrayerStreakCalculator.compute(
      settings: earlier,
      entries: [
        ...onTimeDay('2026-06-11'),
        onTime('2026-06-12', PrayerType.fajr),
      ],
      now: now,
    );
    expect(summary.goldCurrent, 1);
  });

  test('Isha stays on its own date key after midnight', () {
    final fajr = times.getWindow('2026-06-12', PrayerType.fajr);
    final now = fajr.startAt.subtract(const Duration(minutes: 20));
    final summary = compute([...onTimeDay('2026-06-11')], now);

    expect(DateKeys.toDateKey(now), '2026-06-12');
    expect(summary.goldCurrent, 5);
  });
}
