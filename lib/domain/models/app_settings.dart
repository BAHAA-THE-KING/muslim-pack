import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/theme/theme_presets.dart';
import '../../core/utils/date_keys.dart';
import 'enums.dart';
import 'hero_scene_style.dart';

/// Immutable, persisted application settings.
class AppSettings {
  const AppSettings({
    required this.onboarded,
    required this.trackingStartDate,
    required this.latitude,
    required this.longitude,
    required this.locationName,
    required this.calculationMethod,
    required this.madhab,
    required this.prayerAdjustments,
    required this.repeatIntervalMinutes,
    required this.preReminderMinutes,
    required this.fajrCutoffMode,
    required this.ishaNagCutoffMode,
    required this.maxRepeatsPerPrayer,
    required this.prayerAlertModes,
    required this.strictAlarmClockNotifications,
    required this.customAlarmAudioPath,
    required this.themeSeedHex,
    required this.themePresetId,
    required this.themeMode,
    required this.hijriOffsetDays,
    required this.lastBackupAt,
    required this.heroSceneStyle,
    required this.heroSceneAnimated,
    required this.sunnahEnabled,
    required this.sunnahShowNonConfirmed,
    required this.sunnahShowDailyNawafilCard,
    required this.sunnahShowWitrAfterIsha,
    required this.sunnahRemindDuha,
    required this.sunnahRemindWitr,
    required this.sunnahRemindQiyam,
    required this.sunnahReminderAlarm,
    required this.sunnahDisabledKeys,
    required this.sunnahDefaultRakahs,
    required this.calendarTierStylesEnabled,
    required this.autoBackupEnabled,
    required this.autoBackupPermissionPromptShown,
    required this.useShamiMonthNames,
  });

  final bool onboarded;
  final String trackingStartDate;
  final double latitude;
  final double longitude;
  final String locationName;
  final String calculationMethod;
  final String madhab;
  final Map<PrayerType, int> prayerAdjustments;
  final int repeatIntervalMinutes;
  final int preReminderMinutes;
  final FajrCutoffMode fajrCutoffMode;
  final IshaNagCutoffMode ishaNagCutoffMode;
  final int maxRepeatsPerPrayer;
  final Map<PrayerType, PrayerAlertMode> prayerAlertModes;
  final bool strictAlarmClockNotifications;
  final String customAlarmAudioPath;
  final String themeSeedHex;
  final String themePresetId;
  final String themeMode;
  final int hijriOffsetDays;
  final String lastBackupAt;
  final HeroSceneStyle heroSceneStyle;
  final bool heroSceneAnimated;
  final bool sunnahEnabled;
  final bool sunnahShowNonConfirmed;
  final bool sunnahShowDailyNawafilCard;
  final bool sunnahShowWitrAfterIsha;
  final bool sunnahRemindDuha;
  final bool sunnahRemindWitr;
  final bool sunnahRemindQiyam;

  /// When true, Sunnah reminders ring the full-screen alarm instead of a
  /// notification. Defaults off so existing installs keep notifications.
  final bool sunnahReminderAlarm;
  final Set<String> sunnahDisabledKeys;
  final Map<String, int> sunnahDefaultRakahs;
  final bool calendarTierStylesEnabled;
  final bool autoBackupEnabled;
  final bool autoBackupPermissionPromptShown;

  /// Use Levantine month names (كانون الأول) instead of the transliterated
  /// `ar` locale names (ديسمبر).
  final bool useShamiMonthNames;

  static Map<PrayerType, int> defaultAdjustments() => {
    for (final prayer in PrayerType.values) prayer: 0,
  };

  static Map<PrayerType, PrayerAlertMode> defaultAlertModes() => {
    PrayerType.fajr: PrayerAlertMode.fullscreenAlarm,
    PrayerType.dhuhr: PrayerAlertMode.notification,
    PrayerType.asr: PrayerAlertMode.notification,
    PrayerType.maghrib: PrayerAlertMode.notification,
    PrayerType.isha: PrayerAlertMode.notification,
  };

