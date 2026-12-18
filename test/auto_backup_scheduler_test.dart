import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_pack/services/auto_backup_scheduler.dart';

void main() {
  group('nextMidnight', () {
    test('returns the next local midnight before midnight', () {
      expect(
        nextMidnight(DateTime(2026, 12, 18, 23, 59)),
        DateTime(2026, 12, 19),
      );
    });

    test('is strictly after now when called exactly at midnight', () {
      expect(
        nextMidnight(DateTime(2026, 12, 18)),
        DateTime(2026, 12, 19),
      );
    });

    test('returns tomorrow midnight just after midnight', () {
      expect(
        nextMidnight(DateTime(2026, 12, 18, 0, 1)),
        DateTime(2026, 12, 19),
      );
    });

    test('rolls over month and year boundaries', () {
      expect(
        nextMidnight(DateTime(2026, 12, 31, 23, 59, 59)),
        DateTime(2027, 1, 1),
      );
    });

    test('stays valid around DST transition dates', () {
      for (final now in [
        DateTime(2026, 3, 8, 23, 30),
        DateTime(2026, 3, 29, 23, 30),
        DateTime(2026, 10, 25, 23, 30),
        DateTime(2026, 11, 1, 23, 30),
      ]) {
        final next = nextMidnight(now);
        expect(next.isAfter(now), isTrue);
        expect(next.isUtc, isFalse);
        expect(next.hour, 0);
        expect(next.minute, 0);
        expect(next.second, 0);
        expect(next.day, now.day + 1);
      }
    });
  });
}
