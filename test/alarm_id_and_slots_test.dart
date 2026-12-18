import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_pack/core/utils/alarm_id.dart';
import 'package:muslim_pack/domain/models/enums.dart';

void main() {
  group('AlarmId', () {
    test('is deterministic, positive, and within the 32-bit ceiling', () {
      const dateKey = '2026-03-01';
      final id = AlarmId.build(dateKey, PrayerType.fajr, 0);

      expect(id, AlarmId.build(dateKey, PrayerType.fajr, 0));
      expect(id, greaterThanOrEqualTo(AlarmId.base));
      expect(id, greaterThan(0));
      expect(id, lessThanOrEqualTo(AlarmId.maxValue));
    });

    test('varies per day, prayer, and slot', () {
      const dateKey = '2026-03-01';
      final baseline = AlarmId.build(dateKey, PrayerType.fajr, 0);

      expect(baseline, isNot(AlarmId.build(dateKey, PrayerType.fajr, 1)));
      expect(baseline, isNot(AlarmId.build(dateKey, PrayerType.dhuhr, 0)));
      expect(baseline, isNot(AlarmId.build('2026-03-02', PrayerType.fajr, 0)));
    });

    test('reserves slot 99 for the pre-adhan reminder', () {
      const dateKey = '2026-03-01';
      final preReminder = AlarmId.build(
        dateKey,
        PrayerType.isha,
        AlarmId.preReminderSlot,
      );

      expect(preReminder, isNot(AlarmId.build(
        dateKey,
        PrayerType.isha,
        AlarmId.maxPeriodicSlots,
      )));
      expect(preReminder, greaterThanOrEqualTo(AlarmId.base));
      expect(preReminder, lessThanOrEqualTo(AlarmId.maxValue));
    });

    test('stays positive for dates before the epoch', () {
      final id = AlarmId.build('2024-01-01', PrayerType.maghrib, 3);
      expect(id, greaterThan(0));
      expect(id, lessThanOrEqualTo(AlarmId.maxValue));
    });

    test('every periodic slot avoids cross-prayer collisions', () {
      const dateKey = '2026-12-08';
      final seen = <int>{};

      for (final prayer in PrayerType.values) {
        expect(AlarmId.maxSlotFor(prayer), AlarmId.maxPeriodicSlots);
        for (var slot = 0; slot <= AlarmId.maxSlotFor(prayer); slot++) {
          final id = AlarmId.build(dateKey, prayer, slot);
          expect(id, greaterThan(0));
          expect(id, lessThanOrEqualTo(AlarmId.maxValue));
          expect(seen.add(id), isTrue, reason: 'duplicate id $id');
        }
      }
    });

    test('follow-up and timed Nafl ids stay in separate ranges', () {
      const dateKey = '2026-12-08';
      final seen = <int>{};

      for (final prayer in PrayerType.values) {
        for (var slot = 0;
            slot <= AlarmId.maxSlotFor(prayer);
            slot++) {
          seen.add(AlarmId.build(dateKey, prayer, slot));
        }
        seen.add(AlarmId.build(dateKey, prayer, AlarmId.preReminderSlot));

        final followup = AlarmId.followup(dateKey, prayer);
        expect(followup, greaterThanOrEqualTo(AlarmId.followupBase));
        expect(followup, lessThan(AlarmId.timedNaflBase));
        expect(followup, lessThanOrEqualTo(AlarmId.maxValue));
        expect(seen.add(followup), isTrue, reason: 'duplicate $followup');
      }

      for (var timedIndex = 0; timedIndex < 4; timedIndex++) {
        final timed = AlarmId.timedNafl(dateKey, timedIndex);
        expect(timed, greaterThanOrEqualTo(AlarmId.timedNaflBase));
        expect(timed, lessThanOrEqualTo(AlarmId.maxValue));
        expect(seen.add(timed), isTrue, reason: 'duplicate $timed');
      }
    });

    test('Sunnah ids vary by day and index without collisions', () {
      final ids = <int>{
        for (final dateKey in ['2026-12-08', '2026-12-09'])
          for (final prayer in PrayerType.values)
            AlarmId.followup(dateKey, prayer),
        for (final dateKey in ['2026-12-08', '2026-12-09'])
          for (var i = 0; i < 4; i++) AlarmId.timedNafl(dateKey, i),
      };
      expect(ids.length, 2 * (PrayerType.values.length + 4));
    });
  });
}
