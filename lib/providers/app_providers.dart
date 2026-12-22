import 'package:alarm/alarm.dart';
import 'package:alarm/utils/alarm_set.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/date_keys.dart';
import '../data/local/app_database.dart';
import '../data/repositories/prayer_repository.dart';
import '../data/repositories/qada_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/sunnah_repository.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/backup_models.dart';
import '../domain/models/daily_prayer_entry.dart';
import '../domain/models/enums.dart';
import '../domain/models/prayer_streak.dart';
import '../domain/models/hero_scene_style.dart';
import '../domain/models/qada_models.dart';
import '../domain/models/sunnah_models.dart';
import '../services/auto_backup_scheduler.dart';
import '../services/auto_backup_service.dart';
import '../services/database_backup_service.dart';
import '../services/notification_service.dart';
import '../services/permission_health_service.dart';
import '../services/prayer_reconciliation_service.dart';
import '../services/prayer_time_service.dart';
import '../services/reminder_scheduler_service.dart';
import '../services/storage_access_service.dart';

// ---------------------------------------------------------------------------
// Infrastructure providers
// ---------------------------------------------------------------------------

final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => AppDatabase.instance,
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(database: ref.watch(appDatabaseProvider)),
);

final prayerRepositoryProvider = Provider<PrayerRepository>(
  (ref) => PrayerRepository(database: ref.watch(appDatabaseProvider)),
);

final qadaRepositoryProvider = Provider<QadaRepository>(
  (ref) => QadaRepository(
    database: ref.watch(appDatabaseProvider),
    prayerRepository: ref.watch(prayerRepositoryProvider),
  ),
);

final sunnahRepositoryProvider = Provider<SunnahRepository>(
  (ref) => SunnahRepository(database: ref.watch(appDatabaseProvider)),
);

/// Completed Sunnahs for one calendar day (used by the alarm ring screen).
final sunnahEntriesForDateProvider =
    FutureProvider.family<Map<SunnahType, DailySunnahEntry>, String>(
      (ref, dateKey) =>
          ref.watch(sunnahRepositoryProvider).getByDateKey(dateKey),
    );

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService.instance,
);

final reminderSchedulerProvider = Provider<ReminderSchedulerService>(
  (ref) => ReminderSchedulerService(
    settingsRepository: ref.watch(settingsRepositoryProvider),
    prayerRepository: ref.watch(prayerRepositoryProvider),
    sunnahRepository: ref.watch(sunnahRepositoryProvider),
    notificationService: ref.watch(notificationServiceProvider),
  ),
);

final reconciliationServiceProvider = Provider<PrayerReconciliationService>(
  (ref) => PrayerReconciliationService(
    database: ref.watch(appDatabaseProvider),
    settingsRepository: ref.watch(settingsRepositoryProvider),
    prayerRepository: ref.watch(prayerRepositoryProvider),
  ),
);

final backupServiceProvider = Provider<DatabaseBackupService>(
  (ref) => DatabaseBackupService(database: ref.watch(appDatabaseProvider)),
);

final storageAccessServiceProvider = Provider<StorageAccessService>(
  (ref) => const StorageAccessService(),
);

final autoBackupServiceProvider = Provider<AutoBackupService>(
  (ref) => AutoBackupService(
    database: ref.watch(appDatabaseProvider),
    backupService: ref.watch(backupServiceProvider),
    settingsRepository: ref.watch(settingsRepositoryProvider),
    storageAccess: ref.watch(storageAccessServiceProvider),
  ),
);

final autoBackupSchedulerProvider = Provider<AutoBackupScheduler>(
  (ref) => AutoBackupScheduler(
    settingsRepository: ref.watch(settingsRepositoryProvider),
    storageAccess: ref.watch(storageAccessServiceProvider),
  ),
);

final autoBackupFilesProvider = FutureProvider<List<AutoBackupFile>>(
  (ref) => ref.watch(autoBackupServiceProvider).listBackups(),
);

final permissionHealthServiceProvider = Provider<PermissionHealthService>(
  (ref) => const PermissionHealthService(),
);

/// Shared Android permission snapshot used by both the settings hub summary
/// and the background-reliability detail page.
class PermissionHealthNotifier extends AsyncNotifier<PermissionHealth> {
  @override
  Future<PermissionHealth> build() =>
      ref.watch(permissionHealthServiceProvider).check();

