---
name: "settings multipage hub"
overview: "Refactor the monolithic Settings screen into an in-place hub with five detail pages. Tapping a hub tile swaps content inside the Settings tab (custom AppBar back); no Navigator.push; bottom NavigationBar always stays visible."
todos:
  - id: "extract-shared-widgets"
    content: "Extract shared settings widgets/constants and SettingsPage enum into settings/widgets + thin types"
    status: pending
  - id: "split-five-pages"
    content: "Move Appearance, Prayer, Sunnah, Backup, Health sections into lib/features/settings/pages/* with existing behavior intact"
    status: pending
  - id: "hub-shell-popscope"
    content: "Rewrite SettingsScreen as in-place hub/detail swap with AppBar back + PopScope; hub tiles with live summaries"
    status: pending
  - id: "arabic-strings-hub"
    content: "Add any missing Arabic hub/AppBar short strings; verify RTL chevrons and back icons"
    status: pending
  - id: "smoke-verify"
    content: "Verify theme/backup/health/sunnah/hero flows still work; run flutter analyze/tests as needed"
    status: pending
isProject: false
---

# Multi-Page Settings Hub (In-Place Swap)

## Locked decisions

- **Navigation model**: Option 3 — in-place hub only. No `Navigator.push`, no nested `Navigator`, no named routes. [`SettingsScreen`](lib/features/settings/settings_screen.dart) owns a `SettingsPage? _page` (null = hub). Tapping a tile sets `_page`; AppBar back / system back sets `_page = null`.
- **Bottom bar**: Always visible (unchanged [`MainShell`](lib/features/shell/main_shell.dart) `IndexedStack` + `NavigationBar`).
- **Tab switch behavior**: Leaving the Settings tab does **not** auto-reset `_page`. Returning to Settings restores the same sub-page (state lives in `SettingsScreen` which stays mounted in `IndexedStack`).
- **System back**: Wrap the detail body in `PopScope(canPop: false, onPopInvokedWithResult: ...)` so Android back returns to the hub instead of exiting the app / popping the shell.
- **File split**: Extract each detail page into its own file under `lib/features/settings/pages/`; keep shared small widgets in `lib/features/settings/widgets/`. Target: shrink the current ~1.9k-line monolith.

## Information architecture (5 pages)

Hub destination tiles map 1:1 to today’s section cards:

| Hub tile id | Arabic title | Content moved from current screen |
|---|---|---|
| `appearance` | المظهر والألوان | Theme mode, color presets/custom picker, hero scene style + animation + 8-timespan preview, calendar tier styles toggle |
| `prayer` | المواقيت والتنبيهات | Location, calculation method, madhab, per-prayer offsets, repeat/pre-reminder/cutoffs/max repeats, alert modes, strict alarm clock, custom audio, hijri offset |
| `sunnah` | السنن والنوافل | Master enable + non-confirmed / daily card / witr toggles + customize ExpansionTile |
| `backup` | النسخ الاحتياطي والاستعادة | Last backup label, Save DB / Share DB / Import |
| `health` | موثوقية العمل في الخلفية | Permission rows, request-all, OEM guide |

No deeper nesting (one hub → one detail page). Dialogs (HSV color, location edit, backup confirm) stay as modal dialogs on their page.

```mermaid
flowchart TD
  MainShell["MainShell Settings tab"] --> SettingsScreen
  SettingsScreen -->|page null| Hub["SettingsHub"]
  SettingsScreen -->|page set| Detail["Settings detail Scaffold body"]
  Hub -->|tap tile| AppearancePage
  Hub -->|tap tile| PrayerPage
  Hub -->|tap tile| SunnahPage
  Hub -->|tap tile| BackupPage
  Hub -->|tap tile| HealthPage
  Detail -->|AppBar or system back| Hub
```

## UX / feel of the hub

- Hub is a short vertical list of **destination rows** (not giant cards of controls). Each row:
  - Leading icon in a soft `primaryContainer` circle
  - Title (bold)
  - One-line **live summary** from `settingsProvider` / health state (so the hub feels useful, not empty)
  - Trailing chevron flipped for RTL (`Icons.chevron_left` with `matchTextDirection` or Directional icon)
- Summaries (concrete):
  - Appearance: theme mode label + tiny seed-color swatch
  - Prayer: `locationName` (ellipsis)
  - Sunnah: `"مفعّل"` / `"متوقف"` from `sunnahEnabled`
  - Backup: last backup date or `"لم يتم إنشاء نسخة بعد"`
  - Health: `"يعمل"` if all critical grants true, else `"يحتاج تفعيل"` (amber/error tint)
