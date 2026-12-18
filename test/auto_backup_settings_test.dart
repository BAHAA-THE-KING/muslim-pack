import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_pack/domain/models/app_settings.dart';

void main() {
  group('automatic backup settings', () {
    test('defaults are enabled and permission prompt not yet shown', () {
      final defaults = AppSettings.defaults();

      expect(defaults.autoBackupEnabled, isTrue);
      expect(defaults.autoBackupPermissionPromptShown, isFalse);
    });

    test('missing keys from old backups fall back to defaults', () {
      final map = AppSettings.defaults().toMap();
      map.remove('auto_backup_enabled');
      map.remove('auto_backup_permission_prompt_shown');

      final parsed = AppSettings.fromMap(map);

      expect(parsed.autoBackupEnabled, isTrue);
      expect(parsed.autoBackupPermissionPromptShown, isFalse);
    });

    test('copyWith / toMap / fromMap round-trip both fields', () {
      final custom = AppSettings.defaults().copyWith(
        autoBackupEnabled: false,
        autoBackupPermissionPromptShown: true,
      );

      final map = custom.toMap();
      expect(map['auto_backup_enabled'], 'false');
      expect(map['auto_backup_permission_prompt_shown'], 'true');

      final parsed = AppSettings.fromMap(map);
      expect(parsed.autoBackupEnabled, isFalse);
      expect(parsed.autoBackupPermissionPromptShown, isTrue);
    });
  });
}