  Future<void> refresh() async {
    if (state.isLoading) return;
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(permissionHealthServiceProvider).check(),
    );
  }

  Future<void> request(String kind) async {
    final service = ref.read(permissionHealthServiceProvider);
    switch (kind) {
      case 'notifications':
        await service.requestNotifications();
      case 'exact':
        await service.requestExactAlarms();
      case 'battery':
        await service.requestBatteryUnrestricted();
      case 'fullscreen':
        await service.requestNotifications();
      case 'location':
        await service.requestLocation();
      case 'storage':
        await service.requestStorage();
    }
    await refresh();
  }

  Future<void> requestAll() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(permissionHealthServiceProvider).requestAll(),
    );
  }
}

final permissionHealthProvider =
    AsyncNotifierProvider<PermissionHealthNotifier, PermissionHealth>(
      PermissionHealthNotifier.new,
    );

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

class SettingsNotifier extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() async {
    return ref.watch(settingsRepositoryProvider).getSettings();
  }

  Future<void> _persist(AppSettings next, {bool reschedule = true}) async {
    final previous = state;
    state = AsyncData(next);
    try {
      await ref.read(settingsRepositoryProvider).saveSettings(next);
    } catch (e, st) {
      state = previous;
      Error.throwWithStackTrace(e, st);
    }
    if (reschedule) {
      await ref.read(reminderSchedulerProvider).rescheduleAll();
    }
  }

  Future<void> saveSettings(AppSettings next) => _persist(next);

  Future<void> completeOnboarding(AppSettings next) async {
    final saved = next.copyWith(
      onboarded: true,
      trackingStartDate: DateKeys.todayKey(),
    );
    await ref.read(settingsRepositoryProvider).saveSettings(saved);
    // Yield once so OnboardingScreen can finish unfocus/layout before
    // MaterialApp swaps home to MainShell (avoids disposed-controller asserts).
    await Future<void>.delayed(Duration.zero);
    state = AsyncData(saved);
    await ref.read(reminderSchedulerProvider).rescheduleAll();
  }

  Future<void> setThemePreset(String presetId, String seedHex) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(
      current.copyWith(themePresetId: presetId, themeSeedHex: seedHex),
      reschedule: false,
    );
  }

  Future<void> setThemeMode(String mode) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(themeMode: mode), reschedule: false);
  }

  Future<void> setAlertMode(PrayerType prayer, PrayerAlertMode mode) {
    final current = state.value;
    if (current == null) return Future.value();
    final modes = Map<PrayerType, PrayerAlertMode>.from(
      current.prayerAlertModes,
    );
    modes[prayer] = mode;
    return _persist(current.copyWith(prayerAlertModes: modes));
  }

  Future<void> setAdjustment(PrayerType prayer, int minutes) {
    final current = state.value;
    if (current == null) return Future.value();
    final adjustments = Map<PrayerType, int>.from(current.prayerAdjustments);
    adjustments[prayer] = minutes.clamp(-30, 30);
    return _persist(current.copyWith(prayerAdjustments: adjustments));
  }

  Future<void> setLocation({
    required String name,
    required double latitude,
    required double longitude,
    String? calculationMethod,
  }) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(
      current.copyWith(
        locationName: name,
        latitude: latitude,
        longitude: longitude,
        calculationMethod: calculationMethod,
      ),
    );
  }

  Future<void> setCalculationMethod(String method) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(calculationMethod: method));
  }

  Future<void> setMadhab(String madhab) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(madhab: madhab));
  }

  Future<void> setRepeatInterval(int minutes) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(repeatIntervalMinutes: minutes));
  }

  Future<void> setPreReminder(int minutes) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(preReminderMinutes: minutes));
  }

  Future<void> setFajrCutoff(FajrCutoffMode mode) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(fajrCutoffMode: mode));
  }

  Future<void> setIshaNagCutoff(IshaNagCutoffMode mode) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(ishaNagCutoffMode: mode));
  }

  Future<void> setMaxRepeats(int value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(maxRepeatsPerPrayer: value));
  }

  Future<void> setStrictAlarmClock(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(strictAlarmClockNotifications: value));
  }

  Future<void> setCustomAudio(String path) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(customAlarmAudioPath: path));
  }

  Future<void> setHijriOffset(int days) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(
      current.copyWith(hijriOffsetDays: days.clamp(-2, 2)),
      reschedule: false,
    );
  }

  Future<void> setHeroSceneStyle(HeroSceneStyle style) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(heroSceneStyle: style), reschedule: false);
  }

  Future<void> setHeroSceneAnimated(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(
      current.copyWith(heroSceneAnimated: value),
      reschedule: false,
    );
  }

  Future<void> setSunnahEnabled(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(sunnahEnabled: value));
  }

  Future<void> setSunnahShowNonConfirmed(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(sunnahShowNonConfirmed: value));
  }

  Future<void> setSunnahShowDailyNawafilCard(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(
      current.copyWith(sunnahShowDailyNawafilCard: value),
      reschedule: false,
    );
  }

  Future<void> setSunnahShowWitrAfterIsha(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(sunnahShowWitrAfterIsha: value));
  }

  Future<void> setSunnahRemindDuha(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(sunnahRemindDuha: value));
  }

  Future<void> setSunnahRemindWitr(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(sunnahRemindWitr: value));
  }

  Future<void> setSunnahRemindQiyam(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(sunnahRemindQiyam: value));
  }

  Future<void> setSunnahReminderAlarm(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(current.copyWith(sunnahReminderAlarm: value));
  }

  Future<void> setSunnahEnabledKey(SunnahType type, bool enabled) {
    final current = state.value;
    if (current == null) return Future.value();
    final disabled = Set<String>.from(current.sunnahDisabledKeys);
    if (enabled) {
      disabled.remove(type.dbKey);
    } else {
      disabled.add(type.dbKey);
    }
    return _persist(current.copyWith(sunnahDisabledKeys: disabled));
  }

  Future<void> setSunnahDefaultRakahs(SunnahType type, int rakahs) {
    final current = state.value;
    if (current == null) return Future.value();
    final defaults = Map<String, int>.from(current.sunnahDefaultRakahs);
    defaults[type.dbKey] = rakahs.clamp(type.minRakahs, type.maxRakahs);
    return _persist(
      current.copyWith(sunnahDefaultRakahs: defaults),
      reschedule: false,
    );
  }

  Future<void> setCalendarTierStylesEnabled(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(
      current.copyWith(calendarTierStylesEnabled: value),
      reschedule: false,
    );
  }

  Future<void> setUseShamiMonthNames(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(
      current.copyWith(useShamiMonthNames: value),
      reschedule: false,
    );
  }

  Future<void> setAutoBackupEnabled(bool value) async {
    final current = state.value;
    if (current == null) return;
    await _persist(
      current.copyWith(autoBackupEnabled: value),
      reschedule: false,
    );
    try {
      final scheduler = ref.read(autoBackupSchedulerProvider);
      if (!value) {
        await scheduler.cancel();
        return;
      }
      await scheduler.sync();
      final storage = ref.read(storageAccessServiceProvider);
      if (await storage.isGranted()) {
        final result = await ref
            .read(autoBackupServiceProvider)
            .ensureDailyBackup();
        if (result.status == AutoBackupStatus.created) {
          await refresh();
        }
        ref.invalidate(autoBackupFilesProvider);
      }
    } catch (_) {
      // Backup scheduling must never block a settings toggle.
    }
  }

  Future<void> setAutoBackupPermissionPromptShown(bool value) {
    final current = state.value;
    if (current == null) return Future.value();
    return _persist(
      current.copyWith(autoBackupPermissionPromptShown: value),
      reschedule: false,
    );
  }

  Future<void> refresh() async {
    state = AsyncData(await ref.read(settingsRepositoryProvider).getSettings());
  }
}

