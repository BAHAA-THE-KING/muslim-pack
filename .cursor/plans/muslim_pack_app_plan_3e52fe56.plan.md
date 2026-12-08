---
name: Muslim Pack App Plan
overview: Comprehensive low-level coding specification for Muslim Pack — an Arabic-first (RTL), offline-first Android Flutter app featuring prayer times, smart periodic reminders/alarms with Fiqh cutoffs, a 5-prayer daily calendar, a per-prayer Qada debt engine, dynamic Material 3 theme presets, and WAL-safe SQLite export/import.
todos:
  - id: setup-deps-android
    content: Update pubspec.yaml (preserving material_ui, adding flutter_localizations, adhan, sqflite, flutter_local_notifications, alarm, workmanager, geolocator, permission_handler, file_picker, share_plus, flutter_riverpod, sqflite_common_ffi), enable Gradle desugaring in build.gradle.kts, and configure AndroidManifest.xml permissions, receivers, services, and lock-screen Activity flags
    status: pending
  - id: build-core-theme-rtl
    content: Implement core constants, Arabic strings, offline preset cities, Hijri date converter, deterministic AlarmId helper, ThemePresets (8 presets + custom HSV picker), and PrayerStatusColors ThemeExtension
    status: pending
  - id: build-models-sqlite
    content: Implement domain enums/models and multi-isolate safe SQLite WAL AppDatabase (daily_prayers, custom_debts, qada_logs, app_settings) plus SettingsRepository, PrayerRepository, and QadaRepository
    status: pending
  - id: build-domain-services
    content: Implement PrayerTimeService (adhan + SunnahTimes Islamic Midnight + cross-midnight Isha logic), idempotent PrayerReconciliationService, Qada payoff/specific-day/undo transactions, and WAL-safe DatabaseBackupService (VACUUM INTO export + integrity-checked import)
    status: pending
  - id: build-bg-alarm-engine
    content: Implement ReminderSchedulerService (rolling 24h exact notifications with timeoutAfter + full-screen Alarm.set chaining), headless notificationTapBackground ('mark_done'), 12-hour Workmanager callbackDispatcher, and PermissionHealthService
    status: pending
  - id: build-riverpod-providers
    content: Wire Riverpod Notifier and AsyncNotifier providers for AppSettings, TodayState (with 1s countdown ticker), CalendarMonthState, QadaState, and PermissionHealthState
    status: pending
  - id: build-onboarding-shell-alarm-ui
    content: Build 3-step Arabic RTL Onboarding wizard, MainShell (4-tab NavigationBar + Alarm.ringing listener + lifecycle resume reconciliation), and full-screen AlarmRingScreen
    status: pending
  - id: build-today-calendar-qada-settings-ui
    content: Build RTL TodayScreen, 5-segment CalendarScreen + DayDetailBottomSheet, QadaScreen + BulkQadaEstimatorSheet, and SettingsScreen (theme presets, DB export/import, calculation/cutoff configs, Android Health card)
    status: pending
  - id: write-tests-and-verify
    content: Write sqflite_common_ffi unit tests for Qada payoff/calendar healing/undo, cross-midnight reconciliation, alarm slot generation, and DB export/import validation; run flutter analyze and flutter test
    status: pending
isProject: false
---

# Muslim Pack Low-Level Coding & Implementation Specification

## 1. Tech Stack, Dependencies, & Native Android Configuration

### 1.1 Flutter 3.50 / Dart 3.14 Workspace Constraints

- Workspace SDK: **Flutter 3.50.2 / Dart 3.14.2**, Android-only project (`com.muslimpack.muslim_pack`).
- **Critical `material_ui` Note**: Flutter 3.50 templates include `material_ui: ^1.1.0` in `[pubspec.yaml](pubspec.yaml)`. Keep `material_ui: ^1.1.0` in `dependencies` so existing SDK wiring stays intact, and use `package:flutter/material.dart` across app files so types match third-party packages (`flutter_localizations`, `flutter_riverpod`). Run `flutter analyze` right after `flutter pub get` to confirm zero symbol conflicts.
- **No Missing Binary Assets**: Do **not** reference non-existent `.mp3` or `.ttf` files in `[pubspec.yaml](pubspec.yaml)` unless actually created in the repo. Default notifications and full-screen alarms must use Android's native system alarm/notification sound channels (`assetAudioPath: null` in `AlarmSettings`, default channel sound in `AndroidNotificationDetails`), with optional user-selected custom audio copied into app support storage via `FilePicker`.

### 1.2 Exact `[pubspec.yaml](pubspec.yaml)` Dependencies

Add the following packages to `[pubspec.yaml](pubspec.yaml)`:

- Under `dependencies`:
  - `flutter_localizations: { sdk: flutter }`
  - `material_ui: ^1.1.0` (already present)
  - `cupertino_icons: ^1.0.8` (already present)
  - `adhan: ^2.0.0+1`
  - `sqflite: ^2.4.2`
  - `path: ^1.9.1`
  - `path_provider: ^2.1.5`
  - `flutter_local_notifications: ^19.0.0` (or latest compatible resolved by `flutter pub add`)
  - `timezone: ^0.10.0`
  - `flutter_timezone: ^4.1.0`
  - `alarm: ^5.1.0`
  - `workmanager: ^0.9.0`
  - `geolocator: ^14.0.0`
  - `permission_handler: ^12.0.0`
  - `file_picker: ^10.0.0`
  - `share_plus: ^11.0.0`
  - `cross_file: ^0.3.4+2`
  - `intl: any` (pinned automatically by `flutter_localizations`)
  - `flutter_riverpod: ^2.6.1` (or `^3.0.0` — use `Notifier` / `AsyncNotifier` APIs which work in both 2.6+ and 3.x)
- Under `dev_dependencies`:
  - `sqflite_common_ffi: ^2.3.5` (enables running all SQLite unit tests on Windows via `flutter test` without an Android emulator)
- Tip: Use `flutter pub add ...` so `pub` resolves exact latest versions compatible with Dart `^3.14.2`.

### 1.3 Exact `[android/app/build.gradle.kts](android/app/build.gradle.kts)` Changes

Update `[android/app/build.gradle.kts](android/app/build.gradle.kts)` to enable core library desugaring (mandatory for `flutter_local_notifications`) and ensure `minSdk >= 24` (mandatory for `alarm` and `workmanager`):

