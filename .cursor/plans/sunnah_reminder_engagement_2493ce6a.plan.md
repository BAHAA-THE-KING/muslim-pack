---
name: sunnah reminder engagement
overview: Make fard-linked Sunnahs appear on fard reminders and send a follow-up after the fard is marked done, and add independently toggleable one-shot reminders for Ishraq, Duha, Witr, and Qiyam (all default ON).
todos:
  - id: sunnah-hint-and-windows
    content: Add remaining-linked hint helpers, timed Nafl windows, and lastThirdOfTheNight on PrayerDayTimes
    status: pending
  - id: sunnah-channel-ids-actions
    content: Add sunnah notification channel, AlarmId range, and shared foreground/background mark_done / mark_sunnahs_done / mark_nafl_done handling
    status: pending
  - id: scheduler-followup-timed
    content: Append Sunnah hints to fard reminders and schedule follow-up plus one-shot Ishraq/Duha/Witr/Qiyam reminders in rescheduleAll
    status: pending
  - id: settings-toggles-reschedule
    content: Add four default-ON timed reminder settings, Sunnah page toggles, updated copy, and reschedule on relevant Sunnah setting changes
    status: pending
  - id: in-app-cancel-refresh
    content: Cancel matching Sunnah notifications when chips or mark-done change state; refresh Today/Calendar after notification actions
    status: pending
  - id: tests-sunnah-reminders
    content: Add unit tests for hints, windows, IDs, follow-up skip rules, and timed reminder skip/log behavior; run flutter test
    status: pending
isProject: false
---

# Sunnah Reminder Engagement

## Locked product decisions

- Fard-linked Sunnahs appear on the fard reminder text, then after that fard is marked done a follow-up Sunnah notification is sent with a one-tap done action.
- Timed Nawafil reminders cover **Ishraq, Duha, Witr, and Qiyam**. Each has its own toggle, **default ON**.
- Sunnah reminders are **one-shot**. No repeating nags, no Qada, no missed status, no full-screen alarms.
- Occasional Nawafil (`تحية المسجد`, Istikharah, etc.) stay reminder-free.

## Engagement loop

```mermaid
flowchart TD
  FardReminder["Fard pre-reminder / nag / alarm"] --> BodyHint["Body lists remaining linked Sunnahs"]
  FardReminder --> MarkFard["User marks fard done"]
  MarkFard --> Remaining{"Linked Sunnahs still unlogged?"}
  Remaining -->|yes| Followup["Follow-up notification with done action"]
  Remaining -->|no| StopFard["No follow-up"]
  Followup --> LogAll["Action marks remaining linked Sunnahs"]
  Followup --> OpenApp["Body tap opens app for chip-level logging"]
  TimedToggle["Ishraq/Duha/Witr/Qiyam toggle ON"] --> WindowStart["One-shot at window start"]
  WindowStart --> TimedAction["Action marks that Nafl"]
```

## 1. Copy on fard reminders

Add a helper in [`lib/domain/models/sunnah_models.dart`](lib/domain/models/sunnah_models.dart):

- `remainingLinkedForPrayer(...)` returns the same list as `linkedForPrayer` minus already-logged keys.
- `formatLinkedHint(list, isFriday)` builds a short Arabic clause, e.g. `لا تنسَ: سنة الفجر القبلية`.

Update [`lib/services/reminder_scheduler_service.dart`](lib/services/reminder_scheduler_service.dart):

- Pre-adhan, nag, and fullscreen alarm bodies append the hint **only when** `sunnahEnabled` is true and the remaining list is non-empty.
- Pre-adhan copy emphasizes before-fard Sunnahs when any remain; nag/alarm copy lists the full remaining linked set (before + after, plus Witr on Isha when `sunnahShowWitrAfterIsha`).
- Friday uses `nameFor(isFriday: true)` for Dhuhr-linked items.
- If that prayer’s alert mode is `silent`, skip the fard reminder as today. Do not invent a Sunnah reminder for silent fards.

Update [`lib/features/alarms/alarm_ring_screen.dart`](lib/features/alarms/alarm_ring_screen.dart) to show the same remaining-Sunnah line under the prayer name.

## 2. Follow-up after fard is marked done

New channel in [`lib/services/notification_service.dart`](lib/services/notification_service.dart):

- `sunnah_reminders_v1` / `تذكيرات السنن`
- `Importance.high`, notification audio (not alarm), vibration on
- Schedule with `AndroidScheduleMode.exactAllowWhileIdle` (never `alarmClock`, never full-screen)

After every successful fard completion path:

- In-app: [`TodayNotifier.markDone`](lib/providers/app_providers.dart) and calendar `markDone`
- Notification action `"صليت"`
- Alarm screen `"صليت"`

Call `ReminderSchedulerService.onPrayerCompleted`, which already cancels fard slots. Then:

1. Load remaining linked Sunnahs for that `(dateKey, prayer)`.
2. If any remain and `sunnahEnabled`, `show` (not schedule) a follow-up immediately.
3. Follow-up ID: `AlarmId.followup(dateKey, prayer)`.
4. Title: `سنن %s`. Body lists remaining names.
5. Action `mark_sunnahs_done` (`سجّلتها`, `showsUserInterface: false`) logs **all remaining linked Sunnahs** with each item’s default rak'ahs from settings, then cancels the follow-up and the matching timed Witr reminder if Witr was in that set.
6. Tapping the body opens the app; chips stay the place for partial logging.
7. `timeoutAfter` = remaining time until that fard’s `missedCutoffAt`, minimum 30s.
8. If the user later logs the last remaining linked Sunnah in-app, cancel the follow-up.