final settingsProvider = AsyncNotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

// ---------------------------------------------------------------------------
// Today
// ---------------------------------------------------------------------------

class TodayState {
  const TodayState({
    required this.dateKey,
    required this.now,
    required this.settings,
    required this.times,
    required this.yesterdayTimes,
    required this.windows,
    required this.entries,
    required this.statuses,
    required this.sunnahEntries,
    required this.active,
    required this.nextWindow,
    required this.debt,
    required this.sunrise,
    this.crossMidnightIshaEntry,
    this.streak = PrayerStreakSummary.empty,
  });

  final String dateKey;
  final DateTime now;
  final AppSettings settings;
  final PrayerDayTimes times;
  final PrayerDayTimes yesterdayTimes;
  final Map<PrayerType, ComputedPrayerWindow> windows;
  final Map<PrayerType, DailyPrayerEntry> entries;
  final Map<PrayerType, PrayerStatus> statuses;
  final Map<SunnahType, DailySunnahEntry> sunnahEntries;
  final ActivePrayerWindow? active;
  final ComputedPrayerWindow nextWindow;
  final QadaGlobalSummary debt;
  final DateTime sunrise;
  final DailyPrayerEntry? crossMidnightIshaEntry;
  final PrayerStreakSummary streak;

  bool get hasCrossMidnightIsha => active != null && active!.dateKey != dateKey;