- Subtle press feedback (`InkWell` / `ListTile`) only — no cards-in-cards on the hub. Optional thin grouping: first group Appearance+Prayer+Sunnah, second Backup+Health (via section headers, not nested navigation).
- Detail pages: standard AppBar with back (`Icons.arrow_forward` / `arrow_back` with `matchTextDirection`) + page title; body is the existing section content in a `ListView` / `RefreshIndicator` where it already existed.
- Keep auto-save-on-change (current Riverpod `_persist` behavior). No Save/Cancel footer on detail pages.

## Coding structure

### New enum + shell

```dart
enum SettingsPage { appearance, prayer, sunnah, backup, health }
```

[`SettingsScreen`](lib/features/settings/settings_screen.dart) becomes a thin shell:

1. Watch `settingsProvider` (loading/error unchanged).
2. If `_page == null` → `SettingsHub` (list of tiles).
3. Else → detail: `PopScope` + `Scaffold`/`Column` with AppBar-like header + page body widget.
4. Own `_busy` / `_health` only if Backup/Health still need local state — prefer moving that state into the detail page widgets so the hub stays dumb.

### File layout

- [`lib/features/settings/settings_screen.dart`](lib/features/settings/settings_screen.dart) — shell + hub wiring only
- [`lib/features/settings/settings_hub.dart`](lib/features/settings/settings_hub.dart) — hub list + tile widget
- [`lib/features/settings/pages/appearance_settings_page.dart`](lib/features/settings/pages/appearance_settings_page.dart) — theme, presets, hero scene, calendar tier
- [`lib/features/settings/pages/prayer_settings_page.dart`](lib/features/settings/pages/prayer_settings_page.dart) — `_PrayerSection` + location/audio helpers currently on the state class
- [`lib/features/settings/pages/sunnah_settings_page.dart`](lib/features/settings/pages/sunnah_settings_page.dart)
- [`lib/features/settings/pages/backup_settings_page.dart`](lib/features/settings/pages/backup_settings_page.dart) — export/import flows
- [`lib/features/settings/pages/health_settings_page.dart`](lib/features/settings/pages/health_settings_page.dart) — permission refresh/request
- [`lib/features/settings/widgets/settings_shared.dart`](lib/features/settings/widgets/settings_shared.dart) — `_SectionCard` (or public `SettingsSectionCard`), `_DropdownLabel`, `_HsvSlider`, `_ErrorView`, `_InfoRow`, `_PresetSwatch`, calculation-method map

Promote private widgets that cross pages to library-private or public names without the leading `_` as needed for file split (Dart library privacy).

### Strings

Add to [`lib/core/constants/arabic_strings.dart`](lib/core/constants/arabic_strings.dart):

- Hub tile subtitles / status labels already mostly exist; add short hub helpers if missing: e.g. `settingsHubHint` (`"اختر قسماً للتعديل"`), `settingsBack` if needed (can reuse `previous`), `healthStatusOk` / reuse `healthGranted` + `healthMissing`.
- Keep existing card titles as AppBar titles on detail pages (`appearanceCard`, `prayerSettingsCard`, `sunnahCard`, `backupCard`, `healthCard`). Shorten backup AppBar title if too long: use a new `backupCardShort = 'النسخ الاحتياطي'` for the bar while keeping the long string for body copy if desired.

### MainShell

No change required for option 3 (no nested Navigator). Document that `IndexedStack` preserves `_page` when switching tabs — intentional.

## Migration steps for the coding agent

1. Extract shared widgets + `SettingsPage` enum.
2. Move each section’s widgets/handlers into the five page files without behavior changes (pure cut-paste refactor).
3. Rewrite `SettingsScreen` as hub ↔ detail swap with `PopScope`.
4. Build hub tiles with live summaries.
5. Smoke-check: theme change still rebuilds `MaterialApp`; backup import still invalidates providers; health request flows still work; hero preview still animates; sunnah toggles still persist.
6. No new unit tests required beyond ensuring existing tests still pass; optional golden/widget smoke that hub shows 5 tiles and tapping Appearance shows theme controls then back returns to hub.

## Agent pitfalls

- Do **not** introduce `go_router` / named routes for this task.
- Do **not** use `Navigator.of(context).push` for hub → detail.
- Preserve RTL: chevrons and AppBar back icons must use `matchTextDirection: true`.
- Keep dialogs/bottom sheets on the detail page `context` so `mounted` checks stay local.
- Avoid rebuilding the entire hub on every `settingsProvider` change beyond watching summaries (acceptable for now; no premature memoization).
- `_calculationMethods` map moves with prayer page (or into a small `prayer_settings_constants.dart` next to it).
