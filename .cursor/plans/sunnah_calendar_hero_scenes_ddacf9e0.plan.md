---
name: sunnah_calendar_hero_scenes
overview: Implement Sunnah & Nawafil tracking (with zero reminders, revealed upon fard completion), internal 4-tier visual elevation styles on Calendar days, configurable Nokia-style retro pixel and modern vector time-of-day illustrations on the Home Hero Card, and fix the Home Hero Card mark-done persistence bug.
todos:
  - id: fix-hero-and-qada-bugs
    content: Fix Home Hero Card activePrayerIsPending bug (hiding mark-done button once prayed) and fix QadaRepository.payOneQada SQLite transaction deadlock
    status: pending
  - id: db-v2-settings-backup
    content: Upgrade SQLite schema v1->v2 with daily_sunnahs table, add new AppSettings fields, and update DatabaseBackupService for v1/v2 compatibility
    status: pending
  - id: sunnah-nawafil-feature
    content: Implement Sunnah & Nawafil domain catalog, SunnahRepository, Riverpod state integration, inline prayer-done Sunnah strip, Nawafil card/picker, and DayDetailSheet Sunnah section
    status: pending
  - id: calendar-tier-styles
    content: Implement internal 4-tier CalendarDayTierResolver, CalendarTierPalette ThemeExtension, and updated CalendarScreen cell styling & non-gamey legend
    status: pending
  - id: hero-time-illustrations
    content: Implement 8-timespan DayTimespan resolver, Retro Nokia Pixel-Art painter, Smooth Vector Horizon painter, Minimal Gradient fallback, and HeroSceneBackground wrapper
    status: pending
  - id: settings-configuration
    content: Add Settings UI sections for Hero Scene style/animation/8-timespan live preview, Calendar tier toggle, and Sunnah & Nawafil configuration
    status: pending
  - id: tests-and-verification
    content: Add unit & widget tests for v1->v2 migration, backup compatibility, Sunnah & CalendarDayTier rules, 8-timespan resolver, and Hero Card bug fix; run flutter test
    status: pending
isProject: false
---

# Muslim Pack: Sunnah & Nawafil, Calendar Visual Tiers, Time-of-Day Hero Scenes, and Home Bug Fix

## Architecture & Data Flow Overview

```mermaid
flowchart TD
  AppSettings["AppSettings (app_settings table)"] --> TodayNotifier
  AppSettings --> CalendarNotifier
  AppSettings --> HeroSceneWidget
  DailyPrayers["daily_prayers (SQLite)"] --> TodayNotifier
  DailyPrayers --> CalendarNotifier
  DailySunnahs["daily_sunnahs (SQLite v2)"] --> TodayNotifier
  DailySunnahs --> CalendarNotifier
  TodayNotifier --> HeroCard["Home HeroCard (fixed isActive + 8-timespan scene)"]
  TodayNotifier --> PrayerRow["PrayerRow (reveals linked Sunnah strip on done)"]
  TodayNotifier --> NawafilCard["Daily & Occasional Nawafil Card"]
  CalendarNotifier --> TierResolver["CalendarDayTierResolver (internal 4-tier engine)"]
  TierResolver --> CalendarCell["Calendar _DayCell (visual elevation styles)"]
  DailySunnahs --> BackupService["DatabaseBackupService (v1 & v2 compatible)"]
```

---

## 1. Critical Bug Fixes

### 1.1 Home Hero Card "Mark Done" Button Persistence Bug
- **Root Cause**: In [lib/features/today/today_screen.dart](lib/features/today/today_screen.dart) (`_HeroCard`, lines 262-270), `isActive` checks `active != null && !(isCrossMidnight && !state.crossMidnightIshaPending)`, which only inspects completion when `active.dateKey != state.dateKey`. For daytime prayers (`Fajr` through pre-midnight `Isha`), `isCrossMidnight` is `false`, so `isActive` stays `true` even after `statusFor(active.prayer)` becomes `doneOnTime` or `qadaDone`.
- **Fix in [lib/providers/app_providers.dart](lib/providers/app_providers.dart)**:
  - Add a computed getter on `TodayState`:
    ```dart
    bool get activePrayerIsPending {
      final current = active;
      if (current == null) return false;
      if (current.dateKey != dateKey) return crossMidnightIshaPending;
      return !statusFor(current.prayer).isCompleted;
    }

    PrayerType? get recentlyCompletedActivePrayer {
      final current = active;
      if (current == null || activePrayerIsPending) return null;
      return current.prayer;
    }
    ```