  bool get crossMidnightIshaPending =>
      hasCrossMidnightIsha &&
      !(crossMidnightIshaEntry?.status.isCompleted ?? false);

  /// True while the currently active prayer still needs to be prayed.
  ///
  /// For daytime prayers the active window usually becomes completed the
  /// moment the user taps "prayed", so this must consult the status rather than
  /// only the window. For a cross-midnight Isha window it defers to that day's
  /// stored entry.
  bool get activePrayerIsPending {
    final current = active;
    if (current == null) return false;
    if (current.dateKey != dateKey) return crossMidnightIshaPending;
    return !statusFor(current.prayer).isCompleted;
  }

  /// The prayer whose window is still open but which was already completed,
  /// used to show a passive completion pill instead of the action button.
  PrayerType? get recentlyCompletedActivePrayer {
    final current = active;
    if (current == null || activePrayerIsPending) return null;
    return current.prayer;
  }

  DailySunnahEntry? sunnahFor(SunnahType type) => sunnahEntries[type];

  bool isSunnahDone(SunnahType type) => sunnahEntries.containsKey(type);

  PrayerStatus statusFor(PrayerType prayer) =>
      statuses[prayer] ?? PrayerStatus.upcoming;

  DailyPrayerEntry? entryFor(PrayerType prayer) => entries[prayer];

  ComputedPrayerWindow? activeWindowFor(PrayerType prayer) {
    final current = active;
    if (current == null) return null;
    if (current.prayer != prayer) return null;
    if (current.dateKey != dateKey) return null;
    return current.window;
  }
}

class TodayNotifier extends AsyncNotifier<TodayState> {
  @override
  Future<TodayState> build() async {
    final settings = await ref.watch(settingsProvider.future);
    return _load(settings);
  }

  Future<TodayState> _load(AppSettings settings, {DateTime? now}) async {
    final instant = now ?? DateTime.now();
    final dateKey = DateKeys.todayKey(instant);
    final timeService = PrayerTimeService(settings);
    final times = timeService.timesFor(instant);
    final yesterdayTimes = timeService.timesFor(
      instant.subtract(const Duration(days: 1)),
    );
    final windows = timeService.windowsForDate(instant);
    final entries = {
      for (final entry
          in await ref.read(prayerRepositoryProvider).getByDateKey(dateKey))
        entry.prayer: entry,
    };
    final statuses = <PrayerType, PrayerStatus>{};
    for (final prayer in PrayerType.values) {
      final entry = entries[prayer];
      if (entry != null) {
        statuses[prayer] = entry.status;
        continue;
      }
      final window = windows[prayer]!;
      if (!instant.isBefore(window.startAt) &&
          instant.isBefore(window.missedCutoffAt)) {
        statuses[prayer] = PrayerStatus.activePending;
      } else if (!instant.isBefore(window.missedCutoffAt)) {
        statuses[prayer] = PrayerStatus.missed;
      } else {
        statuses[prayer] = PrayerStatus.upcoming;
      }
    }
    final active = timeService.findActiveWindow(instant);
    final next = timeService.nextUpcomingWindow(instant);
    final debt = await ref
        .read(qadaRepositoryProvider)
        .getSummary(now: instant);
    final sunnahEntries = await ref
        .read(sunnahRepositoryProvider)
        .getByDateKey(dateKey);
    DailyPrayerEntry? crossMidnightIshaEntry;
    if (active != null && active.dateKey != dateKey) {
      crossMidnightIshaEntry = await ref
          .read(prayerRepositoryProvider)
          .getEntry(active.dateKey, active.prayer);
    }

    final streakHistory = await ref
        .read(prayerRepositoryProvider)
        .getBetween(settings.trackingStartDate, dateKey);
    final streak = PrayerStreakCalculator.compute(
      settings: settings,
      entries: streakHistory,
      now: instant,
    );

    return TodayState(
      dateKey: dateKey,
      now: instant,
      settings: settings,
      times: times,
      yesterdayTimes: yesterdayTimes,
      windows: windows,
      entries: entries,
      statuses: statuses,
      sunnahEntries: sunnahEntries,
      active: active,
      nextWindow: next,
      debt: debt,
      sunrise: times.sunrise,
      crossMidnightIshaEntry: crossMidnightIshaEntry,
      streak: streak,
    );
  }

