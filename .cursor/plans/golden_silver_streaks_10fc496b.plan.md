---
name: golden silver streaks
overview: Add per-prayer golden (on-time only) and silver (on-time plus strictly sandwiched, timely Qada) streaks, computed from existing daily_prayers history, with a Today card, rules sheet, and milestone animations.
todos:
  - id: streak-calculator
    content: Implement pure PrayerStreakCalculator and PrayerStreakSummary from daily_prayers + prayer windows
    status: pending
  - id: today-state-wiring
    content: Load streak history in TodayNotifier and expose summary on TodayState; refresh after all fard status mutations
    status: pending
  - id: streak-card-ui
    content: Build animated gold/silver Today card, rules sheet, Arabic copy, and Calendar summary chips
    status: pending
  - id: streak-tests
    content: Add unit tests for gold/silver rules, pending next prayer, midnight Isha, late Qada, best vs current, and undo
    status: pending
isProject: false
---

# Golden and Silver Prayer Streaks

## Locked rules

- Streaks count **individual fard prayers**, in chronological order: Fajr → Dhuhr → Asr → Maghrib → Isha → next day’s Fajr. Isha stays on its own `dateKey` even after midnight.
- **Golden**: unbroken run of `doneOnTime` only. Any `qadaDone` or `missed` resets golden to 0.
- **Silver**: same run, but a `qadaDone` may sit in the middle only when all of these hold:
  1. The prayer **before** it is `doneOnTime` (a Qada cannot start a silver run, and two Qadas cannot sit next to each other).
  2. The prayer **after** it is `doneOnTime`, **or** that next prayer is still upcoming / active-pending. In the pending case silver stays alive; it breaks only if that next prayer is later `missed` or marked `qadaDone`.
  3. `completedAt` of the Qada falls inside the **next** prayer’s window: `next.startAt <= completedAt < next.missedCutoffAt`.
- `"صليتها بوقتها (نسيت التسجيل)"` writes `doneOnTime`, so it extends **both** streaks.
- `"قضيت صلاة هذا اليوم الآن"`, Qada-tab `-1` calendar healing, and specific-day Qada write `qadaDone` with `completedAt = now`. They extend silver only if the three conditions pass. Paying an old calendar miss days later almost never keeps silver, because it is no longer inside the next prayer’s window.
- Custom old debts (`custom_debts`) never affect streaks.
- An open current prayer that is still `activePending` or `upcoming` does **not** break the streak. A `missed` prayer does.
- History before `trackingStartDate` is ignored.
- Sunnahs / Nawafil do not affect streaks.

```mermaid
flowchart TD
  Slot["Settled fard slot"] --> Status{"status"}
  Status -->|doneOnTime| GoldAndSilver["Extends golden and silver"]
  Status -->|missed| BreakBoth["Breaks golden and silver"]
  Status -->|qadaDone| SilverCheck{"prev on time AND next on time or pending AND completedAt in next window?"}
  SilverCheck -->|yes| SilverOnly["Breaks golden; extends silver"]
  SilverCheck -->|no| BreakBoth
  Status -->|active or upcoming| Hold["Do not count yet; keep current streak"]
```

## Computation (no schema bump)

Create [`lib/domain/models/prayer_streak.dart`](lib/domain/models/prayer_streak.dart) with pure, testable logic:

```dart
class PrayerStreakSummary {
  final int goldCurrent;
  final int goldBest;
  final int silverCurrent;
  final int silverBest;
  final bool silverPending; // last silver slot is a Qada waiting on the next fard
  final String? lastBreakReasonAr; // optional, for the rules sheet
}
```

Algorithm:

1. Load `daily_prayers` from `trackingStartDate` through today (and yesterday if tonight’s Isha is still open).
2. Build the ordered slot list with `PrayerTimeService.windowsForDate` / `getWindow`. Resolve missing rows the same way Calendar does: upcoming / activePending / missed.
3. Walk forward once to compute **best** gold and silver runs.
4. Walk backward from the latest **settled** slot (`doneOnTime`, `qadaDone`, or `missed`) to compute **current** runs. Skip trailing upcoming / activePending slots.
5. For a silver Qada, resolve `prev` and `next` in the 5-prayer cycle. Isha’s next is tomorrow Fajr; Fajr’s previous is yesterday Isha. Use `completedAt`; if a legacy `qadaDone` row has null `completedAt`, treat that Qada as silver-invalid.
6. Next-window bounds use the same `missedCutoffAt` the rest of the app uses (Fajr sunrise or Dhuhr, Isha tomorrow Fajr, etc.).

Wire the summary into [`TodayNotifier._load`](lib/providers/app_providers.dart) so every mark-done, undo, Qada, and reconcile refresh recomputes it. Calendar does not need its own copy unless the sheet wants it.

