import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_pack/domain/models/app_settings.dart';

void main() {
  group('Shami month names setting', () {
    test('is enabled by default', () {
      expect(AppSettings.defaults().useShamiMonthNames, isTrue);
      expect(AppSettings.defaultValues['use_shami_month_names'], 'true');
    });

    test('old backups without the key fall back to the default', () {
      final map = AppSettings.defaults().toMap();
      map.remove('use_shami_month_names');

      expect(AppSettings.fromMap(map).useShamiMonthNames, isTrue);
    });

    test('copyWith / toMap / fromMap round-trip the flag', () {
      final custom = AppSettings.defaults().copyWith(
        useShamiMonthNames: false,
      );

      expect(custom.toMap()['use_shami_month_names'], 'false');
      expect(AppSettings.fromMap(custom.toMap()).useShamiMonthNames, isFalse);
    });
  });
}