  Future<void> refresh() async {
    final settings = await ref.read(settingsRepositoryProvider).getSettings();
    state = AsyncData(await _load(settings));
  }

  /// Marks a prayer as prayed on time and cancels its remaining reminders.
  Future<void> markDone(PrayerType prayer, {String? dateKey}) async {
    final current = state.value;
    final now = DateTime.now();
    final targetKey = dateKey ?? current?.dateKey ?? DateKeys.todayKey(now);
    final settings =
        current?.settings ??
        await ref.read(settingsRepositoryProvider).getSettings();
    final window = PrayerTimeService(settings).getWindow(targetKey, prayer);

    await ref
        .read(prayerRepositoryProvider)
        .markDone(
          dateKey: targetKey,
          prayer: prayer,
          scheduledAt: window.startAt,
          windowEndAt: window.missedCutoffAt,
          now: now,
        );
    await ref
        .read(reminderSchedulerProvider)
        .onPrayerCompleted(targetKey, prayer, now: now);
    await refresh();
    ref.invalidate(qadaProvider);
    ref.invalidate(calendarProvider);
  }

  /// Reverts an accidental "prayed" tap by deleting the stored row so the
  /// status is recomputed from the prayer window.
  Future<void> undoDone(PrayerType prayer, {String? dateKey}) async {
    final current = state.value;
    final targetKey = dateKey ?? current?.dateKey ?? DateKeys.todayKey();
    await ref.read(prayerRepositoryProvider).deleteEntry(targetKey, prayer);
    await refresh();
    ref.invalidate(qadaProvider);
    ref.invalidate(calendarProvider);
  }

  Future<void> resolveMissed({
    required String dateKey,
    required PrayerType prayer,
    required SpecificResolveMode mode,
  }) async {
    final settings =
        state.value?.settings ??
        await ref.read(settingsRepositoryProvider).getSettings();
    final window = PrayerTimeService(settings).getWindow(dateKey, prayer);
    await ref
        .read(qadaRepositoryProvider)
        .resolveSpecificMissedPrayer(
          dateKey: dateKey,
          prayer: prayer,
          mode: mode,
          scheduledAt: window.startAt,
          windowEndAt: window.missedCutoffAt,
          now: DateTime.now(),
        );
    await refresh();
    ref.invalidate(qadaProvider);
    ref.invalidate(calendarProvider);
  }

  Future<void> setAlertMode(PrayerType prayer, PrayerAlertMode mode) async {
    await ref.read(settingsProvider.notifier).setAlertMode(prayer, mode);
    await refresh();
  }

  int _defaultRakahs(AppSettings settings, SunnahType sunnah) =>
      settings.sunnahDefaultRakahs[sunnah.dbKey] ?? sunnah.defaultRakahs;

  /// Toggles a Sunnah for [dateKey] (today by default).
  Future<void> toggleSunnah(SunnahType sunnah, {String? dateKey}) async {
    final current = state.value;
    final targetKey = dateKey ?? current?.dateKey ?? DateKeys.todayKey();
    final settings =
        current?.settings ??
        await ref.read(settingsRepositoryProvider).getSettings();
    await ref
        .read(sunnahRepositoryProvider)
        .toggle(
          targetKey,
          sunnah,
          defaultRakahs: _defaultRakahs(settings, sunnah),
        );
    await ref
        .read(reminderSchedulerProvider)
        .onSunnahChanged(targetKey, sunnah);
    await refresh();
    ref.invalidate(calendarProvider);
    ref.invalidate(sunnahEntriesForDateProvider(targetKey));
  }

  /// Sets (or adds) a custom rak'ah count for [dateKey].
  Future<void> setSunnahRakahs(
    SunnahType sunnah,
    int rakahs, {
    String? dateKey,
  }) async {
    final current = state.value;
    final targetKey = dateKey ?? current?.dateKey ?? DateKeys.todayKey();
    await ref
        .read(sunnahRepositoryProvider)
        .upsertRakahs(targetKey, sunnah, rakahs);
    await ref
        .read(reminderSchedulerProvider)
        .onSunnahChanged(targetKey, sunnah);
    await refresh();
    ref.invalidate(calendarProvider);
    ref.invalidate(sunnahEntriesForDateProvider(targetKey));
  }