```kotlin
android {
    namespace = "com.muslimpack.muslim_pack"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.muslimpack.muslim_pack"
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }
    // keep existing buildTypes...
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

### 1.4 Exact `[android/app/src/main/AndroidManifest.xml](android/app/src/main/AndroidManifest.xml)` Changes

Configure permissions, lock-screen flags on `.MainActivity`, notification action/boot receivers, and `NotificationOnKillService`:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
    <uses-permission android:name="android.permission.VIBRATE"/>
    <uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS"/>
    <uses-permission android:name="android.permission.ACCESS_NOTIFICATION_POLICY"/>

    <application
        android:label="زاد المسلم"
        android:name="${applicationName}"
        android:icon="@mipmap/ic_launcher">
        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:launchMode="singleTop"
            android:showWhenLocked="true"
            android:turnScreenOn="true"
            android:taskAffinity=""
            android:theme="@style/LaunchTheme"
            android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
            android:hardwareAccelerated="true"
            android:windowSoftInputMode="adjustResize">
            <!-- keep existing meta-data and MAIN/LAUNCHER intent-filter -->
        </activity>

        <receiver
            android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver" />
        <receiver
            android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver
            android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>

        <service
            android:name="com.gdelataillade.alarm.services.NotificationOnKillService"
            android:exported="false" />

        <meta-data
            android:name="flutterEmbedding"
            android:value="2" />
    </application>
</manifest>
```

---

## 2. Exact File & Directory Structure

Create the following clean modular tree inside `lib/` and `test/`:

- `[lib/main.dart](lib/main.dart)` — Bootstrap (`WidgetsFlutterBinding`, `tz.initializeTimeZones`, `intl` `'ar'`, `AppDatabase.instance.initMain()`, `NotificationService.init()`, `Alarm.init()`, `Workmanager().initialize(callbackDispatcher)`), `ProviderScope`, and `MuslimPackApp`.
- `lib/core/`
  - `constants/arabic_strings.dart` — Centralized Arabic UI labels, messages, notification templates, OEM battery guides.
  - `constants/preset_cities.dart` — Offline list of ~25 major cities (`CityPreset(nameAr, countryAr, latitude, longitude, defaultMethodKey)`) so manual location works 100% offline.
  - `theme/theme_presets.dart` — 8 `ThemePreset(id, nameAr, seedColor)` items + hex serialization helpers.
  - `theme/prayer_status_colors.dart` — `ThemeExtension<PrayerStatusColors>` with light & dark harmonized palettes.
  - `theme/app_theme.dart` — `AppTheme.build(Color seedColor, Brightness brightness)` configuring Material 3 RTL typography, cards, buttons, and `PrayerStatusColors`.
  - `utils/date_keys.dart` — Pure helpers: `toDateKey(DateTime)` -> `'YYYY-MM-DD'`, `fromDateKey(String)`, local day normalization.
  - `utils/hijri_converter.dart` — Zero-dependency Kuwaiti/Umm al-Qura tabular Hijri converter `HijriDate.fromGregorian(DateTime, {int offsetDays = 0})` with Arabic month names (`محرم` .. `ذو الحجة`).
  - `utils/alarm_id.dart` — Deterministic 32-bit positive integer encoder/decoder for `(dateKey, PrayerType, slotIndex)`.
- `lib/domain/models/`
  - `enums.dart` — `PrayerType`, `PrayerStatus`, `PrayerAlertMode`, `FajrCutoffMode`, `IshaNagCutoffMode`, `QadaResolvedSource`, `SpecificResolveMode`.
  - `app_settings.dart` — Immutable `AppSettings` class with `copyWith`, `toMap`, `fromMap`, and defaults.
  - `daily_prayer_entry.dart` — `DailyPrayerEntry` & `ComputedPrayerWindow` models.
  - `qada_models.dart` — `PrayerDebtItem`, `QadaGlobalSummary`, `QadaLogEntry`, `QadaPayResult`.
  - `backup_models.dart` — `BackupInspectionResult` (validity, counts, timestamp, error message).
- `lib/data/`
  - `local/app_database.dart` — SQLite `WAL` singleton for main isolate + headless opener for background isolates.
  - `repositories/settings_repository.dart` — Reads/writes `app_settings` table in SQLite.
  - `repositories/prayer_repository.dart` — CRUD & batch queries on `daily_prayers` by date, month range, and missed status.
  - `repositories/qada_repository.dart` — Atomic transactions across `custom_debts`, `daily_prayers`, and `qada_logs`.
- `lib/services/`
  - `prayer_time_service.dart` — Wraps `adhan` (`PrayerTimes`, `SunnahTimes`) to compute exact prayer start, `nagCutoffTime`, `missedCutoffTime`, `sunrise`, and active prayer across midnight.
  - `prayer_reconciliation_service.dart` — Idempotently marks expired unmarked obligatory windows as `missed`.
  - `notification_service.dart` — Thin wrapper around `FlutterLocalNotificationsPlugin` initialization, channels, scheduling, and cancellation.
  - `reminder_scheduler_service.dart` — Builds and schedules the rolling 24-hour exact notification slots + full-screen `Alarm` chaining, and cancels remaining slots on completion.
  - `background_workers.dart` — Top-level `@pragma('vm:entry-point')` functions: `notificationTapBackground` and `callbackDispatcher` (`Workmanager`).
  - `database_backup_service.dart` — WAL-safe `VACUUM INTO` export (Save via `FilePicker.saveFile` & Share via `SharePlus.instance.share`) and validated atomic import.
  - `permission_health_service.dart` — Checks & requests Android Notifications, Exact Alarms, Full-Screen Intent, Location, and Ignore Battery Optimizations + detects device manufacturer if available or shows universal OEM tabs.
- `lib/providers/`
  - `app_providers.dart` — All Riverpod `Provider`, `NotifierProvider`, and `AsyncNotifierProvider` definitions.
- `lib/features/`
  - `onboarding/onboarding_screen.dart` — 3-step PageView wizard.
  - `shell/main_shell.dart` — 4-tab RTL `Scaffold` + `WidgetsBindingObserver` (reconciles on `AppLifecycleState.resumed`) + `Alarm.ringing` stream listener.
  - `today/today_screen.dart` — Hero active prayer card, countdown timer, 5-prayer list + Sunrise row, quick Qada strip.
  - `calendar/calendar_screen.dart` — Monthly RTL grid with 5-segment day cells + legend + summary chips.
  - `calendar/day_detail_sheet.dart` — Bottom sheet to inspect/edit any day's 5 prayers.
  - `qada/qada_screen.dart` — Overall debt progress card, 5 per-prayer Qada cards, undo banner.
  - `qada/bulk_qada_sheet.dart` — Years/Months/Days estimator + per-prayer custom debt editor modal.
  - `alarms/alarm_ring_screen.dart` — Full-screen Arabic lock-screen alarm overlay.
  - `settings/settings_screen.dart` — Theme presets + custom color dialog, DB export/import card, calculation & cutoff settings, Android Health card.
- `test/`
  - `qada_and_reconciliation_test.dart`
  - `alarm_id_and_slots_test.dart`
  - `backup_service_test.dart`

---

## 3. Enums, SQLite WAL Schema, & Exact Model Fields

### 3.1 Enums & Stable String Keys (`lib/domain/models/enums.dart`)

Store `.dbKey` strings in SQLite (never raw integer indices):

- `enum PrayerType`:
  - Values: `fajr` (`'fajr'`, `'الفجر'`, rakahs: `2`), `dhuhr` (`'dhuhr'`, `'الظهر'`, rakahs: `4`), `asr` (`'asr'`, `'العصر'`, rakahs: `4`), `maghrib` (`'maghrib'`, `'المغرب'`, rakahs: `3`), `isha` (`'isha'`, `'العشاء'`, rakahs: `4`).
  - Note: `Sunrise` (`الشروق`) is displayed in the Today timeline as a passive milestone from `PrayerTimes.sunrise`, **never** stored as an obligatory row in `daily_prayers` or `custom_debts`.