  factory AppSettings.defaults({DateTime? now}) {
    return AppSettings(
      onboarded: false,
      trackingStartDate: DateKeys.todayKey(now),
      latitude: 21.4225,
      longitude: 39.8262,
      locationName: 'مكة المكرمة',
      calculationMethod: 'umm_al_qura',
      madhab: 'shafi',
      prayerAdjustments: defaultAdjustments(),
      repeatIntervalMinutes: 15,
      preReminderMinutes: 0,
      fajrCutoffMode: FajrCutoffMode.sunrise,
      ishaNagCutoffMode: IshaNagCutoffMode.islamicMidnight,
      maxRepeatsPerPrayer: 0,
      prayerAlertModes: defaultAlertModes(),
      strictAlarmClockNotifications: false,
      customAlarmAudioPath: '',
      themeSeedHex: ThemePresets.colorToHex(
        ThemePresets.byId('emerald').seedColor,
      ),
      themePresetId: 'emerald',
      themeMode: 'system',
      hijriOffsetDays: 0,
      lastBackupAt: '',
      heroSceneStyle: HeroSceneStyle.dayCycle,
      heroSceneAnimated: true,
      sunnahEnabled: true,
      sunnahShowNonConfirmed: false,
      sunnahShowDailyNawafilCard: true,
      sunnahShowWitrAfterIsha: true,
      sunnahRemindDuha: true,
      sunnahRemindWitr: true,
      sunnahRemindQiyam: true,
      sunnahReminderAlarm: false,
      sunnahDisabledKeys: const <String>{},
      sunnahDefaultRakahs: const <String, int>{},
      calendarTierStylesEnabled: true,
      autoBackupEnabled: true,
      autoBackupPermissionPromptShown: false,
      useShamiMonthNames: true,
    );
  }

  /// Keys as stored in the `app_settings` table.
  static const Map<String, String> defaultValues = {
    'onboarded': 'false',
    'tracking_start_date': '2026-12-08',
    'latitude': '21.4225',
    'longitude': '39.8262',
    'location_name': 'مكة المكرمة',
    'calculation_method': 'umm_al_qura',
    'madhab': 'shafi',
    'prayer_adjustments_json':
        '{"fajr":0,"dhuhr":0,"asr":0,"maghrib":0,"isha":0}',
    'repeat_interval_minutes': '15',
    'pre_reminder_minutes': '0',
    'fajr_cutoff_mode': 'sunrise',
    'isha_nag_cutoff_mode': 'islamic_midnight',
    'max_repeats_per_prayer': '0',
    'prayer_alert_modes_json':
        '{"fajr":"fullscreen_alarm","dhuhr":"notification","asr":"notification","maghrib":"notification","isha":"notification"}',
    'strict_alarm_clock_notifications': 'false',
    'custom_alarm_audio_path': '',
    'theme_seed_hex': '#0F766E',
    'theme_preset_id': 'emerald',
    'theme_mode': 'system',
    'hijri_offset_days': '0',
    'last_backup_at': '',
    'hero_scene_style': 'day_cycle',
    'hero_scene_animated': 'true',
    'sunnah_enabled': 'true',
    'sunnah_show_non_confirmed': 'false',
    'sunnah_show_daily_nawafil_card': 'true',
    'sunnah_show_witr_after_isha': 'true',
    'sunnah_remind_duha': 'true',
    'sunnah_remind_witr': 'true',
    'sunnah_remind_qiyam': 'true',
    'sunnah_reminder_alarm': 'false',
    'sunnah_disabled_keys_json': '[]',
    'sunnah_default_rakahs_json': '{}',
    'calendar_tier_styles_enabled': 'true',
    'auto_backup_enabled': 'true',
    'auto_backup_permission_prompt_shown': 'false',
    'use_shami_month_names': 'true',
  };

  Color get seedColor => ThemePresets.hexToColor(themeSeedHex);