  Future<void> removeSunnah(SunnahType sunnah, {String? dateKey}) async {
    final current = state.value;
    final targetKey = dateKey ?? current?.dateKey ?? DateKeys.todayKey();
    await ref.read(sunnahRepositoryProvider).remove(targetKey, sunnah);
    await ref
        .read(reminderSchedulerProvider)
        .onSunnahChanged(targetKey, sunnah);
    await refresh();
    ref.invalidate(calendarProvider);
    ref.invalidate(sunnahEntriesForDateProvider(targetKey));
  }
}

final todayProvider = AsyncNotifierProvider<TodayNotifier, TodayState>(
  TodayNotifier.new,
);

// ---------------------------------------------------------------------------
// Calendar
// ---------------------------------------------------------------------------

class CalendarState {
  const CalendarState({
    required this.month,
    required this.now,
    required this.settings,
    required this.statusesByDay,
    required this.sunnahsByDay,
    required this.doneOnTimeCount,
    required this.qadaDoneCount,
    required this.missedCount,
    required this.trackingStartKey,
    this.streak = PrayerStreakSummary.empty,
  });

  final DateTime month;
  final DateTime now;
  final AppSettings settings;
  final Map<String, Map<PrayerType, PrayerStatus>> statusesByDay;
  final Map<String, Map<SunnahType, DailySunnahEntry>> sunnahsByDay;
  final int doneOnTimeCount;
  final int qadaDoneCount;
  final int missedCount;
  final String trackingStartKey;
  final PrayerStreakSummary streak;

  Map<PrayerType, PrayerStatus> statusesFor(String dateKey) =>
      statusesByDay[dateKey] ??
      {for (final prayer in PrayerType.values) prayer: PrayerStatus.upcoming};

  PrayerStatus statusFor(String dateKey, PrayerType prayer) =>
      statusesFor(dateKey)[prayer] ?? PrayerStatus.upcoming;

  bool isFullyComplete(String dateKey) {
    final statuses = statusesFor(dateKey);
    return PrayerType.values.every(
      (prayer) =>
          statuses[prayer] == PrayerStatus.doneOnTime ||
          statuses[prayer] == PrayerStatus.qadaDone,
    );
  }

  bool isTracked(String dateKey) => dateKey.compareTo(trackingStartKey) >= 0;

  Map<SunnahType, DailySunnahEntry> sunnahsFor(String dateKey) =>
      sunnahsByDay[dateKey] ?? const <SunnahType, DailySunnahEntry>{};
}

class CalendarNotifier extends AsyncNotifier<CalendarState> {
  @override
  Future<CalendarState> build() async {
    final settings = await ref.watch(settingsProvider.future);
    return _load(settings, DateKeys.firstDayOfMonth(DateTime.now()));
  }

  Future<CalendarState> _load(AppSettings settings, DateTime month) async {
    final instant = DateTime.now();
    final first = DateKeys.firstDayOfMonth(month);
    final last = DateKeys.lastDayOfMonth(month);
    final entries = await ref
        .read(prayerRepositoryProvider)
        .getBetween(DateKeys.toDateKey(first), DateKeys.toDateKey(last));
    final entryMap = {
      for (final entry in entries)
        '${entry.dateKey}|${entry.prayer.dbKey}': entry,
    };
    final sunnahsByDay = await ref
        .read(sunnahRepositoryProvider)
        .getBetween(DateKeys.toDateKey(first), DateKeys.toDateKey(last));

    final timeService = PrayerTimeService(settings);
    final statusesByDay = <String, Map<PrayerType, PrayerStatus>>{};
    var doneOnTime = 0;
    var qadaDone = 0;
    var missed = 0;

    var cursor = first;
    while (!cursor.isAfter(last)) {
      final dateKey = DateKeys.toDateKey(cursor);
      final windows = timeService.windowsForDate(cursor);
      final statuses = <PrayerType, PrayerStatus>{};
      for (final prayer in PrayerType.values) {
        final entry = entryMap['$dateKey|${prayer.dbKey}'];
        final status =
            entry?.status ??
            _resolveStatus(
              windows[prayer]!,
              instant,
              tracked: dateKey.compareTo(settings.trackingStartDate) >= 0,
            );
        statuses[prayer] = status;
        switch (status) {
          case PrayerStatus.doneOnTime:
            doneOnTime++;
          case PrayerStatus.qadaDone:
            qadaDone++;
          case PrayerStatus.missed:
            missed++;
          case PrayerStatus.activePending:
          case PrayerStatus.upcoming:
            break;
        }
      }
      statusesByDay[dateKey] = statuses;
      cursor = cursor.add(const Duration(days: 1));
    }

    final todayKey = DateKeys.todayKey(instant);
    final streakHistory = await ref
        .read(prayerRepositoryProvider)
        .getBetween(settings.trackingStartDate, todayKey);
    final streak = PrayerStreakCalculator.compute(
      settings: settings,
      entries: streakHistory,
      now: instant,
    );

    return CalendarState(
      month: first,
      now: instant,
      settings: settings,
      statusesByDay: statusesByDay,
      sunnahsByDay: sunnahsByDay,
      doneOnTimeCount: doneOnTime,
      qadaDoneCount: qadaDone,
      missedCount: missed,
      trackingStartKey: settings.trackingStartDate,
      streak: streak,
    );
  }