Do not fire the follow-up when:

- `sunnahEnabled` is false
- no remaining linked Sunnahs
- the fard prayer alert mode is `silent`

Silent still keeps in-app chips after mark-done.

## 3. Timed Nawafil reminders

Extend [`PrayerDayTimes`](lib/services/prayer_time_service.dart) with `lastThirdOfTheNight` from `SunnahTimes(today).lastThirdOfTheNight`.

Add window helpers on `SunnahCatalog`:

- Ishraq: `sunrise + 15m` → `sunrise + 45m`
- Duha: `sunrise + 45m` if Ishraq reminder is enabled, else `sunrise + 20m` → `dhuhr - 15m`
- Witr: `isha + 10m` → `tomorrowFajr`
- Qiyam: `lastThirdOfTheNight` → `tomorrowFajr`

Scheduler rules in `rescheduleAll`:

- Skip if `!sunnahEnabled`, the type is in `sunnahDisabledKeys`, the matching reminder toggle is off, or the type is already logged for that `dateKey`.
- One notification per type per day. No repeats.
- Action `mark_nafl_done` (`صليت`) writes `daily_sunnahs` with default rak'ahs and cancels that reminder.
- If the fire time is already past but still inside the window, `show` immediately once; if the window has ended, skip.
- Horizon stays 30 hours, same as fard scheduling.
- Cross-midnight Witr/Qiyam before today’s Fajr belong to yesterday’s night: schedule/show against yesterday’s `dateKey` when `now < today.fajr`, matching existing Isha date-key rules.

Default ON means existing users will start receiving these after the update. The Sunnah settings page must make the toggles obvious and easy to turn off.

## 4. Settings

No schema bump. Persist new keys in `app_settings` with safe `fromMap` fallbacks:

- `sunnah_remind_ishraq` default `true`
- `sunnah_remind_duha` default `true`
- `sunnah_remind_witr` default `true`
- `sunnah_remind_qiyam` default `true`

Update [`AppSettings`](lib/domain/models/app_settings.dart), [`SettingsNotifier`](lib/providers/app_providers.dart), and [`sunnah_settings_page.dart`](lib/features/settings/pages/sunnah_settings_page.dart):

- Replace the current note `لا توجد تنبيهات أو قضاء للسنن والنوافل` with copy that Sunnahs have no Qada, but timed Nawafil and fard-linked follow-ups can notify.
- When tracking is enabled, add a `تذكيرات النوافل` section with four `SwitchListTile`s (Ishraq, Duha, Witr, Qiyam) and a one-line window subtitle for each.
- Toggling tracking, disabled keys, non-confirmed visibility, Witr-after-Isha, or any timed reminder **must reschedule** (`reschedule: true`). Appearance-only Sunnah flags such as the daily card can stay `reschedule: false`.

Hub subtitle can stay enabled/disabled; optional extra: show how many timed reminders are on.

## 5. Notification actions and ID space

[`background_workers.dart`](lib/services/background_workers.dart) currently handles only `mark_done`. Expand the shared handler (foreground + background) to:

- `mark_done` → mark fard, cancel fard slots, then post follow-up
- `mark_sunnahs_done` → log remaining linked Sunnahs
- `mark_nafl_done` → log one timed Nafl

**Required fix:** [`NotificationService._onForegroundResponse`](lib/services/notification_service.dart) currently ignores `mark_done`. Foreground and background must share one DB-writing handler, then refresh providers / reschedule. Otherwise follow-ups and timed Nafl actions fail while the app is open.

`AlarmId` currently uses `1_000_000 + dayOffset*1000 + prayer.index*100 + slot`. Add a separate range so Sunnah IDs never collide:

- Follow-up: `3_000_000 + dayOffset * 10 + prayer.index`
- Timed Nafl: `3_100_000 + dayOffset * 10 + timedIndex` where `timedIndex` is `0..3` for Ishraq/Duha/Witr/Qiyam

`rescheduleAll` already calls `cancelAllPendingNotifications()`. After cancelling, rebuild **both** fard slots and Sunnah schedules in the same pass.

Toggle/log from Today or Calendar must cancel the matching follow-up / timed reminder and reschedule.

## 6. What does not change

- Sunnahs still never enter `daily_prayers`, reconciliation, or Qada.
- No Sunnah full-screen alarm.
- Calendar tiers and in-app chips stay as they are.
- Backup remains compatible: missing keys fall back to defaults (timed reminders ON after restore of an old backup).

## 7. Tests and pitfalls

- Unit-test remaining-linked copy, Friday names, follow-up skip rules, timed window instants (including Duha stagger and last-third Qiyam), and AlarmId collisions.
- Test that marking a fard done with remaining Sunnahs requests a follow-up, and that logging the last linked Sunnah cancels it.
- Test timed reminder skip when already logged or toggle off.
- Keep scheduler tests host-safe: notification plugin calls must stay try/catch or behind the existing service wrapper.
- Do not use `cancelAll()` for one prayer; cancel by ID.
- RTL Arabic copy only in [`arabic_strings.dart`](lib/core/constants/arabic_strings.dart).
- Run `flutter test` after the scheduler, settings, and notification-handler changes.