- **Fix in [lib/features/today/today_screen.dart](lib/features/today/today_screen.dart)**:
  - In `_HeroCard`, set `final isActive = state.activePrayerIsPending;`.
  - When `isActive` is `true`: display `active!.prayer`, `active.window`, label `"الصلاة الحالية"`, countdown to `nagCutoffAt`/`missedCutoffAt`, and the `"صليت الصلاة الآن"` button.
  - When `isActive` is `false`: immediately transition to `state.nextWindow.prayer` and `state.nextWindow`, label `"الصلاة القادمة"`, countdown to `state.nextWindow.startAt`, and **omit the mark-done button completely**.
  - When `state.recentlyCompletedActivePrayer != null` (current window still open, already prayed): display a small passive completion pill in the card header (e.g., `"✓ تمت صلاة الظهر"`) with no action button.
  - Also isolate the 1-second countdown ticker into a dedicated `_CountdownText` widget so `_TodayBody` and the Hero illustration do not rebuild every second.

### 1.2 SQLite Deadlock Fix (Unblocks Test Suite)
- **Root Cause**: In [lib/data/repositories/qada_repository.dart](lib/data/repositories/qada_repository.dart) (line 121), `payOneQada` calls `_prayerRepository.countMissedByPrayer()` without passing `executor: txn` inside `db.transaction((txn) async { ... })`, deadlocking SQLite.
- **Fix**: Change line 121 to `final missed = await _prayerRepository.countMissedByPrayer(executor: txn);`.

---

## 2. Database Migration (v1 -> v2), Settings Dictionary, & Backup Compatibility

### 2.1 SQLite Schema Upgrade in [lib/data/local/app_database.dart](lib/data/local/app_database.dart)
- Bump `schemaVersion` from `1` to `2`.
- Add `onUpgrade: _onUpgrade` in `openDatabase(...)` and extract a shared `_createSunnahTables(Database db)` called from both `_onCreate` and `_onUpgrade` (when `oldVersion < 2`):
  ```sql
  CREATE TABLE IF NOT EXISTS daily_sunnahs (
    date_key TEXT NOT NULL,
    sunnah_key TEXT NOT NULL,
    rakahs INTEGER NOT NULL DEFAULT 2 CHECK (rakahs > 0),
    completed_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    PRIMARY KEY (date_key, sunnah_key)
  );
  CREATE INDEX IF NOT EXISTS idx_daily_sunnahs_date
    ON daily_sunnahs (date_key ASC);
  ```
- **Invariant**: Presence of a row in `daily_sunnahs` means completed with `rakahs`; unchecking deletes the row. `ReminderSchedulerService` and `PrayerReconciliationService` MUST NEVER read or touch `daily_sunnahs` (no reminders, no missed status, no Qada debt).

### 2.2 New Settings Fields in [lib/domain/models/app_settings.dart](lib/domain/models/app_settings.dart)
Add fields, `defaultValues`, `copyWith`, `toMap`, and `fromMap` (with safe fallbacks for missing keys so old v1 backups load cleanly):
- `heroSceneStyle` (`HeroSceneStyle`, key `hero_scene_style`, default `'retro_pixel'`): values `'retro_pixel'`, `'smooth_vector'`, `'minimal_gradient'`.
- `heroSceneAnimated` (`bool`, key `hero_scene_animated`, default `'true'`).
- `sunnahEnabled` (`bool`, key `sunnah_enabled`, default `'true'`).
- `sunnahShowNonConfirmed` (`bool`, key `sunnah_show_non_confirmed`, default `'false'`).
- `sunnahShowDailyNawafilCard` (`bool`, key `sunnah_show_daily_nawafil_card`, default `'true'`).
- `sunnahShowWitrAfterIsha` (`bool`, key `sunnah_show_witr_after_isha`, default `'true'`).
- `sunnahDisabledKeys` (`Set<String>`, key `sunnah_disabled_keys_json`, default `'[]'`).
- `sunnahDefaultRakahs` (`Map<String, int>`, key `sunnah_default_rakahs_json`, default `'{}'`).
- `calendarTierStylesEnabled` (`bool`, key `calendar_tier_styles_enabled`, default `'true'`).