  PrayerStatus _resolveStatus(
    ComputedPrayerWindow window,
    DateTime now, {
    required bool tracked,
  }) {
    if (!tracked) return PrayerStatus.upcoming;
    if (now.isBefore(window.startAt)) return PrayerStatus.upcoming;
    if (now.isBefore(window.missedCutoffAt)) {
      return PrayerStatus.activePending;
    }
    return PrayerStatus.missed;
  }

  Future<void> refresh() async {
    final settings = await ref.read(settingsRepositoryProvider).getSettings();
    final currentMonth = state.value?.month ?? DateTime.now();
    state = AsyncData(await _load(settings, currentMonth));
  }

  Future<void> changeMonth(int delta) async {
    final settings = await ref.read(settingsRepositoryProvider).getSettings();
    final current = state.value?.month ?? DateTime.now();
    final next = DateTime(current.year, current.month + delta, 1);
    state = AsyncData(await _load(settings, next));
  }

  Future<void> goToToday() async {
    final settings = await ref.read(settingsRepositoryProvider).getSettings();
    state = AsyncData(
      await _load(settings, DateKeys.firstDayOfMonth(DateTime.now())),
    );
  }

  Future<void> goToMonth(DateTime month) async {
    final settings = await ref.read(settingsRepositoryProvider).getSettings();
    state = AsyncData(await _load(settings, DateKeys.firstDayOfMonth(month)));
  }

  ComputedPrayerWindow windowFor(String dateKey, PrayerType prayer) {
    final settings = state.value?.settings;
    if (settings == null) {
      throw StateError('Calendar is not loaded');
    }
    return PrayerTimeService(settings).getWindow(dateKey, prayer);
  }

  Future<void> resolveMissed({
    required String dateKey,
    required PrayerType prayer,
    required SpecificResolveMode mode,
  }) async {
    final settings = await ref.read(settingsRepositoryProvider).getSettings();
    final window = PrayerTimeService(settings).getWindow(dateKey, prayer);
    await ref
        .read(qadaRepositoryProvider)
        .resolveSpecificMissedPrayer(
          dateKey: dateKey,
          prayer: prayer,
          mode: mode,
          scheduledAt: window.startAt,
          windowEndAt: window.missedCutoffAt,
          now: DateTime.now(),
        );
    await refresh();
    ref.invalidate(todayProvider);
    ref.invalidate(qadaProvider);
  }

  Future<void> markDone(String dateKey, PrayerType prayer) async {
    final settings = await ref.read(settingsRepositoryProvider).getSettings();
    final window = PrayerTimeService(settings).getWindow(dateKey, prayer);
    await ref
        .read(prayerRepositoryProvider)
        .markDone(
          dateKey: dateKey,
          prayer: prayer,
          scheduledAt: window.startAt,
          windowEndAt: window.missedCutoffAt,
          now: DateTime.now(),
        );
    await ref
        .read(reminderSchedulerProvider)
        .onPrayerCompleted(dateKey, prayer);
    await refresh();
    ref.invalidate(todayProvider);
    ref.invalidate(qadaProvider);
  }