- `enum PrayerStatus`:
  - `upcoming` (`'upcoming'`, `'قادمة'`) — computed in memory when `now < scheduledAt`.
  - `activePending` (`'active_pending'`, `'حالية - بانتظار الصلاة'`) — `scheduledAt <= now < missedCutoffAt` and not yet completed.
  - `doneOnTime` (`'done_on_time'`, `'تمت في وقتها'`) — persisted in SQLite.
  - `missed` (`'missed'`, `'فائتة'`) — persisted in SQLite once `now >= missedCutoffAt` while uncompleted.
  - `qadaDone` (`'qada_done'`, `'تم قضاؤها'`) — persisted in SQLite when a `missed` prayer is fulfilled later (either via the Qada `-1` queue once `custom_debt == 0` or by tapping that specific day and choosing `"قضيت صلاة هذا اليوم"`).
- `enum PrayerAlertMode`:
  - `notification` (`'notification'`, `'إشعار تفاعلي'`) — default for `dhuhr`, `asr`, `maghrib`, `isha`.
  - `fullscreenAlarm` (`'fullscreen_alarm'`, `'منبه كامل الشاشة'`) — default or selectable (recommend suggesting `fullscreenAlarm` for `fajr` in UI).
  - `silent` (`'silent'`, `'صامت بدون تنبيه'`).
- `enum FajrCutoffMode`:
  - `sunrise` (`'sunrise'`, `'عند الشروق (الأصل الشرعي)'`) — default.
  - `dhuhr` (`'dhuhr'`, `'الاستمرار بالتذكير حتى الظهر'`).
- `enum IshaNagCutoffMode`:
  - `islamicMidnight` (`'islamic_midnight'`, `'التوقف عند منتصف الليل الشرعي'`) — default; prevents 2 AM - 4 AM sleep disruption.
  - `fajr` (`'fajr'`, `'الاستمرار طوال الليل حتى الفجر'`).
- `enum QadaResolvedSource`:
  - `custom` (`'custom'`) — decremented `custom_debts.count`.
  - `calendar` (`'calendar'`) — transitioned a `daily_prayers` row from `'missed'` to `'qada_done'`.
- `enum SpecificResolveMode`:
  - `prayedOnTimeCorrection` — user actually prayed on time, forgot to mark (`-> 'done_on_time'`, no `qada_logs` row).
  - `madeUpSpecificDayNow` — user just prayed Qada for this specific date (`-> 'qada_done'`, inserts `qada_logs` with `resolved_source = 'calendar'`, `resolved_date_key = dateKey`).

### 3.2 SQLite Schema (`muslim_pack.db`, Version `1`)

In `lib/data/local/app_database.dart`:

- **Main Isolate Open**:
  ```dart
  openDatabase(
    dbPath,
    version: 1,
    singleInstance: true,
    onConfigure: (db) async {
      await db.setJournalMode('WAL');
    },
    onCreate: _onCreate,
  );
  ```
- **Background Isolate Open (`openForBackgroundIsolate`)**:
  ```dart
  openDatabase(
    dbPath,
    version: 1,
    singleInstance: false,
    rollbackActiveTransactionOnOpen: false,
    onConfigure: (db) async {
      await db.setJournalMode('WAL');
    },
  );
  // IMPORTANT: Never call db.close() in the background isolate, because sqflite
  // shares the native connection across isolates and closing it breaks the UI isolate.
  ```
- **Exact Table DDL (`_onCreate`)**:
  ```sql
  CREATE TABLE daily_prayers (
    date_key TEXT NOT NULL,          -- 'YYYY-MM-DD' of the prayer day (note: Isha at 01:00 AM belongs to yesterday's date_key!)
    prayer TEXT NOT NULL,            -- 'fajr' | 'dhuhr' | 'asr' | 'maghrib' | 'isha'
    status TEXT NOT NULL,            -- 'done_on_time' | 'missed' | 'qada_done'
    scheduled_at TEXT NOT NULL,      -- ISO-8601 local timestamp
    window_end_at TEXT NOT NULL,     -- ISO-8601 local missedCutoff timestamp
    completed_at TEXT,               -- ISO-8601 local timestamp when marked done/qada_done, NULL if missed
    updated_at TEXT NOT NULL,        -- ISO-8601 local timestamp
    PRIMARY KEY (date_key, prayer)
  );

  CREATE INDEX idx_daily_prayers_missed
    ON daily_prayers (prayer, status, date_key ASC);

  CREATE TABLE custom_debts (
    prayer TEXT PRIMARY KEY,         -- 'fajr' | 'dhuhr' | 'asr' | 'maghrib' | 'isha'
    count INTEGER NOT NULL DEFAULT 0 CHECK (count >= 0),
    updated_at TEXT NOT NULL
  );

  CREATE TABLE qada_logs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    prayer TEXT NOT NULL,            -- 'fajr' | 'dhuhr' | 'asr' | 'maghrib' | 'isha'
    resolved_source TEXT NOT NULL,   -- 'custom' | 'calendar'
    resolved_date_key TEXT,          -- NULL when resolved_source = 'custom'; 'YYYY-MM-DD' when 'calendar'
    created_at TEXT NOT NULL         -- ISO-8601 local timestamp
  );

  CREATE INDEX idx_qada_logs_created
    ON qada_logs (created_at DESC);

  CREATE TABLE app_settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
  );
  ```
- Seed all 5 rows in `custom_debts` (`count = 0`) inside `_onCreate`.

### 3.3 Complete `app_settings` Keys & Defaults (`AppSettings` Model)

Store each field as a string in `app_settings`:

- `onboarded`: `'false'` (`bool`)
- `tracking_start_date`: `'2026-12-08'` (`String`, initialized to local `toDateKey(DateTime.now())` when onboarding finishes so days prior to installation are never marked `missed`)
- `latitude`: `'21.4225'` (`double`, default Makkah until GPS/city chosen)
- `longitude`: `'39.8262'` (`double`)
- `location_name`: `'مكة المكرمة'` (`String`)
- `calculation_method`: `'umm_al_qura'` (`String`: `'muslim_world_league'`, `'umm_al_qura'`, `'egyptian'`, `'karachi'`, `'dubai'`, `'qatar'`, `'kuwait'`, `'turkey'`, `'north_america'`)
- `madhab`: `'shafi'` (`String`: `'shafi'` | `'hanafi'`)
- `prayer_adjustments_json`: `'{"fajr":0,"dhuhr":0,"asr":0,"maghrib":0,"isha":0}'` (`Map<PrayerType, int>` manual +/- minute offsets)
- `repeat_interval_minutes`: `'15'` (`int`: allowed values `10`, `15`, `20`, `30`)
- `pre_reminder_minutes`: `'0'` (`int`: `0` = disabled, `5`, `10`, `15`, `20`)
- `fajr_cutoff_mode`: `'sunrise'` (`FajrCutoffMode`)
- `isha_nag_cutoff_mode`: `'islamic_midnight'` (`IshaNagCutoffMode`)
- `max_repeats_per_prayer`: `'0'` (`int`: `0` = unlimited until `nagCutoffTime`, or optional user cap `3`, `5`, `8`)
- `prayer_alert_modes_json`: `'{"fajr":"fullscreen_alarm","dhuhr":"notification","asr":"notification","maghrib":"notification","isha":"notification"}'` (`Map<PrayerType, PrayerAlertMode>`)
- `strict_alarm_clock_notifications`: `'false'` (`bool`: when `true`, schedules notifications via `AndroidScheduleMode.alarmClock` instead of `exactAllowWhileIdle`)
- `custom_alarm_audio_path`: `''` (`String`: empty = default Android alarm sound; otherwise relative path inside app documents directory)
- `theme_seed_hex`: `'#0F766E'` (`String`: ARGB/Hex color)
- `theme_preset_id`: `'emerald'` (`String`: `'emerald'`, `'olive'`, `'royal_teal'`, `'night_indigo'`, `'desert_gold'`, `'terracotta'`, `'sapphire'`, `'plum'`, or `'custom'`)
- `theme_mode`: `'system'` (`String`: `'system'` | `'light'` | `'dark'`)
- `hijri_offset_days`: `'0'` (`int`: `-2` to `+2`)
- `last_backup_at`: `''` (`String`: ISO-8601 timestamp or empty)

---

## 4. Core Algorithms, State Machines, & Edge-Case Specifications

### 4.1 Prayer Time & Dual Cutoff Rules (`PrayerTimeService`)

For any Gregorian local date $D$ (`DateComponents(D.year, D.month, D.day)`):