### 2.3 Backup & Restore Compatibility in [lib/services/database_backup_service.dart](lib/services/database_backup_service.dart)
- Keep `requiredTables` at the 4 original tables (`daily_prayers`, `custom_debts`, `qada_logs`, `app_settings`) so older v1 `.db` backups remain valid and restorable.
- In `inspectFile`: check if `names.contains('daily_sunnahs')`; if so, query `SELECT COUNT(*) AS cnt FROM daily_sunnahs` and attach `totalSunnahsCompleted` to `BackupInspectionResult` in [lib/domain/models/backup_models.dart](lib/domain/models/backup_models.dart).
- In `confirmRestoreBackup`: check if `daily_sunnahs` exists in staging DB. Inside the atomic `liveDb.transaction`: always `await txn.delete('daily_sunnahs')`, and if staging has rows, insert them.

---

## 3. Sunnah & Nawafil Engine, Repository, and UI/UX

### 3.1 Domain Models: Create [lib/domain/models/sunnah_models.dart](lib/domain/models/sunnah_models.dart)
- `enum SunnahCategory`:
  - `rawatibConfirmed` (`'rawatib_confirmed'`, `'السنن الرواتب المؤكدة'`)
  - `rawatibNonConfirmed` (`'rawatib_non_confirmed'`, `'السنن غير المؤكدة'`)
  - `dailyNawafil` (`'daily_nawafil'`, `'النوافل اليومية المستقلة'`)
  - `occasionalNawafil` (`'occasional_nawafil'`, `'نوافل الأسباب والتطوع'`)