  Future<void> toggleSunnah(String dateKey, SunnahType sunnah) async {
    final settings =
        state.value?.settings ??
        await ref.read(settingsRepositoryProvider).getSettings();
    final defaultRakahs =
        settings.sunnahDefaultRakahs[sunnah.dbKey] ?? sunnah.defaultRakahs;
    await ref
        .read(sunnahRepositoryProvider)
        .toggle(dateKey, sunnah, defaultRakahs: defaultRakahs);
    await ref.read(reminderSchedulerProvider).onSunnahChanged(dateKey, sunnah);
    await refresh();
    ref.invalidate(todayProvider);
    ref.invalidate(sunnahEntriesForDateProvider(dateKey));
  }

  Future<void> setSunnahRakahs(
    String dateKey,
    SunnahType sunnah,
    int rakahs,
  ) async {
    await ref
        .read(sunnahRepositoryProvider)
        .upsertRakahs(dateKey, sunnah, rakahs);
    await ref.read(reminderSchedulerProvider).onSunnahChanged(dateKey, sunnah);
    await refresh();
    ref.invalidate(todayProvider);
    ref.invalidate(sunnahEntriesForDateProvider(dateKey));
  }

  Future<void> removeSunnah(String dateKey, SunnahType sunnah) async {
    await ref.read(sunnahRepositoryProvider).remove(dateKey, sunnah);
    await ref.read(reminderSchedulerProvider).onSunnahChanged(dateKey, sunnah);
    await refresh();
    ref.invalidate(todayProvider);
    ref.invalidate(sunnahEntriesForDateProvider(dateKey));
  }
}

final calendarProvider = AsyncNotifierProvider<CalendarNotifier, CalendarState>(
  CalendarNotifier.new,
);

// ---------------------------------------------------------------------------
// Qada
// ---------------------------------------------------------------------------

class QadaNotifier extends AsyncNotifier<QadaGlobalSummary> {
  @override
  Future<QadaGlobalSummary> build() {
    return ref.watch(qadaRepositoryProvider).getSummary();
  }

  Future<void> refresh() async {
    state = AsyncData(await ref.read(qadaRepositoryProvider).getSummary());
  }

  Future<QadaPayResult> payOne(PrayerType prayer) async {
    final result = await ref.read(qadaRepositoryProvider).payOneQada(prayer);
    state = AsyncData(await ref.read(qadaRepositoryProvider).getSummary());
    ref.invalidate(todayProvider);
    ref.invalidate(calendarProvider);
    return result;
  }

  Future<QadaPayResult> payCalendarMissed({
    required String dateKey,
    required PrayerType prayer,
  }) async {
    final result = await ref
        .read(qadaRepositoryProvider)
        .paySpecificCalendarMissed(dateKey: dateKey, prayer: prayer);
    state = AsyncData(await ref.read(qadaRepositoryProvider).getSummary());
    ref.invalidate(todayProvider);
    ref.invalidate(calendarProvider);
    return result;
  }

  Future<bool> undo({PrayerType? filterPrayer}) async {
    final ok = await ref
        .read(qadaRepositoryProvider)
        .undoLastQada(filterPrayer: filterPrayer);
    state = AsyncData(await ref.read(qadaRepositoryProvider).getSummary());
    ref.invalidate(todayProvider);
    ref.invalidate(calendarProvider);
    return ok;
  }

  Future<void> setCustomDebt(PrayerType prayer, int count) async {
    await ref.read(qadaRepositoryProvider).setCustomDebt(prayer, count);
    state = AsyncData(await ref.read(qadaRepositoryProvider).getSummary());
    ref.invalidate(todayProvider);
    ref.invalidate(calendarProvider);
  }

  Future<void> setAllCustomDebts(Map<PrayerType, int> counts) async {
    await ref.read(qadaRepositoryProvider).setAllCustomDebts(counts);
    state = AsyncData(await ref.read(qadaRepositoryProvider).getSummary());
    ref.invalidate(todayProvider);
    ref.invalidate(calendarProvider);
  }

  Future<void> addCustomDebt(PrayerType prayer, int delta) async {
    await ref.read(qadaRepositoryProvider).addCustomDebt(prayer, delta);
    state = AsyncData(await ref.read(qadaRepositoryProvider).getSummary());
    ref.invalidate(todayProvider);
    ref.invalidate(calendarProvider);
  }
}

final qadaProvider = AsyncNotifierProvider<QadaNotifier, QadaGlobalSummary>(
  QadaNotifier.new,
);

// ---------------------------------------------------------------------------
// Alarms
// ---------------------------------------------------------------------------

final alarmRingingProvider = StreamProvider<AlarmSet>((ref) => Alarm.ringing);
