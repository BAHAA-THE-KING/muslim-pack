import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/domain/models/enums.dart';
import 'package:muslim_pack/services/prayer_reconciliation_service.dart';

void main() {
  const friday = '2026-12-18';
  const thursday = '2026-12-17';

  group('Friday prayer display name', () {
    test('Dhuhr becomes Jumu\'ah on Friday', () {
      expect(
        PrayerType.dhuhr.nameFor(isFriday: true),
        ArabicStrings.fridayPrayer,
      );
      expect(
        PrayerType.dhuhr.nameForDateKey(friday),
        ArabicStrings.fridayPrayer,
      );
    });

    test('Dhuhr keeps its normal name on other days', () {
      expect(PrayerType.dhuhr.nameFor(), ArabicStrings.dhuhr);
      expect(PrayerType.dhuhr.nameFor(isFriday: false), ArabicStrings.dhuhr);
      expect(PrayerType.dhuhr.nameForDateKey(thursday), ArabicStrings.dhuhr);
    });

    test('other prayers are unchanged on Fridays', () {
      for (final prayer in PrayerType.values) {
        if (prayer == PrayerType.dhuhr) continue;
        expect(prayer.nameFor(isFriday: true), prayer.nameAr);
        expect(prayer.nameForDateKey(friday), prayer.nameAr);
      }
    });

    test('identity fields are untouched', () {
      expect(PrayerType.dhuhr.dbKey, 'dhuhr');
      expect(PrayerType.dhuhr.rakahs, 4);
      expect(PrayerType.fromDbKey('dhuhr'), PrayerType.dhuhr);
    });

    test('alarm title follows the day', () {
      expect(
        alarmTitle(PrayerType.dhuhr, dateKey: friday),
        ArabicStrings.alarmTimeFor.replaceFirst(
          '%s',
          ArabicStrings.fridayPrayer,
        ),
      );
      expect(
        alarmTitle(PrayerType.dhuhr, dateKey: thursday),
        ArabicStrings.alarmTimeFor.replaceFirst('%s', ArabicStrings.dhuhr),
      );
      expect(
        alarmTitle(PrayerType.dhuhr),
        ArabicStrings.alarmTimeFor.replaceFirst('%s', ArabicStrings.dhuhr),
      );
    });
  });
}