- `enum SunnahTiming`: `beforeFard`, `afterFard`, `independent`, `occasional`.
- `enum SunnahType` with fields `(dbKey, nameAr, category, timing, linkedPrayer, defaultRakahs, minRakahs, maxRakahs, rakahStep, fridayNameAr?)`:
  - **Confirmed Rawatib (5 items, 12 rak'ahs)**:
    - `fajrBefore` (`'fajr_before'`, `'سنة الفجر القبلية'`, `fajr`, `beforeFard`, `2`, fixed)
    - `dhuhrBefore` (`'dhuhr_before'`, `'سنة الظهر القبلية'`, `dhuhr`, `beforeFard`, `4`, min `2`, max `4`, step `2`, fridayNameAr: `'نفل قبل الجمعة'`)
    - `dhuhrAfter` (`'dhuhr_after'`, `'سنة الظهر البعدية'`, `dhuhr`, `afterFard`, `2`, min `2`, max `4`, step `2`, fridayNameAr: `'سنة الجمعة البعدية'`)
    - `maghribAfter` (`'maghrib_after'`, `'سنة المغرب البعدية'`, `maghrib`, `afterFard`, `2`, fixed)
    - `ishaAfter` (`'isha_after'`, `'سنة العشاء البعدية'`, `isha`, `afterFard`, `2`, fixed)
  - **Non-Confirmed Prayer-Linked Sunnahs (4 items)**:
    - `dhuhrAfterExtra` (`'dhuhr_after_extra'`, `'ركعتان إضافيتان بعد الظهر'`, `dhuhr`, `afterFard`, `2`, fixed)
    - `asrBefore` (`'asr_before'`, `'سنة العصر القبلية'`, `asr`, `beforeFard`, `4`, min `2`, max `4`, step `2`)
    - `maghribBefore` (`'maghrib_before'`, `'سنة المغرب القبلية'`, `maghrib`, `beforeFard`, `2`, fixed)
    - `ishaBefore` (`'isha_before'`, `'سنة العشاء القبلية'`, `isha`, `beforeFard`, `2`, fixed)
  - **Independent Daily Nawafil (4 items)**:
    - `ishraq` (`'ishraq'`, `'صلاة الإشراق'`, `null`, `independent`, `2`, min `2`, max `4`, step `2`)
    - `duha` (`'duha'`, `'صلاة الضحى'`, `null`, `independent`, `2`, min `2`, max `12`, step `2`)
    - `witr` (`'witr'`, `'صلاة الوتر'`, `null`, `independent`, `3`, min `1`, max `11`, step `2`)
    - `qiyam` (`'qiyam'`, `'قيام الليل / التهجد'`, `null`, `independent`, `2`, min `2`, max `20`, step `2`)
  - **Occasional / Reason-Based Nawafil (9 items)**:
    - `tahiyyatMasjid` (`'tahiyyat_masjid'`, `'تحية المسجد'`, `2`, max `4`, step `2`)
    - `sunnahWudu` (`'sunnah_wudu'`, `'سنة الوضوء'`, `2`, max `4`, step `2`)
    - `istikharah` (`'istikharah'`, `'صلاة الاستخارة'`, `2`, fixed)
    - `tawbah` (`'tawbah'`, `'صلاة التوبة'`, `2`, fixed)
    - `hajah` (`'hajah'`, `'صلاة الحاجة'`, `2`, fixed)
    - `tarawih` (`'tarawih'`, `'صلاة التراويح'`, `8`, min `2`, max `20`, step `2`)
    - `kusuf` (`'kusuf'`, `'صلاة الكسوف / الخسوف'`, `2`, fixed)
    - `eid` (`'eid'`, `'صلاة العيد'`, `2`, fixed)
    - `generalNafl` (`'general_nafl'`, `'نفل مطلق'`, `2`, min `2`, max `40`, step `2`)
- Helper methods on `SunnahCatalog`:
  - `linkedForPrayer(PrayerType prayer, AppSettings settings, {required bool isFriday})`: returns enabled confirmed Rawatib for that prayer, plus enabled non-confirmed Sunnahs if `settings.sunnahShowNonConfirmed`, plus `SunnahType.witr` for `PrayerType.isha` if `settings.sunnahShowWitrAfterIsha && !settings.sunnahDisabledKeys.contains('witr')`.
  - `requiredRawatibForDate(DateTime date, AppSettings settings)`: returns confirmed Rawatib required for the day (excluding `dhuhrBefore` on Fridays so Friday Jumu'ah is fair), filtered by `!sunnahDisabledKeys.contains(...)`.
  - `isDailyNaflActiveNow(SunnahType type, PrayerDayTimes times, DateTime now)`:
    - `ishraq`: `sunrise + 15m` to `sunrise + 45m`
    - `duha`: `sunrise + 15m` to `dhuhr - 15m`
    - `witr` / `qiyam`: `isha` to `tomorrowFajr` (and pre-Fajr `00:00..fajr` of today)
- `DailySunnahEntry` model: `(dateKey, sunnah, rakahs, completedAt, updatedAt)` with `toMap` / `fromMap`.

### 3.2 Repository: Create [lib/data/repositories/sunnah_repository.dart](lib/data/repositories/sunnah_repository.dart)
- Methods:
  - `getByDateKey(String dateKey)` -> `Future<Map<SunnahType, DailySunnahEntry>>`
  - `getBetween(String startKey, String endKey)` -> `Future<Map<String, Map<SunnahType, DailySunnahEntry>>>`
  - `toggle(String dateKey, SunnahType sunnah, {required int defaultRakahs, DateTime? now})` -> inserts if absent, deletes if present, returns new `bool` state.
  - `upsertRakahs(String dateKey, SunnahType sunnah, int rakahs, {DateTime? now})` -> sets custom rak'ah count for that day.
  - `remove(String dateKey, SunnahType sunnah)` -> deletes row.

### 3.3 Providers in [lib/providers/app_providers.dart](lib/providers/app_providers.dart)
- Add `sunnahRepositoryProvider`.
- Extend `TodayState` with `Map<SunnahType, DailySunnahEntry> sunnahEntries` (loaded in `TodayNotifier._load`).
- Add `TodayNotifier.toggleSunnah(SunnahType sunnah, {String? dateKey})` and `setSunnahRakahs(SunnahType sunnah, int rakahs, {String? dateKey})`: updates DB, refreshes `todayProvider`, invalidates `calendarProvider`.
- Extend `CalendarState` with `Map<String, Map<SunnahType, DailySunnahEntry>> sunnahsByDay` (loaded via single range query `getBetween(first, last)` in `CalendarNotifier._load`) and `CalendarNotifier.toggleSunnah(String dateKey, SunnahType sunnah)` / `setSunnahRakahs(...)`.
- Add `SettingsNotifier` setters for all new Sunnah, Hero Scene, and Calendar settings (all with `reschedule: false` since none affect alarms!).

### 3.4 UI/UX on Home & Calendar Day Detail
- **Inline Sunnah Strip on Completed Prayers** ([lib/features/today/today_screen.dart](lib/features/today/today_screen.dart)):
  - Inside `_PrayerRow`, below the main row, wrap an `AnimatedSize(duration: 240ms, curve: Curves.easeOutCubic)` child.
  - Render the strip ONLY when `settings.sunnahEnabled && status.isCompleted && linkedSunnahs.isNotEmpty`.
  - Visual design: thin subtle divider (`outlineVariant`, `alpha: 0.35`), tiny label `"السنن المرتبطة:"` (`labelSmall`), and a `Wrap` of interactive `FilterChip`-style pills showing e.g. `قبلية الظهر (4)` / `بعدية الظهر (2)`.
  - Tap toggles completion immediately with `HapticFeedback.selectionClick()`. Long-press on flexible-rak'ah chips opens a compact rak'ah stepper bottom sheet (`2 / 4 / 6 ...` or `1 / 3 / 5 ...` for Witr).
  - Cross-midnight Isha note: if yesterday's Isha is marked done, keep Today's timeline focused on today's prayers (yesterday's Isha sunnahs can be edited in Calendar Day Detail).
- **Daily & Occasional Nawafil Card** (create [lib/features/today/nawafil_card.dart](lib/features/today/nawafil_card.dart)):
  - Placed below `_PrayerTimeline` on `TodayScreen` when `settings.sunnahEnabled && settings.showDailyNawafilCard`.
  - Header: icon + `"السنن والنوافل اليومية"` + badge showing today's total extra rak'ahs (e.g. `"8 ركعات"` when `> 0`).
  - Body:
    - Row/Wrap of enabled `dailyNawafil` chips (`الإشراق`, `الضحى`, `الوتر`, `قيام الليل`). Any nafl currently in its time window shows a soft primary outline or subtle `"وقتها الآن"` dot. Completed chips show rak'ah count and a small tap-to-edit stepper icon.
    - Any logged `occasionalNawafil` for today appear below as checked removable chips.
    - Trailing `OutlinedButton.icon` / `TextButton.icon` (`"+ تسجيل نافلة أخرى"`) opening a `NawafilPickerSheet` listing all 9 occasional Nawafil (grouped cleanly with short Arabic descriptions + rak'ah stepper before adding).
- **Calendar Day Detail Integration** ([lib/features/calendar/day_detail_sheet.dart](lib/features/calendar/day_detail_sheet.dart)):
  - Make the sheet scrollable (`DraggableScrollableSheet` or `SingleChildScrollView`) so 5 fard rows + Sunnahs never overflow on small phones.
  - Below the 5 fard prayers (when `settings.sunnahEnabled && tracked`), show `"السنن والرواتب"` (grouped toggle chips for linked Sunnahs + Daily Nawafil + button to add occasional Nawafil for that date). Toggling updates the day's Calendar visual elevation immediately.

---

## 4. Calendar Internal 4-Tier Visual Elevation System

### 4.1 Internal Tier Model & Resolver: Create [lib/domain/models/calendar_day_tier.dart](lib/domain/models/calendar_day_tier.dart)
- **STRICT PRODUCT RULE**: The tier names (`rare`, `epic`, `legendary`, `mythic`) are **insiders-only code identifiers**. NEVER display RPG/game words (`نادر`, `ملحمي`, `أسطوري`, `خرافي`, `Rare`, `Epic`, `Legendary`, `Mythic`) anywhere in user-facing text, tooltips, legends, or dialogs.
- `enum CalendarDayTier { none, rare, epic, legendary, mythic }`
- `CalendarDayTierResolver.resolve(...)`:
  - Returns `none` if `!tracked`, or `!settings.calendarTierStylesEnabled`, or fewer than 5 fards are completed (`doneOnTime` or `qadaDone`).
  - Returns `rare` if all 5 fards are completed and at least one is `qadaDone`.
  - Otherwise all 5 fards are `doneOnTime`:
    - If `!settings.sunnahEnabled`: return `epic`.
    - Compute `requiredRawatib = SunnahCatalog.requiredRawatibForDate(date, settings)`.
    - If `requiredRawatib.isEmpty` or not every item is in `completedSunnahs`: return `epic`.
    - Check daily Nawafil completion for top tier: `duha`, `witr`, and `qiyam` (excluding any the user explicitly disabled; if all three are disabled, require at least 1 other enabled daily nafl). If all active daily Nawafil are completed: return `mythic`; else return `legendary`.

### 4.2 Visual Styling Theme Extension: Create [lib/core/theme/calendar_tier_styles.dart](lib/core/theme/calendar_tier_styles.dart)
Define `CalendarTierPalette extends ThemeExtension<CalendarTierPalette>` with carefully balanced Light and Dark palettes (registered in [lib/core/theme/app_theme.dart](lib/core/theme/app_theme.dart)) so all tiers remain visually distinct from each other AND from any user-picked primary theme seed:
- `none`: Neutral `surfaceContainerLow` fill, `outlineVariant` 1px border, no glow.
- `rare` (All 5 w/ Qada): Cool **silver-sapphire/teal sheen** — subtle diagonal linear gradient fill (`#0EA5E9` / `#14B8A6` at `0.10-0.16` alpha), crisp 1.4px gradient border, tiny solid circle glint (`4px`) at top-end corner.
- `epic` (All 5 on time): Rich **emerald-amethyst** — diagonal gradient fill (`#10B981` -> `#8B5CF6` at `0.14-0.22` alpha), 1.6px vivid gradient border, soft outer shadow glow (`blurRadius: 6`, `alpha: 0.22`), small 4-point star icon (`9px`) at top-end corner.
- `legendary` (All 5 + Rawatib): Radiant **metallic gold** — warm amber-gold gradient fill (`#D97706` -> `#FDE68A` at `0.18-0.26` alpha in light, `#B45309` -> `#F59E0B` at `0.22-0.30` in dark), 1.8px bright gold gradient border, warm golden halo `BoxShadow`, refined gold star/sparkle accent (`10px`) at top-end corner.
- `mythic` (All 5 + Rawatib + Daily Nawafil): Luminous **iridescent pearl / prismatic** — multi-stop gradient border (gold -> cyan -> lavender -> gold) painted via a lightweight `CustomPainter` with a gentle continuous shimmer sweep (period `4.5s`, paused when `MediaQuery.disableAnimationsOf(context)` is true), soft luminous outer glow, crisp diamond/burst icon (`10px`) at top-end corner.

### 4.3 Calendar Grid & Legend Updates in [lib/features/calendar/calendar_screen.dart](lib/features/calendar/calendar_screen.dart)
- Compute `tier = CalendarDayTierResolver.resolve(...)` for each day cell.
- Use a single shared `AnimationController` at `_CalendarBody` level ONLY when at least one visible day in the current month has `CalendarDayTier.mythic` (zero animation overhead when no mythic days are on screen!).
- **Today + Tier coexistence**: When `isToday == true`, highlight the day number inside a compact circular/pill badge (`colorScheme.primary` fill + `onPrimary` bold text) rather than overwriting the earned tier border, so both `"اليوم"` and the day's earned visual frame shine together.
- **Legend**: Keep the 4 prayer-bar status dots, and when `calendarTierStylesEnabled` is true, add a compact visual swatch strip with plain, dignified descriptive Arabic labels (NO game words): `"مكتمل بقضاء"`, `"فروض كاملة"`, `"فروض ورواتب"`, `"فروض ورواتب ونوافل"`.

---

## 5. Time-of-Day Hero Card Illustrations (Retro Nokia Pixel-Art + Smooth Vector + Minimal)

### 5.1 Astronomical 8-Timespan Resolver: Create [lib/domain/models/day_timespan.dart](lib/domain/models/day_timespan.dart)
- `enum DayTimespan`:
  1. `preDawn` (`'الفجر'`) — `today.fajr` to `today.sunrise`
  2. `sunrise` (`'الشروق'`) — `today.sunrise` to `today.sunrise + 45m`
  3. `morningDuha` (`'الضحى'`) — `today.sunrise + 45m` to `today.dhuhr`
  4. `midday` (`'الظهيرة'`) — `today.dhuhr` to `today.asr`
  5. `afternoon` (`'العصر'`) — `today.asr` to `today.maghrib - 30m`
  6. `sunset` (`'المغرب'`) — `today.maghrib - 30m` to `today.isha`
  7. `night` (`'العشاء والليل'`) — `today.isha` to `today.middleOfTheNight` (or `00:00` to `yesterday.middleOfTheNight` if midnight < Islamic midnight)
  8. `lateNight` (`'الثلث الأخير'`) — `middleOfTheNight` to next `fajr`
- `DayTimespanSnapshot(timespan, progress)` where `progress` in `[0.0, 1.0]` drives the sun/moon arc position across the sky!
- Handle cross-midnight (`00:00 <= now < today.fajr`) accurately by consulting `yesterdayTimes.middleOfTheNight` via `PrayerTimeService.timesFor(yesterday)` (store `yesterdayMiddleOfTheNight` on `PrayerDayTimes` or compute in `TodayNotifier._load`).

### 5.2 Scene Rendering Engine: Create `lib/features/today/hero_scene/`
Create 3 focused files:
- [lib/features/today/hero_scene/hero_scene_palettes.dart](lib/features/today/hero_scene/hero_scene_palettes.dart):
  - Defines sky gradient stops (3-4 colors), sun/moon colors, cloud colors, horizon/mosque silhouette color, lit-window color, and guaranteed high-contrast `foregroundColor` + `scrimColor` for all 8 `DayTimespan` values.
  - Scrim rule: Always paint a soft vertical/directional scrim (`alpha: 0.22-0.38`) behind the foreground text column so white or dark text maintains >= 4.5:1 contrast across every single timespan.
- [lib/features/today/hero_scene/retro_pixel_scene_painter.dart](lib/features/today/hero_scene/retro_pixel_scene_painter.dart):
  - Authentic old Nokia animated GIF aesthetic!
  - Virtual low-res pixel canvas (`72` columns x `40` rows), mapped via exact integer cell rectangles (`isAntiAlias = false`) so every pixel edge is razor-sharp.
  - Quantized animation phase (`step = (phase * 24).floor()`, ~4-5 FPS stepped feel like an old Nokia GIF!).
  - Distinct per-timespan pixel art elements:
    - Stepped dithered sky bands (checkerboard dithering between sky color bands!).
    - Pixel mosque silhouette along the bottom horizon (central dome, crescent finial, twin minarets, low horizon hills/palms).
    - Celestial body positioned along a parabolic arc using `progress`: pixel sun with alternating 2-frame stepped rays (`sunrise`, `morningDuha`, `midday`, `afternoon`, `sunset`) or pixel crescent moon (`preDawn`, `night`, `lateNight`).
    - Animated pixel details: twinkling 1px / `+`-shaped stars (`preDawn`, `night`, `lateNight`), drifting pixel clouds (`sunrise`..`sunset`), pixel birds gliding (`sunrise`, `afternoon`), warm flickering amber mosque windows & lanterns (`sunset`, `night`, `lateNight`), and a periodic gentle pixel shooting star (`lateNight`).
- [lib/features/today/hero_scene/smooth_vector_scene_painter.dart](lib/features/today/hero_scene/smooth_vector_scene_painter.dart):
  - Modern calm Islamic horizon vector illustration using anti-aliased `Path` silhouettes (layered distant dunes/hills, graceful mosque dome + twin minarets), soft radial-gradient sun/moon halo, translucent smooth clouds, twinkling soft stars, and glowing lantern windows at dusk/night, with smooth 60fps drift.
- [lib/features/today/hero_scene/hero_scene_background.dart](lib/features/today/hero_scene/hero_scene_background.dart):
  - Stateful widget accepting `(timespan, progress, style, animated, child)`.
  - Manages an internal `AnimationController` (paused when `!animated`, `style == minimalGradient`, `MediaQuery.disableAnimationsOf(context)`, or app lifecycle is inactive/paused via `WidgetsBindingObserver`).
  - Wraps the painter in `ClipRRect(borderRadius: 26)` + `RepaintBoundary` so it stays completely isolated from the 1-second countdown widget.
  - When `style == minimalGradient`: renders the clean theme-tinted gradient with zero painter overhead.

---

## 6. Settings UI Additions in [lib/features/settings/settings_screen.dart](lib/features/settings/settings_screen.dart)

Add clean Arabic RTL configuration controls without cluttering existing cards:
- **In Appearance Card** (`المظهر والألوان`):
  - Add `"مشهد بطاقة المواقيت"` section:
    - `SegmentedButton<HeroSceneStyle>`: `بيكسل كلاسيكي` / `رسوم هادئة` / `تدرج بسيط`.
    - `SwitchListTile`: `"تحريك المشهد"` (disabled/hidden when `minimalGradient` is selected).
    - **Interactive 8-Timespan Preview**: compact live `HeroSceneBackground` preview box (~110px tall) + horizontal chip selector (`الفجر`, `الشروق`, `الضحى`, `الظهيرة`, `العصر`, `المغرب`, `العشاء`, `السحر`) so the user can inspect any timespan immediately.
  - Add `SwitchListTile`: `"تمييز الأيام المكتملة في التقويم"` (`calendarTierStylesEnabled`).
- **New Card: `"السنن والنوافل"`** (placed right after Prayer Settings or Appearance):
  - Subtitle note: `"لا توجد تنبيهات أو قضاء للسنن والنوافل؛ تظهر تلقائياً بعد تسجيل الصلاة."`
  - Master `SwitchListTile`: `"تفعيل تتبع السنن والنوافل"` (`sunnahEnabled`).
  - When enabled:
    - `SwitchListTile`: `"إظهار السنن غير المؤكدة"` (subtitle: `"قبل العصر والمغرب والعشاء، وركعتان إضافيتان بعد الظهر"`).
    - `SwitchListTile`: `"إظهار بطاقة النوافل اليومية"` (subtitle: `"الضحى والوتر وقيام الليل ونوافل الأسباب"`).
    - `SwitchListTile`: `"إظهار الوتر ضمن سنن العشاء"`.
    - `ExpansionTile`: `"تخصيص السنن وعدد الركعات الافتراضي"` listing Confirmed Rawatib, Non-Confirmed, and Daily Nawafil with per-item enable switches and compact rak'ah steppers (`-` / `+`) for flexible prayers (`الضحى`, `الوتر`, `قيام الليل`, `قبلية الظهر`, `قبلية العصر`).

---

## 7. Implementation & Testing Pitfalls for the Coding Agent

- **No RPG Words Leak**: Audit [lib/core/constants/arabic_strings.dart](lib/core/constants/arabic_strings.dart) and all calendar widgets to guarantee zero occurrence of `"نادر"`, `"ملحمي"`, `"أسطوري"`, `"خرافي"`, `"Rare"`, `"Epic"`, `"Legendary"`, `"Mythic"` in user-facing UI.
- **Zero Reminders for Sunnahs**: Do not import `sunnah_repository.dart` in `reminder_scheduler_service.dart`, `notification_service.dart`, or `background_workers.dart`.
- **SQLite Transaction Discipline**: Always pass `executor: txn` to repository methods invoked inside `db.transaction(...)` (including the fix in `QadaRepository.payOneQada`).
- **RTL Directional APIs**: Use `AlignmentDirectional`, `EdgeInsetsDirectional`, and `PositionedDirectional` for top-end corner accents on Calendar cells and Hero Card badges.
- **No Unnecessary Rebuilds**: Keep the Hero scene's `RepaintBoundary` separate from the 1-second `_CountdownText` timer; pause `AnimationController` when animations are disabled or app is backgrounded.
- **Unit & Widget Tests to Add/Verify**:
  - Update [test/backup_service_test.dart](test/backup_service_test.dart): verify both v2 snapshot export/restore (preserving `daily_sunnahs` + new `app_settings` keys) AND restoring a simulated v1 backup that lacks `daily_sunnahs`.
  - Create `test/sunnah_and_calendar_tier_test.dart`: test DB v1->v2 migration, `SunnahRepository` toggle & rak'ahs, Friday Jumu'ah Rawatib rule, all 5 `CalendarDayTier` outcomes (`none`, `rare`, `epic`, `legendary`, `mythic`), and `DayTimespan` boundary resolution across all 8 timespans including cross-midnight (`00:01` before Fajr).
  - Update/add widget test verifying that marking the active prayer done on `TodayScreen` immediately hides the `"صليت الصلاة الآن"` button on `_HeroCard` and reveals the inline Sunnah chips under that prayer row.
  - Run `flutter test` and verify all suites pass cleanly.