1. Compute `todayTimes = PrayerTimes(coords, DateComponents(D.year, D.month, D.day), params)` and `tomorrowTimes = PrayerTimes(coords, DateComponents(D+1), params)`.
2. Compute `sunnahTimes = SunnahTimes(todayTimes)` (`sunnahTimes.middleOfTheNight` is exact midpoint between `todayTimes.maghrib` and `tomorrowTimes.fajr`).
3. Build `ComputedPrayerWindow(dateKey, prayer, startAt, nagCutoffAt, missedCutoffAt)`:
   - `**fajr**`:
     - `startAt = todayTimes.fajr`
     - If `fajrCutoffMode == FajrCutoffMode.sunrise`: `nagCutoffAt = todayTimes.sunrise`, `missedCutoffAt = todayTimes.sunrise`.
     - If `fajrCutoffMode == FajrCutoffMode.dhuhr`: `nagCutoffAt = todayTimes.dhuhr`, `missedCutoffAt = todayTimes.sunrise` (Wait: still mark Fajr `missed` at Sunrise in strict fiqh? No: to avoid user confusion if it's still nagging at 09:00 AM, keep `activePending` while nagging is active OR show `"فجر (متأخر عن الشروق)"` badge and transition to `missed` at `dhuhr` if unprayed; simplest & cleanest: show a subtle warning chip `"خرج وقت الشروق"` after `sunrise`, and transition to `missed` when `nagCutoffAt` expires!).
   - `**dhuhr**`: `startAt = todayTimes.dhuhr`, `nagCutoffAt = todayTimes.asr`, `missedCutoffAt = todayTimes.asr`.
   - `**asr**`: `startAt = todayTimes.asr`, `nagCutoffAt = todayTimes.maghrib`, `missedCutoffAt = todayTimes.maghrib`.
   - `**maghrib**`: `startAt = todayTimes.maghrib`, `nagCutoffAt = todayTimes.isha`, `missedCutoffAt = todayTimes.isha`.
   - `**isha**`:
     - `startAt = todayTimes.isha`
     - `missedCutoffAt = tomorrowTimes.fajr` (user can mark Isha as `done_on_time` any time before tomorrow's Fajr).
     - `nagCutoffAt`: if `ishaNagCutoffMode == IshaNagCutoffMode.islamicMidnight`, `sunnahTimes.middleOfTheNight`; else `tomorrowTimes.fajr`.

### 4.2 Cross-Midnight Active Prayer Rule (Critical Midnight Edge Case)

At `01:30 AM` on `2026-12-09`, `DateTime.now()` has date `2026-12-09`, which is **before** `2026-12-09` Fajr (`05:10 AM`).

- **Rule**: `PrayerTimeService.findActiveWindow(DateTime now)` MUST check:
  1. Compute `todayWindows` for `now`'s calendar date.
  2. If `now.isBefore(todayWindows.fajr.startAt)`: compute `yesterdayWindows` for `now.subtract(const Duration(days: 1))` and check `yesterdayWindows.isha` (`startAt <= now < missedCutoffAt`). If inside, the active prayer is `**(yesterdayDateKey, PrayerType.isha)**`!
  3. On `TodayScreen`, when `now < todayFajr` and `yesterday`'s `isha` is still `activePending` (not yet marked `done_on_time`), pin a prominent banner at the top of the Hero Card: `"صلاة العشاء (الليلة الحالية) لم تُسجّل بعد"` with a 1-tap **"صليت العشاء"** button so the user can complete Isha between midnight and Fajr effortlessly!

### 4.3 Idempotent `PrayerReconciliationService`

Run on: (a) app cold start, (b) `AppLifecycleState.resumed`, (c) background notification action, (d) 12h `Workmanager` task, and (e) right after DB import:

1. Read `tracking_start_date` from `AppSettings`. If `onboarded == false`, return immediately.
2. Determine scan start date: query `SELECT MAX(date_key) FROM daily_prayers` — scan from `min(today - 2 days, maxDateKey ?? trackingStartDate)` clamped so `scanDate >= trackingStartDate` (also provide a full scan from `trackingStartDate` when needed, bounded cleanly since 1 year = only 365 iterations in <15ms in Dart!). Doing a full memory check against a `Set<String>` of existing `(date_key, prayer)` keys from `trackingStartDate` to `today` takes <20ms for multi-year history and guarantees zero gaps!
3. For each date $D$ from `trackingStartDate` through `today` and each obligatory `prayer`:
   - Compute `window = getWindow(D, prayer)`.
   - If `now.isAfter(window.missedCutoffAt)` (or equal) AND `(D, prayer)` does NOT exist in `daily_prayers`:
     - Batch-insert `(date_key: D, prayer: prayer.dbKey, status: 'missed', scheduled_at: window.startAt, window_end_at: window.missedCutoffAt, completed_at: null, updated_at: now)`.
   - Never overwrite existing `'done_on_time'` or `'qada_done'` rows.

### 4.4 Qada Debt & Specific-Day Resolution Transactions (`QadaRepository`)

```mermaid
flowchart TD
    ActionStart[User Action] --> WhichPath{Action Source?}
    WhichPath -->|"Qada Tab -1 Button"| CheckCustom{"custom_debts[P] above 0?"}
    CheckCustom -->|Yes| DecCustom["Decrement custom_debts[P] by 1 + log source=custom"]
    CheckCustom -->|No| QueryOldest["SELECT oldest date_key WHERE prayer=P AND status=missed"]
    QueryOldest -->|Found| HealOldest["Set status=qada_done + log source=calendar, date_key"]
    QueryOldest -->|None| AlreadyZero["No remaining debt for P"]
    WhichPath -->|"Tap Missed Prayer on Today or Calendar"| UserChoice{User Choice}
    UserChoice -->|"Prayed on time (forgot)"| SetOnTime["Set status=done_on_time (no qada_log)"]
    UserChoice -->|"Made up this day now"| SetDayQada["Set status=qada_done + log source=calendar, date_key"]
```

- **Total Debt Calculation (`getDebtSummaries`)**:
  - Single grouped query on `daily_prayers`: `SELECT prayer, COUNT(*) as cnt FROM daily_prayers WHERE status = 'missed' GROUP BY prayer`.
  - Combine with `custom_debts`: for each prayer $p$, `PrayerDebtItem(prayer: p, customCount: c, calendarMissedCount: m)` where `totalCount => customCount + calendarMissedCount`.
- `**payOneQada(PrayerType p)` (Qada Tab `-1` Button)**:
  - Execute inside `db.transaction((txn) async { ... })`:
    1. Read `customCount` for `p.dbKey`.
    2. If `customCount > 0`:
       - `UPDATE custom_debts SET count = count - 1, updated_at = ? WHERE prayer = ?`
       - `INSERT INTO qada_logs (prayer, resolved_source, resolved_date_key, created_at) VALUES (?, 'custom', NULL, ?)`
       - Return `QadaPayResult(source: QadaResolvedSource.custom, remainingTotal: customCount - 1 + calendarMissed)`.
    3. Else (`customCount == 0`):
       - `SELECT date_key FROM daily_prayers WHERE prayer = ? AND status = 'missed' ORDER BY date_key ASC LIMIT 1`
       - If row `targetDateKey` found:
         - `UPDATE daily_prayers SET status = 'qada_done', completed_at = ?, updated_at = ? WHERE date_key = ? AND prayer = ?`
         - `INSERT INTO qada_logs (prayer, resolved_source, resolved_date_key, created_at) VALUES (?, 'calendar', ?, ?)`
         - Return `QadaPayResult(source: QadaResolvedSource.calendar, healedDateKey: targetDateKey, ...)`.
       - Else return `QadaPayResult.noneRemaining()`.
- `**resolveSpecificMissedPrayer(String dateKey, PrayerType p, SpecificResolveMode mode)**`:
  - Works regardless of whether `custom_debts[p] > 0`:
    - If `mode == SpecificResolveMode.prayedOnTimeCorrection`: upsert `(dateKey, p)` with `status = 'done_on_time'`, `completed_at = now`.
    - If `mode == SpecificResolveMode.madeUpSpecificDayNow`: inside `db.transaction`, update `(dateKey, p)` to `status = 'qada_done'`, `completed_at = now`, and insert `qada_logs(p, 'calendar', dateKey, now)`.
- `**undoLastQada({PrayerType? filterPrayer})**`:
  - Inside `db.transaction`:
    1. Query latest row from `qada_logs` (filtered by `prayer` if provided, or global latest `ORDER BY id DESC LIMIT 1`).
    2. If `resolved_source == 'custom'`: `UPDATE custom_debts SET count = count + 1 WHERE prayer = ?`.
    3. If `resolved_source == 'calendar'` and `resolved_date_key != null`: `UPDATE daily_prayers SET status = 'missed', completed_at = NULL WHERE date_key = ? AND prayer = ?`.
    4. `DELETE FROM qada_logs WHERE id = ?`.

### 4.5 Deterministic Alarm IDs & Rolling 24h Scheduler (`ReminderSchedulerService`)

- **Deterministic ID Formula (`lib/core/utils/alarm_id.dart`)**:
  ```dart
  class AlarmId {
    static const int maxPeriodicSlots = 90; // >= 900 minutes (15h) at 10m interval
    static const int preReminderSlot = 99;
    static final DateTime _epoch = DateTime.utc(2025, 1, 1);

    /// Always returns a positive Int32 >= 1,000,000 (safe for both Alarm.set and zonedSchedule)
    static int build(String dateKey, PrayerType prayer, int slotIndex) {
      final d = DateKeys.fromDateKey(dateKey);
      final dayOffset = (DateTime.utc(d.year, d.month, d.day).difference(_epoch).inDays).abs() % 2000;
      return 1000000 + (dayOffset * 1000) + (prayer.index * 100) + slotIndex;
    }
  }
  ```
- **Slot Generation & Scheduling Window (`Rolling Next 30 Hours`)**:
  1. Cancel previously scheduled future notifications (`flutterLocalNotificationsPlugin.cancelAll()` ONLY when rebuilding from scratch — wait: **DO NOT call `cancelAll()` if an active notification banner should stay visible unless we re-post or preserve it**; even better: store the list of currently scheduled IDs in `app_settings['scheduled_notification_ids_json']` and cancel only future/stale IDs, OR call `cancelAll()` during settings/reschedule and if an `activePending` prayer's future slots `t_k > now` are scheduled, they fire on schedule!).
  2. Iterate windows in `[now - 12h, now + 30h]`:
     - Skip any `(dateKey, prayer)` already marked `'done_on_time'` or `'qada_done'` in `daily_prayers`.
     - Look up `alertMode = settings.prayerAlertModes[prayer]`. If `PrayerAlertMode.silent`, skip.
     - **Optional Pre-Adhan Reminder (`settings.preReminderMinutes > 0`)**:
       - `preTime = window.startAt.subtract(Duration(minutes: settings.preReminderMinutes))`.
       - If `preTime.isAfter(now)`: schedule notification `AlarmId.build(dateKey, prayer, AlarmId.preReminderSlot)` with title `"اقترب أذان ${prayer.nameAr}"`, body `"باقي ${settings.preReminderMinutes} دقائق على صلاة ${prayer.nameAr}"`, `timeoutAfter: settings.preReminderMinutes * 60 * 1000`, and **NO `"صليت"` action button**.
     - **Periodic Nag Slots (`k = 0, 1, 2, ...`)**:
       - `slotTime = window.startAt.add(Duration(minutes: k * settings.repeatIntervalMinutes))` while `slotTime.isBefore(window.nagCutoffAt)` and `k < effectiveMaxSlots`.
       - Only schedule slots where `slotTime.isAfter(now)`.
       - **If `alertMode == PrayerAlertMode.notification`**:
         - Compute `nextBoundary = minDateTime(slotTime.add(Duration(minutes: settings.repeatIntervalMinutes)), window.nagCutoffAt)`.
         - `timeoutMs = nextBoundary.difference(slotTime).inMilliseconds` (guarantees slot `k` auto-dismisses the exact instant slot `k+1` or the next prayer arrives — zero duplicate cards in notification shade!).
         - Payload JSON: `'{"action":"prayer_nag","dateKey":"$dateKey","prayer":"${prayer.dbKey}","slot":$k}'`.
         - Attach `AndroidNotificationAction('mark_done', 'صليت', showsUserInterface: false, cancelNotification: true)`.
         - Schedule with `zonedSchedule(..., androidScheduleMode: settings.strictAlarmClockNotifications ? AndroidScheduleMode.alarmClock : AndroidScheduleMode.exactAllowWhileIdle)`.
       - **If `alertMode == PrayerAlertMode.fullscreenAlarm`**:
         - Collect the **earliest single future `slotTime > now`** across all `fullscreenAlarm` prayers, and arm it via `Alarm.set(alarmSettings: ...)` (`id = AlarmId.build(dateKey, prayer, k)`, `androidFullScreenIntent: true`, `loopAudio: true`, `vibrate: true`, `assetAudioPath: customPathOrNull`, `payload: jsonPayload`, `notificationSettings: NotificationSettings(title: 'حان وقت صلاة ${prayer.nameAr}', body: k == 0 ? 'حي على الصلاة' : 'تذكير رقم ${k + 1} - لم تسجل الصلاة بعد', stopButton: 'تذكير لاحقا')`).
         - Note on Full-Screen Stop vs Mark Done: When the full-screen `AlarmRingScreen` is open in the app (`Alarm.ringing` stream), tapping **"صليت (إيقاف وتسجيل)"** stops the alarm, marks `'done_on_time'` in SQLite, cancels remaining slots for `(dateKey, prayer)`, and arms the next `fullscreenAlarm` prayer! Tapping **"تذكير بعد X دقيقة"** (or dismissing from lock-screen notification stop button) stops current audio and calls `ReminderSchedulerService.rescheduleNext()` so slot `k+1` (if `< nagCutoffAt`) or the next prayer is immediately armed!
- **Cancelling Remaining Slots When Marked Done (`cancelPrayerReminders(dateKey, prayer)`)**:
  - Loop `slot = 0..AlarmId.maxPeriodicSlots`:
    - Call `flutterLocalNotificationsPlugin.cancel(AlarmId.build(dateKey, prayer, slot))`.
  - Also check `Alarm.getAlarms()`: for any scheduled `alarm` whose JSON `payload` matches `(dateKey, prayer)`, call `await Alarm.stop(alarm.id)`, then arm the next upcoming `fullscreenAlarm` prayer.
- **Headless Background Notification Handler (`lib/services/background_workers.dart`)**:
  ```dart
  @pragma('vm:entry-point')
  void notificationTapBackground(NotificationResponse response) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    if (response.actionId != 'mark_done' || response.payload == null) return;
    final data = jsonDecode(response.payload!) as Map<String, dynamic>;
    final dateKey = data['dateKey'] as String;
    final prayer = PrayerType.fromDbKey(data['prayer'] as String);

    final db = await AppDatabase.openForBackgroundIsolate();
    await PrayerRepository.markDoneDirect(db, dateKey: dateKey, prayer: prayer, now: DateTime.now());
    await NotificationService.cancelPrayerSlotsHeadless(dateKey, prayer);
  }
  ```

### 4.6 Safe SQLite WAL Database Export & Import (`DatabaseBackupService`)

- **Export (`exportToSaveDialog` & `exportToShareSheet`)**:
  1. Ensure temp backup path `<tempDir>/muslim_pack_backup_YYYYMMDD_HHmm.db` does not already exist (delete if present, because `VACUUM INTO` fails if target file exists!).
  2. Execute `await db.execute("VACUUM INTO ?", [tempFilePath]);` (wrap in `try/catch`; on fallback execute `await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)')` and copy `dbPath` bytes).
  3. Update `app_settings['last_backup_at'] = DateTime.now().toIso8601String()`.
  4. For **Save to Device**: read `Uint8List bytes = await File(tempFilePath).readAsBytes()` and call `await FilePicker.saveFile(dialogTitle: 'حفظ النسخة الاحتياطية', fileName: fileName, bytes: bytes)`.
  5. For **Share**: call `await SharePlus.instance.share(ShareParams(files: [XFile(tempFilePath, mimeType: 'application/octet-stream')], title: 'نسخة احتياطية - زاد المسلم'))`.
- **Import (`pickAndInspectBackup` -> `confirmRestoreBackup`)**:
  1. Pick file via `final files = await FilePicker.pickFiles(type: FileType.any)` (note: verify whether installed `file_picker` version uses `FilePicker.pickFiles` or `FilePicker.platform.pickFiles` from resolved `pubspec.lock`).
  2. Copy selected file to `<tempDir>/import_staging.db`. Check first 16 bytes equal ASCII `"SQLite format 3\u0000"`.
  3. Open staging DB with `openDatabase(stagingPath, readOnly: true, singleInstance: false)`:
     - Run `PRAGMA integrity_check` -> must return `'ok'`.
     - Query `sqlite_master` to verify tables `daily_prayers`, `custom_debts`, `qada_logs`, `app_settings` exist.
     - Read summary counts: `daysTracked`, `totalDonePrayers`, `totalRemainingDebt` (`SUM(custom_debts.count) + COUNT(missed)`), then `await stagingDb.close()`.
  4. Show Arabic confirmation dialog displaying those exact counts.
  5. On user confirmation (`confirmRestoreBackup`):
     - Save a safety rollback snapshot of current DB (`VACUUM INTO '<supportDir>/pre_restore_rollback.db'`).
     - Cancel all scheduled notifications and `Alarm.stopAll()`.
     - Re-open `stagingDb` read-only, read all rows from the 4 tables, and inside a single `liveDb.transaction((txn) async { ... })`: `DELETE` existing rows in `daily_prayers`, `custom_debts`, `qada_logs`, `app_settings` and batch-insert all staged rows (ensuring any missing newer `app_settings` default keys are filled by `AppSettings.fromMap`).
     - Invalidate Riverpod `settingsProvider`, `todayProvider`, `calendarProvider`, and `qadaProvider` (immediately updating theme color & RTL UI!).
     - Run `PrayerReconciliationService.reconcile()` and `ReminderSchedulerService.rescheduleAll()`.

---

## 5. UI/UX Screen-by-Screen & Component Specification (Arabic RTL)

### 5.1 Global RTL, Theme Presets, & Status Colors

- In `[lib/main.dart](lib/main.dart)`:
  ```dart
  MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'زاد المسلم',
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    themeMode: settings.themeMode,
    theme: AppTheme.build(settings.seedColor, Brightness.light),
    darkTheme: AppTheme.build(settings.seedColor, Brightness.dark),
    home: settings.onboarded ? const MainShell() : const OnboardingScreen(),
  )
  ```
- **8 Built-in `ThemePresets` (`lib/core/theme/theme_presets.dart`)**:
  - `emerald`: `'زمردي'` (`Color(0xFF0F766E)`)
  - `olive`: `'زيتوني'` (`Color(0xFF4D7C0F)`)
  - `royal_teal`: `'فيروزي ملكي'` (`Color(0xFF0E7490)`)
  - `night_indigo`: `'كحلي ليلي'` (`Color(0xFF3730A3)`)
  - `desert_gold`: `'ذهبي صحراوي'` (`Color(0xFFB45309)`)
  - `terracotta`: `'طيني دافئ'` (`Color(0xFF9A3412)`)
  - `sapphire`: `'ياقوتي'` (`Color(0xFF1D4ED8)`)
  - `plum`: `'بنفسجي هادئ'` (`Color(0xFF6D28D9)`)
  - Plus **Custom Color Dialog**: Interactive Hue (`0..360`), Saturation, and Brightness sliders (`HSVColor`) with live preview chip so zero external color-picker package is needed!
- `**PrayerStatusColors` (`ThemeExtension`)**:
  - Light / Dark semantic tokens:
    - `doneOnTime`: `#16A34A` (Light) / `#22C55E` (Dark)
    - `qadaDone`: `#0D9488` fill with `#D97706` gold border/ring
    - `missed`: `#DC2626` (Light) / `#EF4444` (Dark)
    - `activePending`: `#D97706` (Light) / `#F59E0B` (Dark)
    - `upcoming`: neutral `outlineVariant`

### 5.2 Screen 1: `OnboardingScreen` (`lib/features/onboarding/onboarding_screen.dart`)

- **Step 1 - الموقع والمظهر**:
  - Button `"تحديد موقعي تلقائيا (GPS)"` + fallback dropdown/sheet `"اختيار مدينة يدويا"` (`preset_cities.dart`) + collapsible `"إدخال خط العرض والطول يدويا"`.
  - Dropdowns for `طريقة الحساب` and `المذهب الفقهي`.
  - Horizontal swatch strip to pick initial primary color preset live.
- **Step 2 - أذونات التنبيه بالخلفية**:
  - Interactive cards with green checkmarks as each permission is granted:
    1. `إشعارات الصلاة` (`Permission.notification`)
    2. `المنبهات الدقيقة بالوقت المحدد` (`Permission.scheduleExactAlarm` / `requestExactAlarmsPermission()`)
    3. `تجاوز قيود البطارية (مهم جدا)` (`Permission.ignoreBatteryOptimizations`)
    4. `إظهار المنبه فوق شاشة القفل` (if Full-Screen Alarm enabled)
- **Step 3 - فوائت الصلاة السابقة (اختياري)**:
  - Segmented toggle: `"لا يوجد فوائت سابقة"` vs `"لدي صلوات فائتة أريد جدولتها"`.
  - Includes quick **Bulk Calculator** (`سنوات` / `أشهر` / `أيام` -> computes `(years * 365 + months * 30 + days)` and populates all 5 custom prayer counters) + individual `+/-` / text fields per prayer.
  - `"ابدأ الآن"` saves `onboarded = true`, `tracking_start_date = todayKey`, seeds `custom_debts`, and triggers `ReminderSchedulerService.rescheduleAll()`.

### 5.3 Screen 2: `TodayScreen` (`صلوات اليوم` — Tab 1)

- **Top Header**: Location chip (`مكة المكرمة`), Gregorian date in Arabic + Hijri date (`hijri_converter.dart`).
- **Hero Active / Next Prayer Card**:
  - Gradient tinted from `ColorScheme.primaryContainer`.
  - Displays current active prayer name (or cross-midnight yesterday's Isha banner if `now < todayFajr` and yesterday's Isha is unmarked!), live `HH:MM:SS` countdown to next prayer / cutoff, and status pill:
    - If `activePending`: shows `"التذكير القادم الساعة HH:MM"` + full-width prominent button **"صليت [الصلاة] الآن"** (marks `done_on_time`, cancels remaining reminders, triggers subtle celebration feedback + 5s `"تراجع"` snackbar).
    - If `doneOnTime`: shows checkmark badge `"تقبل الله! تمت صلاة [الصلاة]"` and countdown to next salah.
- **5-Prayer + Sunrise List**:
  - Cards for `الفجر`, `الشروق` (compact muted divider row showing sunrise time with no checkbox), `الظهر`, `العصر`, `المغرب`, `العشاء`.
  - Leading status icon, prayer name, formatted time (`intl` `'ar'`), alert-mode icon button (cycles or opens quick picker: `إشعار` / `منبه` / `صامت`), and trailing action:
    - `upcoming`: disabled clock icon.
    - `activePending`: primary `"صليت"` filled tonal button.
    - `doneOnTime` / `qadaDone`: green check chip (tappable to undo if clicked accidentally).
    - `missed`: red `"فائتة"` chip -> tapping opens choice sheet (`"صليتها بوقتها (نسيت التسجيل)"` vs `"قضيت صلاة هذا اليوم الآن"`).
- **Bottom Quick Qada Card** (shown only when `totalGlobalDebt > 0`):
  - Shows `"متبقي في ذمتك: X صلاة"` + 5 compact pill buttons (`فجر -1`, `ظهر -1`, ...) so right after praying Dhuhr on time, the user can tap `ظهر -1` in 1 second!

### 5.4 Screen 3: `CalendarScreen` (`التقويم` — Tab 2)

- **Month Navigation Bar**: Previous/Next month chevrons (RTL-aware), Arabic month + year (`ديسمبر 2026`) + Hijri month span subtitle.
- **Monthly Summary Chips**: `في وقتها: X` | `مقضية: Y` | `فائتة غير مقضية: Z`.
- **7-Column RTL Weekday Grid (`السبت` / `الأحد` .. `الجمعة`)**:
  - Each day cell displays the day number + a **5-Segment Horizontal Bar** (`Row` in RTL so index 0 `الفجر` is rightmost and index 4 `العشاء` is leftmost):
    - Each segment is a rounded `6x6` or `flex: 1, height: 5` capsule colored by `PrayerStatusColors`.
    - `qadaDone` segment renders emerald with a gold outline/dot so healed calendar days look visibly complete while preserving history!
    - Days where all 5 prayers are `doneOnTime` or `qadaDone` get a soft green card tint.
- `**DayDetailBottomSheet` (shown on day tap or inline below calendar)**:
  - Lists all 5 prayers of selected date with their computed times and current status badge, allowing 1-tap status edits for any past/today prayer (never allowing future prayers after `now` to be marked done).

### 5.5 Screen 4: `QadaScreen` (`القضاء` — Tab 3)

- **Global Debt Hero Card**:
  - Big remaining count (`إجمالي الصلوات المتبقية`), breakdown (`فوائت قديمة مخصصة: X` + `فوائت التقويم: Y`), linear progress bar (`completedQadaLogs / (completedQadaLogs + currentTotalDebt)`), and 7-day pace estimate (`"بمعدل X قضاء يوميا، تختم الفوائت خلال Y يوم"`).
  - Top-bar actions: `"تراجع عن آخر قضاء"` (enabled when `qada_logs` non-empty) and `"حاسبة / إضافة فوائت"`.
- **5 Per-Prayer Cards (`الفجر، الظهر، العصر، المغرب، العشاء`)**:
  - Header: Prayer name + rakah badge (`ركعتان` / `4 ركعات` / `3 ركعات`) + total remaining badge.
  - Sub-row pills: `رصيد مخصص: X` and `فوائت التقويم: Y` (when `X == 0 && Y > 0`, displays helper hint `"الضغط الآن يحوّل فوائت التقويم إلى مقضية تلقائيا"`).
  - Primary button: **"قضيت صلاة [الصلاة] (-1)"** + secondary icon button `edit` to adjust `custom_debts[prayer]` directly.
  - When `payOneQada` heals a calendar date (`QadaResolvedSource.calendar`), show a SnackBar: `"تقبل الله! تم تحويل صلاة [الصلاة] ليوم YYYY-MM-DD في التقويم إلى مقضية"` with `"تراجع"` action.

### 5.6 Screen 5: `SettingsScreen` (`الإعدادات` — Tab 4)

Organized into 4 clean RTL cards:

1. **المظهر والألوان**: `SegmentedButton` for `ThemeMode` (`تلقائي / فاتح / داكن`), 8 circular color preset buttons with animated selection ring, and `"اختيار لون مخصص..."` button opening the HSV color picker dialog.
2. **النسخ الاحتياطي والاستعادة (قاعدة البيانات)**:
   - Shows `آخر نسخة احتياطية: ...`.
   - Two side-by-side export buttons: `"حفظ ملف DB"` (`FilePicker.saveFile`) and `"مشاركة ملف DB"` (`SharePlus.instance.share`).
   - Full-width outlined button: `"استيراد قاعدة بيانات (.db)"` (`FilePicker.pickFiles` -> validation -> preview confirmation dialog -> atomic restore).
3. **المواقيت والتنبيهات المتكررة**:
   - Location & calculation method + Madhab + per-prayer minute offsets (`-30..+30`).
   - `فاصل تكرار التنبيه عند عدم الصلاة`: `10 / 15 / 20 / 30 دقيقة`.
   - `تذكير قبل الأذان`: `بدون / 5 / 10 / 15 / 20 دقيقة`.
   - `نهاية تكرار الفجر`: `عند الشروق (موصى به)` vs `حتى الظهر`.
   - `نهاية تكرار العشاء ليلا`: `عند منتصف الليل الشرعي (لعدم الإيقاظ ليلا)` vs `حتى الفجر`.
   - Custom alarm audio selector (`الصوت الافتراضي للنظام` vs `"اختيار ملف صوتي من الجهاز"`).
4. **موثوقية العمل في الخلفية (أندرويد)**:
   - Live green/amber status rows for Notifications, Exact Alarms, Full-Screen Intent, and Ignore Battery Optimizations with `"تفعيل"` buttons.
   - Expandable Arabic guide `"تعليمات هواتف شاومي وسامسونج وأوبو"` explaining Autostart / Unrestricted Battery settings.

### 5.7 Overlay Screen: `AlarmRingScreen` (`lib/features/alarms/alarm_ring_screen.dart`)

- Triggered automatically when `Alarm.ringing` emits a non-empty `AlarmSet`.
- Full-screen high-contrast RTL layout with pulsing mosque/bell icon, large prayer title (`حان وقت صلاة الفجر`), current time, and reminder subtitle (`التذكير رقم X`).
- Primary extra-large emerald button: **"صليت (إيقاف وتسجيل الصلاة)"** -> calls `Alarm.stop(id)`, marks `(dateKey, prayer)` as `done_on_time`, cancels remaining slots, schedules next prayer, pops screen.
- Secondary outlined button: **"تذكير بعد [Interval] دقيقة"** -> calls `Alarm.stop(id)`, ensures next periodic slot `< nagCutoffAt` is armed, pops screen.

---

## 6. Critical Implementation Tips & Pitfalls for the Coding Agent

1. **Use Current Plugin APIs (Verified Against Latest Docs)**:
   - `**alarm` v5+**: Listen to `Alarm.ringing.listen((AlarmSet alarmSet) { ... })` — do **not** use `Alarm.ringStream` (deprecated). Alarm `id` must never be `0` or `-1` (`AlarmId.build` starts at `1,000,000`).
   - `**share_plus` v11+**: Use `SharePlus.instance.share(ShareParams(files: [XFile(...)], ...))` — do **not** use deprecated `Share.shareXFiles`.
   - `**file_picker` v10+**: Check whether the resolved version exposes static `FilePicker.pickFiles` / `FilePicker.saveFile` or `FilePicker.platform.`* via IDE/analyzer right after `flutter pub get`, and always pass `bytes: Uint8List` to `saveFile` on Android SAF!
   - `**geolocator` v14+**: Pass `locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 12))` to `Geolocator.getCurrentPosition` (avoid deprecated `desiredAccuracy:` named arg).
   - `**riverpod**`: Use `Notifier` / `AsyncNotifier` with constructor tear-offs (`NotifierProvider<MyNotifier, MyState>(MyNotifier.new)`), never legacy `StateNotifier`.
2. **Never Reuse the Same `zonedSchedule` ID Across Multiple Slots**:
   - Reusing an ID in `zonedSchedule(id, ...)` overwrites Android's `PendingIntent` in `AlarmManager` so earlier reminders silently disappear. Give every `(dateKey, prayer, slotIndex)` its own `AlarmId.build(...)`, and pass `timeoutAfter: timeoutMs` in `AndroidNotificationDetails` so Android automatically clears the previous notification banner when the next slot or next prayer arrives.
3. **Stay Well Below Android's 500 Concurrent Alarm Limit**:
   - Only pre-schedule a rolling **24-to-30-hour** horizon (~60-95 slots total across all 5 prayers). Replenish via app foreground resume + the 12-hour `Workmanager` periodic job (`Workmanager().registerPeriodicTask('muslim_pack_replenish', 'replenish_schedule', frequency: const Duration(hours: 12), existingWorkPolicy: ExistingPeriodicWorkPolicy.keep)`).
4. **SQLite WAL Multi-Isolate Discipline**:
   - Always enable WAL in `onConfigure` (`await db.setJournalMode('WAL')`).
   - In `notificationTapBackground` and `callbackDispatcher`, open SQLite with `singleInstance: false` and `rollbackActiveTransactionOnOpen: false`, and **never** call `db.close()` inside background isolates.
   - Before `VACUUM INTO targetPath`, always delete `targetPath` if it already exists on disk.
5. **Cross-Midnight Isha & Pre-Install Dates**:
   - Never mark dates before `app_settings['tracking_start_date']` as `missed`.
   - Between `00:00` and `todayFajr`, always check `yesterday`'s Isha window so late-night users see and complete tonight's Isha under yesterday's `date_key`.
6. **Desktop Unit Testing with `sqflite_common_ffi`**:
   - Initialize `sqfliteFfiInit(); databaseFactory = databaseFactoryFfi;` in `test/` `setUpAll` so all database, Qada queue, reconciliation, and `.db` backup/restore tests execute locally on Windows in seconds via `flutter test`.