No new table. Backup already includes `daily_prayers`, so streaks restore automatically.

## UI / UX

### Today card

Place a compact `PrayerStreakCard` on [`today_screen.dart`](lib/features/today/today_screen.dart) **between the header and the hero card**. Two RTL pills:

- Gold: flame / medal icon, `ذهبي`, current count
- Silver: cooler medal icon, `فضي`, current count
- If `silverPending`, a small subtitle: `بانتظار الصلاة التالية`

Tap opens a bottom sheet explaining the rules in plain Arabic, plus current and best for both types. No RPG words.

Best counts appear in the sheet, not as a second pair of giant numbers on Today.

### Calendar

Add two summary chips next to the existing on-time / Qada / missed chips: current gold and current silver. Reuse the same `PrayerStreakSummary`. Do not restyle calendar day cells for streaks.

### Home widget

Skip for this task. The Android widget stays prayer-countdown only.

## Animation

New widget [`lib/features/today/prayer_streak_card.dart`](lib/features/today/prayer_streak_card.dart).

States:

- **Idle**: slow metallic shimmer via `ShaderMask` (gold warm sweep, silver cool sweep), 3.2s loop.
- **Increment**: count-up of the number (400–600ms), icon scale 1.0 → 1.12 → 1.0, short glow pulse.
- **Milestone**: at 5, 10, 25, 50, 100, 200… play a one-shot burst (spark dots + stronger glow) and a light haptic.
- **Break**: number drops with a short fade/slide, shimmer stops, muted color for ~800ms, then idle at 0. No aggressive shake.
- **Pending silver**: silver pill keeps a slow breathing outline instead of a break.

Respect `MediaQuery.disableAnimationsOf(context)`: skip shimmer/burst, still update numbers.

To animate a growth only once per change, keep the last celebrated gold/silver counts in the card `State` (in-memory). Do not persist celebration state.

Isolate the card in a `RepaintBoundary`. Do not drive streak animation from the 1-second Today ticker.

## Arabic copy

Add strings in [`arabic_strings.dart`](lib/core/constants/arabic_strings.dart):

- `streakGold` = `ذهبي`
- `streakSilver` = `فضي`
- `streakGoldHint` = `صلوات متتالية في وقتها`
- `streakSilverHint` = `صلوات متتالية مع قضاء مشروط`
- `streakSilverPending` = `بانتظار الصلاة التالية`
- `streakBest` = `الأفضل`
- `streakRulesTitle` = `كيف تُحسب السلسلة`
- Rules body covering golden vs silver, the before/after on-time rule, the next-prayer window, and that late Qada still pays the debt but does not keep silver.

## Coding map for the agent

1. Add `PrayerStreakSummary` + `PrayerStreakCalculator` in `lib/domain/models/prayer_streak.dart`.
2. Load history in `TodayNotifier` / a small repository helper `getBetween(trackingStart, today)`.
3. Attach summary to `TodayState`.
4. Build `PrayerStreakCard` + rules sheet; insert into Today.
5. Add Calendar summary chips.
6. Recalculate after every path that changes fard status: Today mark/undo/resolve, Calendar mark/resolve, Qada pay/undo, notification `mark_done`, alarm `صليت`, reconciliation.
7. Tests in `test/prayer_streak_test.dart`.

## Tests the agent must cover

- Gold grows on consecutive `doneOnTime` across midnight Isha → next Fajr.
- One on-time correction (`doneOnTime` logged late) still extends gold.
- Gold resets on `qadaDone` even if silver continues.
- Silver accepts a single Qada sandwiched by on-time prayers, with `completedAt` inside the next window.
- Silver rejects: Qada with previous Qada; Qada with next missed; Qada with next also Qada; Qada completed after the next window ended; Qada as the first tracked prayer.
- Silver stays pending while next prayer is active/upcoming, then confirms if next is `doneOnTime`, and breaks if next becomes `missed`.
- Active pending current prayer does not reset current streaks.
- Best streaks survive a later break.
- Undo / delete of a `doneOnTime` row recomputes correctly.

## Agent pitfalls

- Do not count days; count prayers.
- Do not use `qada_logs.created_at` as a substitute without also reading `daily_prayers.completed_at`; the source of truth is the daily row.
- Always pass `executor` inside transactions if any new DB helper is added.
- Use `DateKeys` and `PrayerTimeService`; do not hardcode clock hours.
- Keep computation pure and free of Flutter widgets so unit tests can run on the VM.
- After notification/background mark-done, Today refresh already happens on resume; also invalidate/refresh `todayProvider` from the existing notification callback path so the card updates if the app is open.