  ThemeMode get materialThemeMode {
    switch (themeMode) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  AppSettings copyWith({
    bool? onboarded,
    String? trackingStartDate,
    double? latitude,
    double? longitude,
    String? locationName,
    String? calculationMethod,
    String? madhab,
    Map<PrayerType, int>? prayerAdjustments,
    int? repeatIntervalMinutes,
    int? preReminderMinutes,
    FajrCutoffMode? fajrCutoffMode,
    IshaNagCutoffMode? ishaNagCutoffMode,
    int? maxRepeatsPerPrayer,
    Map<PrayerType, PrayerAlertMode>? prayerAlertModes,
    bool? strictAlarmClockNotifications,
    String? customAlarmAudioPath,
    String? themeSeedHex,
    String? themePresetId,
    String? themeMode,
    int? hijriOffsetDays,
    String? lastBackupAt,
    HeroSceneStyle? heroSceneStyle,
    bool? heroSceneAnimated,
    bool? sunnahEnabled,
    bool? sunnahShowNonConfirmed,
    bool? sunnahShowDailyNawafilCard,
    bool? sunnahShowWitrAfterIsha,
    bool? sunnahRemindDuha,
    bool? sunnahRemindWitr,
    bool? sunnahRemindQiyam,
    bool? sunnahReminderAlarm,
    Set<String>? sunnahDisabledKeys,
    Map<String, int>? sunnahDefaultRakahs,
    bool? calendarTierStylesEnabled,
    bool? autoBackupEnabled,
    bool? autoBackupPermissionPromptShown,
    bool? useShamiMonthNames,
  }) {
    return AppSettings(
      onboarded: onboarded ?? this.onboarded,
      trackingStartDate: trackingStartDate ?? this.trackingStartDate,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationName: locationName ?? this.locationName,
      calculationMethod: calculationMethod ?? this.calculationMethod,
      madhab: madhab ?? this.madhab,
      prayerAdjustments: prayerAdjustments ?? this.prayerAdjustments,
      repeatIntervalMinutes:
          repeatIntervalMinutes ?? this.repeatIntervalMinutes,
      preReminderMinutes: preReminderMinutes ?? this.preReminderMinutes,
      fajrCutoffMode: fajrCutoffMode ?? this.fajrCutoffMode,
      ishaNagCutoffMode: ishaNagCutoffMode ?? this.ishaNagCutoffMode,
      maxRepeatsPerPrayer:
          maxRepeatsPerPrayer ?? this.maxRepeatsPerPrayer,
      prayerAlertModes: prayerAlertModes ?? this.prayerAlertModes,
      strictAlarmClockNotifications:
          strictAlarmClockNotifications ?? this.strictAlarmClockNotifications,
      customAlarmAudioPath:
          customAlarmAudioPath ?? this.customAlarmAudioPath,
      themeSeedHex: themeSeedHex ?? this.themeSeedHex,
      themePresetId: themePresetId ?? this.themePresetId,
      themeMode: themeMode ?? this.themeMode,
      hijriOffsetDays: hijriOffsetDays ?? this.hijriOffsetDays,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
      heroSceneStyle: heroSceneStyle ?? this.heroSceneStyle,
      heroSceneAnimated: heroSceneAnimated ?? this.heroSceneAnimated,
      sunnahEnabled: sunnahEnabled ?? this.sunnahEnabled,
      sunnahShowNonConfirmed:
          sunnahShowNonConfirmed ?? this.sunnahShowNonConfirmed,
      sunnahShowDailyNawafilCard:
          sunnahShowDailyNawafilCard ?? this.sunnahShowDailyNawafilCard,
      sunnahShowWitrAfterIsha:
          sunnahShowWitrAfterIsha ?? this.sunnahShowWitrAfterIsha,
      sunnahRemindDuha: sunnahRemindDuha ?? this.sunnahRemindDuha,
      sunnahRemindWitr: sunnahRemindWitr ?? this.sunnahRemindWitr,
      sunnahRemindQiyam: sunnahRemindQiyam ?? this.sunnahRemindQiyam,
      sunnahReminderAlarm: sunnahReminderAlarm ?? this.sunnahReminderAlarm,
      sunnahDisabledKeys: sunnahDisabledKeys ?? this.sunnahDisabledKeys,
      sunnahDefaultRakahs:
          sunnahDefaultRakahs ?? this.sunnahDefaultRakahs,
      calendarTierStylesEnabled:
          calendarTierStylesEnabled ?? this.calendarTierStylesEnabled,
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      autoBackupPermissionPromptShown:
          autoBackupPermissionPromptShown ??
          this.autoBackupPermissionPromptShown,
      useShamiMonthNames: useShamiMonthNames ?? this.useShamiMonthNames,
    );
  }

  Map<String, String> toMap() {
    return <String, String>{
      'onboarded': onboarded.toString(),
      'tracking_start_date': trackingStartDate,
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
      'location_name': locationName,
      'calculation_method': calculationMethod,
      'madhab': madhab,
      'prayer_adjustments_json': jsonEncode({
        for (final entry in prayerAdjustments.entries)
          entry.key.dbKey: entry.value,
      }),
      'repeat_interval_minutes': repeatIntervalMinutes.toString(),
      'pre_reminder_minutes': preReminderMinutes.toString(),
      'fajr_cutoff_mode': fajrCutoffMode.dbKey,
      'isha_nag_cutoff_mode': ishaNagCutoffMode.dbKey,
      'max_repeats_per_prayer': maxRepeatsPerPrayer.toString(),
      'prayer_alert_modes_json': jsonEncode({
        for (final entry in prayerAlertModes.entries)
          entry.key.dbKey: entry.value.dbKey,
      }),
      'strict_alarm_clock_notifications':
          strictAlarmClockNotifications.toString(),
      'custom_alarm_audio_path': customAlarmAudioPath,
      'theme_seed_hex': themeSeedHex,
      'theme_preset_id': themePresetId,
      'theme_mode': themeMode,
      'hijri_offset_days': hijriOffsetDays.toString(),
      'last_backup_at': lastBackupAt,
      'hero_scene_style': heroSceneStyle.dbKey,
      'hero_scene_animated': heroSceneAnimated.toString(),
      'sunnah_enabled': sunnahEnabled.toString(),
      'sunnah_show_non_confirmed': sunnahShowNonConfirmed.toString(),
      'sunnah_show_daily_nawafil_card':
          sunnahShowDailyNawafilCard.toString(),
      'sunnah_show_witr_after_isha': sunnahShowWitrAfterIsha.toString(),
      'sunnah_remind_duha': sunnahRemindDuha.toString(),
      'sunnah_remind_witr': sunnahRemindWitr.toString(),
      'sunnah_remind_qiyam': sunnahRemindQiyam.toString(),
      'sunnah_reminder_alarm': sunnahReminderAlarm.toString(),
      'sunnah_disabled_keys_json': jsonEncode(sunnahDisabledKeys.toList()),
      'sunnah_default_rakahs_json': jsonEncode(sunnahDefaultRakahs),
      'calendar_tier_styles_enabled': calendarTierStylesEnabled.toString(),
      'auto_backup_enabled': autoBackupEnabled.toString(),
      'auto_backup_permission_prompt_shown':
          autoBackupPermissionPromptShown.toString(),
      'use_shami_month_names': useShamiMonthNames.toString(),
    };
  }

  factory AppSettings.fromMap(Map<String, String> map) {
    final defaults = AppSettings.defaults();
    final merged = <String, String>{...defaultValues, ...map};

    final adjustments = Map<PrayerType, int>.from(defaults.prayerAdjustments);
    try {
      final decoded = jsonDecode(merged['prayer_adjustments_json'] ?? '{}');
      if (decoded is Map) {
        for (final entry in decoded.entries) {
          final prayer = PrayerType.tryFromDbKey(entry.key.toString());
          final value = int.tryParse(entry.value.toString());
          if (prayer != null && value != null) {
            adjustments[prayer] = value.clamp(-60, 60);
          }
        }
      }
    } catch (_) {
      // Keep defaults on malformed JSON.
    }

    final alertModes = Map<PrayerType, PrayerAlertMode>.from(
      defaults.prayerAlertModes,
    );
    try {
      final decoded = jsonDecode(merged['prayer_alert_modes_json'] ?? '{}');
      if (decoded is Map) {
        for (final entry in decoded.entries) {
          final prayer = PrayerType.tryFromDbKey(entry.key.toString());
          if (prayer != null) {
            alertModes[prayer] = PrayerAlertMode.fromDbKey(
              entry.value.toString(),
            );
          }
        }
      }
    } catch (_) {
      // Keep defaults on malformed JSON.
    }

    final themeSeed = merged['theme_seed_hex'] ?? defaults.themeSeedHex;
    final presetId = merged['theme_preset_id'] ?? defaults.themePresetId;

    final disabledSunnahKeys = <String>{};
    try {
      final decoded = jsonDecode(merged['sunnah_disabled_keys_json'] ?? '[]');
      if (decoded is List) {
        for (final value in decoded) {
          final key = value?.toString() ?? '';
          if (key.isNotEmpty) disabledSunnahKeys.add(key);
        }
      }
    } catch (_) {
      // Keep the default empty set on malformed JSON.
    }

    final sunnahRakahs = <String, int>{};
    try {
      final decoded = jsonDecode(merged['sunnah_default_rakahs_json'] ?? '{}');
      if (decoded is Map) {
        for (final entry in decoded.entries) {
          final key = entry.key.toString();
          final value = int.tryParse(entry.value.toString());
          if (key.isNotEmpty && value != null) {
            sunnahRakahs[key] = value;
          }
        }
        final legacyIshraq = sunnahRakahs.remove('ishraq');
        if (legacyIshraq != null && !sunnahRakahs.containsKey('duha')) {
          sunnahRakahs['duha'] = legacyIshraq;
        }
      }
    } catch (_) {
      // Keep the default empty map on malformed JSON.
    }

    return AppSettings(
      onboarded: _bool(merged['onboarded'], defaults.onboarded),
      trackingStartDate: _stringOr(
        merged['tracking_start_date'],
        defaults.trackingStartDate,
      ),
      latitude: _double(merged['latitude'], defaults.latitude),
      longitude: _double(merged['longitude'], defaults.longitude),
      locationName: _stringOr(merged['location_name'], defaults.locationName),
      calculationMethod: _stringOr(
        merged['calculation_method'],
        defaults.calculationMethod,
      ),
      madhab: merged['madhab'] == 'hanafi' ? 'hanafi' : 'shafi',
      prayerAdjustments: adjustments,
      repeatIntervalMinutes: _int(
        merged['repeat_interval_minutes'],
        defaults.repeatIntervalMinutes,
      ).clamp(5, 60),
      preReminderMinutes: _int(
        merged['pre_reminder_minutes'],
        defaults.preReminderMinutes,
      ).clamp(0, 60),
      fajrCutoffMode: FajrCutoffMode.fromDbKey(
        merged['fajr_cutoff_mode'] ?? defaults.fajrCutoffMode.dbKey,
      ),
      ishaNagCutoffMode: IshaNagCutoffMode.fromDbKey(
        merged['isha_nag_cutoff_mode'] ?? defaults.ishaNagCutoffMode.dbKey,
      ),
      maxRepeatsPerPrayer: _int(
        merged['max_repeats_per_prayer'],
        defaults.maxRepeatsPerPrayer,
      ).clamp(0, 90),
      prayerAlertModes: alertModes,
      strictAlarmClockNotifications: _bool(
        merged['strict_alarm_clock_notifications'],
        defaults.strictAlarmClockNotifications,
      ),
      customAlarmAudioPath: merged['custom_alarm_audio_path'] ?? '',
      themeSeedHex: themeSeed,
      themePresetId: presetId,
      themeMode: switch (merged['theme_mode']) {
        'light' => 'light',
        'dark' => 'dark',
        _ => 'system',
      },
      hijriOffsetDays: _int(
        merged['hijri_offset_days'],
        defaults.hijriOffsetDays,
      ).clamp(-2, 2),
      lastBackupAt: merged['last_backup_at'] ?? '',
      heroSceneStyle: HeroSceneStyle.fromDbKey(merged['hero_scene_style']),
      heroSceneAnimated: _bool(
        merged['hero_scene_animated'],
        defaults.heroSceneAnimated,
      ),
      sunnahEnabled: _bool(
        merged['sunnah_enabled'],
        defaults.sunnahEnabled,
      ),
      sunnahShowNonConfirmed: _bool(
        merged['sunnah_show_non_confirmed'],
        defaults.sunnahShowNonConfirmed,
      ),
      sunnahShowDailyNawafilCard: _bool(
        merged['sunnah_show_daily_nawafil_card'],
        defaults.sunnahShowDailyNawafilCard,
      ),
      sunnahShowWitrAfterIsha: _bool(
        merged['sunnah_show_witr_after_isha'],
        defaults.sunnahShowWitrAfterIsha,
      ),
      sunnahRemindDuha: _bool(
        merged['sunnah_remind_duha'],
        defaults.sunnahRemindDuha,
      ),
      sunnahRemindWitr: _bool(
        merged['sunnah_remind_witr'],
        defaults.sunnahRemindWitr,
      ),
      sunnahRemindQiyam: _bool(
        merged['sunnah_remind_qiyam'],
        defaults.sunnahRemindQiyam,
      ),
      sunnahReminderAlarm: _bool(
        merged['sunnah_reminder_alarm'],
        defaults.sunnahReminderAlarm,
      ),
      sunnahDisabledKeys: disabledSunnahKeys,
      sunnahDefaultRakahs: sunnahRakahs,
      calendarTierStylesEnabled: _bool(
        merged['calendar_tier_styles_enabled'],
        defaults.calendarTierStylesEnabled,
      ),
      autoBackupEnabled: _bool(
        merged['auto_backup_enabled'],
        defaults.autoBackupEnabled,
      ),
      autoBackupPermissionPromptShown: _bool(
        merged['auto_backup_permission_prompt_shown'],
        defaults.autoBackupPermissionPromptShown,
      ),
      useShamiMonthNames: _bool(
        merged['use_shami_month_names'],
        defaults.useShamiMonthNames,
      ),
    );
  }

  static bool _bool(String? value, bool fallback) {
    if (value == null) return fallback;
    if (value == 'true') return true;
    if (value == 'false') return false;
    return fallback;
  }

  static int _int(String? value, int fallback) =>
      int.tryParse(value ?? '') ?? fallback;

  static double _double(String? value, double fallback) =>
      double.tryParse(value ?? '') ?? fallback;

  static String _stringOr(String? value, String fallback) =>
      (value == null || value.isEmpty) ? fallback : value;
}
