import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'package:muslim_pack/core/utils/month_names.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  test('Shami names cover all twelve Gregorian months', () {
    expect(GregorianMonthNames.shami, hasLength(12));
    expect(GregorianMonthNames.shamiName(1), 'كانون الثاني');
    expect(GregorianMonthNames.shamiName(6), 'حزيران');
    expect(GregorianMonthNames.shamiName(10), 'تشرين الأول');
    expect(GregorianMonthNames.shamiName(11), 'تشرين الثاني');
    expect(GregorianMonthNames.shamiName(12), 'كانون الأول');
  });

  test('name uses the selected style', () {
    expect(
      GregorianMonthNames.name(12, useShamiNames: true),
      'كانون الأول',
    );
    expect(
      GregorianMonthNames.name(12, useShamiNames: false),
      DateFormat.MMMM('ar').format(DateTime(2026, 12)),
    );
  });

  test('formatMonthYear replaces only the month name', () {
    final date = DateTime(2026, 12, 18);
    final expectedYear = DateFormat.y('ar').format(date);

    expect(
      GregorianMonthNames.formatMonthYear(date, useShamiNames: true),
      'كانون الأول $expectedYear',
    );
    expect(
      GregorianMonthNames.formatMonthYear(date, useShamiNames: false),
      '${DateFormat.MMMM('ar').format(date)} $expectedYear',
    );
  });

  test('formatFullDate keeps weekday and numbers from the Arabic locale', () {
    final date = DateTime(2026, 12, 18);
    final shami = GregorianMonthNames.formatFullDate(
      date,
      useShamiNames: true,
    );
    final arabized = GregorianMonthNames.formatFullDate(
      date,
      useShamiNames: false,
    );

    final prefix = '${DateFormat.EEEE('ar').format(date)}، '
        '${DateFormat.d('ar').format(date)} ';
    final suffix = ' ${DateFormat.y('ar').format(date)}';

    expect(shami, '$prefixكانون الأول$suffix');
    expect(arabized, startsWith(prefix));
    expect(arabized, endsWith(suffix));
    expect(arabized, contains(DateFormat.MMMM('ar').format(date)));
    expect(arabized, DateFormat('EEEE، d MMMM y', 'ar').format(date));
  });
}
