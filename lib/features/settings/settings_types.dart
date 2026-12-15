import 'package:flutter/material.dart';

import '../../core/constants/arabic_strings.dart';

/// The five destinations reachable from the settings hub.
enum SettingsPage { appearance, prayer, sunnah, backup, health }

extension SettingsPageInfo on SettingsPage {
  String get titleAr => switch (this) {
    SettingsPage.appearance => ArabicStrings.appearanceCard,
    SettingsPage.prayer => ArabicStrings.prayerSettingsCard,
    SettingsPage.sunnah => ArabicStrings.sunnahCard,
    SettingsPage.backup => ArabicStrings.backupCardShort,
    SettingsPage.health => ArabicStrings.healthCard,
  };

  /// Slightly shorter variant used by the hub rows, where the AppBar has no
  /// room-saving constraints.
  String get hubTitleAr => switch (this) {
    SettingsPage.backup => ArabicStrings.backupCardHub,
    SettingsPage.health => ArabicStrings.healthCardHub,
    _ => titleAr,
  };

  IconData get icon => switch (this) {
    SettingsPage.appearance => Icons.palette_rounded,
    SettingsPage.prayer => Icons.mosque_rounded,
    SettingsPage.sunnah => Icons.auto_awesome_rounded,
    SettingsPage.backup => Icons.backup_rounded,
    SettingsPage.health => Icons.health_and_safety_rounded,
  };
}
