import 'dart:convert';
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/core/utils/alarm_id.dart';
import 'package:muslim_pack/core/utils/date_keys.dart';
import 'package:muslim_pack/data/local/app_database.dart';
import 'package:muslim_pack/data/repositories/prayer_repository.dart';
import 'package:muslim_pack/data/repositories/settings_repository.dart';
import 'package:muslim_pack/data/repositories/sunnah_repository.dart';
import 'package:muslim_pack/domain/models/app_settings.dart';
import 'package:muslim_pack/domain/models/enums.dart';
import 'package:muslim_pack/domain/models/sunnah_models.dart';
import 'package:muslim_pack/services/background_workers.dart';
import 'package:muslim_pack/services/notification_service.dart';
import 'package:muslim_pack/services/prayer_time_service.dart';
import 'package:muslim_pack/services/reminder_scheduler_service.dart';

class _FakeNotificationService extends NotificationService {
  _FakeNotificationService() : super.forTesting();

  final scheduledNag = <int, DateTime>{};
  final nagTitles = <int, String>{};
  final nagBodies = <int, String>{};
  final scheduledSunnah = <int, DateTime>{};
  final scheduledSunnahActions = <int, SunnahReminderAction>{};
  final scheduledSunnahBodies = <int, String>{};
  final scheduledSunnahPayloads = <int, String>{};
  final scheduledSunnahTimeouts = <int, Duration?>{};
  final shownIds = <int>[];
  final shownSunnah = <int, SunnahReminderAction>{};
  final shownTitles = <int, String>{};
  final shownBodies = <int, String>{};
  final shownTimeouts = <int, Duration?>{};
  final cancelled = <int>[];

  @override
  Future<void> cancelAllPending() async {}

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
  }

  @override
  Future<void> scheduleNag({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    required String payload,
    required Duration timeout,
    bool includeMarkDoneAction = true,
    bool useAlarmClock = true,
  }) async {
    scheduledNag[id] = when;
    nagTitles[id] = title;
    nagBodies[id] = body;
  }

  @override
  Future<void> showSunnah({
    required int id,
    required String title,
    required String body,
    required String payload,
    required SunnahReminderAction action,
    Duration? timeout,
  }) async {
    shownIds.add(id);
    shownSunnah[id] = action;
    shownTitles[id] = title;
    shownBodies[id] = body;
    shownTimeouts[id] = timeout;
  }

  @override
  Future<void> scheduleSunnah({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    required String payload,
    required SunnahReminderAction action,
    Duration? timeout,
  }) async {
    scheduledSunnah[id] = when;
    scheduledSunnahActions[id] = action;
    scheduledSunnahBodies[id] = body;
    scheduledSunnahPayloads[id] = payload;
    scheduledSunnahTimeouts[id] = timeout;
  }
}

void main() {
  group('SunnahCatalog hints', () {
    test('remainingLinkedForPrayer drops logged keys and formats the hint', () {
      final settings = AppSettings.defaults();

      expect(
        SunnahCatalog.remainingLinkedForPrayer(
          PrayerType.fajr,
          settings,
          isFriday: false,
          completed: {SunnahType.fajrBefore},
        ),
        isEmpty,
      );

      final remaining = SunnahCatalog.remainingLinkedForPrayer(
        PrayerType.fajr,
        settings,
        isFriday: false,
        completed: const {},
      );
      expect(remaining, [SunnahType.fajrBefore]);
      expect(
        SunnahCatalog.formatLinkedHint(remaining, isFriday: false),
        '${ArabicStrings.sunnahHintPrefix} ${SunnahType.fajrBefore.nameAr}',
      );
    });

    test('Friday naming is used for Dhuhr-linked hints', () {
      final settings = AppSettings.defaults();
      final remaining = SunnahCatalog.remainingLinkedForPrayer(
        PrayerType.dhuhr,
        settings,
        isFriday: true,
        completed: const {},
      );
      final hint = SunnahCatalog.formatLinkedHint(remaining, isFriday: true);

      expect(hint, contains(SunnahType.dhuhrBefore.fridayNameAr!));
      expect(hint, contains(SunnahType.dhuhrAfter.fridayNameAr!));
      expect(hint, isNot(contains(SunnahType.dhuhrBefore.nameAr)));
    });

    test('before- and after-fard remainders are disjoint', () {
      final settings = AppSettings.defaults();

      final before = SunnahCatalog.remainingBeforeFardForPrayer(
        PrayerType.dhuhr,
        settings,
        isFriday: false,
        completed: const {},
      );
      final after = SunnahCatalog.remainingAfterFardForPrayer(
        PrayerType.dhuhr,
        settings,
        isFriday: false,
        completed: const {},
      );

      expect(before, [SunnahType.dhuhrBefore]);
      expect(after, contains(SunnahType.dhuhrAfter));
      expect(after, isNot(contains(SunnahType.dhuhrBefore)));
      expect(
        [...before, ...after],
        SunnahCatalog.remainingLinkedForPrayer(
          PrayerType.dhuhr,
          settings,
          isFriday: false,
          completed: const {},
        ),
      );
    });

    test('Witr after Isha stays in the after-fard remainder', () {
      final settings = AppSettings.defaults().copyWith(
        sunnahShowNonConfirmed: true,
      );

      expect(
        SunnahCatalog.remainingAfterFardForPrayer(
          PrayerType.isha,
          settings,
          isFriday: false,
          completed: const {},
        ),
        contains(SunnahType.witr),
      );
      expect(
        SunnahCatalog.remainingBeforeFardForPrayer(
          PrayerType.isha,
          settings,
          isFriday: false,
          completed: const {},
        ),
        contains(SunnahType.ishaBefore),
      );
    });

    test('Isha linked set includes Witr only when configured', () {
      final settings = AppSettings.defaults();

      expect(
        SunnahCatalog.linkedForPrayer(
          PrayerType.isha,
          settings,
          isFriday: false,
        ),
        contains(SunnahType.witr),
      );
      expect(
        SunnahCatalog.linkedForPrayer(
          PrayerType.isha,
          settings.copyWith(sunnahShowWitrAfterIsha: false),
          isFriday: false,
        ),
        isNot(contains(SunnahType.witr)),
      );
    });
  });

  group('timed Nafl windows', () {
    final times = PrayerDayTimes(
      dateKey: '2026-06-12',
      fajr: DateTime(2026, 6, 12, 4, 0),
      sunrise: DateTime(2026, 6, 12, 5, 0),
      dhuhr: DateTime(2026, 6, 12, 12, 0),
      asr: DateTime(2026, 6, 12, 15, 30),
      maghrib: DateTime(2026, 6, 12, 19, 0),
      isha: DateTime(2026, 6, 12, 20, 30),
      middleOfTheNight: DateTime(2026, 6, 13, 0, 0),
      lastThirdOfTheNight: DateTime(2026, 6, 13, 2, 40),
      tomorrowFajr: DateTime(2026, 6, 13, 4, 0),
    );

    test('Duha spans sunrise +15m until 15m before Dhuhr', () {
      final window = SunnahCatalog.timedReminderWindow(
        SunnahType.duha,
        times,
      )!;
      expect(window.start, DateTime(2026, 6, 12, 5, 15));
      expect(window.end, DateTime(2026, 6, 12, 11, 45));
    });

    test('Witr and Qiyam end at tomorrow Fajr', () {
      final witr = SunnahCatalog.timedReminderWindow(
        SunnahType.witr,
        times,
      )!;
      expect(witr.start, DateTime(2026, 6, 12, 20, 40));
      expect(witr.end, times.tomorrowFajr);

      final qiyam = SunnahCatalog.timedReminderWindow(
        SunnahType.qiyam,
        times,
      )!;
      expect(qiyam.start, DateTime(2026, 6, 13, 2, 40));
      expect(qiyam.end, times.tomorrowFajr);
    });
  });

  group('AppSettings timed reminder flags', () {
    test('remaining timed reminders default ON when keys are missing', () {
      final fromEmpty = AppSettings.fromMap(const {});
      expect(fromEmpty.sunnahRemindDuha, isTrue);
      expect(fromEmpty.sunnahRemindWitr, isTrue);
      expect(fromEmpty.sunnahRemindQiyam, isTrue);
      expect(fromEmpty.sunnahReminderAlarm, isFalse);

      final legacy = Map<String, String>.from(AppSettings.defaultValues)
        ..remove('sunnah_remind_duha')
        ..remove('sunnah_remind_witr')
        ..remove('sunnah_remind_qiyam')
        ..remove('sunnah_reminder_alarm');
      final restored = AppSettings.fromMap(legacy);
      expect(restored.sunnahRemindDuha, isTrue);
      expect(restored.sunnahRemindWitr, isTrue);
      expect(restored.sunnahRemindQiyam, isTrue);
      expect(restored.sunnahReminderAlarm, isFalse);
    });

    test('flags persist through toMap and copyWith', () {
      final settings = AppSettings.defaults().copyWith(
        sunnahRemindQiyam: false,
        sunnahReminderAlarm: true,
      );
      final roundTrip = AppSettings.fromMap(settings.toMap());
      expect(roundTrip.sunnahRemindDuha, isTrue);
      expect(roundTrip.sunnahRemindWitr, isTrue);
      expect(roundTrip.sunnahRemindQiyam, isFalse);
      expect(roundTrip.sunnahReminderAlarm, isTrue);
    });

    test('legacy Ishraq rakah default is kept as the Duha default', () {
      final restored = AppSettings.fromMap({
        'sunnah_default_rakahs_json': '{"ishraq":4}',
      });
      expect(restored.sunnahDefaultRakahs['duha'], 4);
      expect(restored.sunnahDefaultRakahs.containsKey('ishraq'), isFalse);
    });
  });

  group('ReminderSchedulerService Sunnah engagement', () {
    late Directory tempDir;
    late AppDatabase database;
    late SettingsRepository settingsRepo;
    late PrayerRepository prayerRepo;
    late SunnahRepository sunnahRepo;
    late _FakeNotificationService fake;
    late ReminderSchedulerService service;

    final baseSettings = AppSettings.defaults().copyWith(onboarded: true);
    final fixedDate = DateTime(2026, 6, 11, 12); // Thursday.
    late PrayerTimeService timeService;
    late PrayerDayTimes times;
    late String dateKey;
    late DateTime preSunrise;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'muslim_pack_sunnah_reminder_',
      );
      database = AppDatabase.instance;
      database.usePath(p.join(tempDir.path, 'test.db'));
      await database.initMain();
      settingsRepo = SettingsRepository(database: database);
      prayerRepo = PrayerRepository(database: database);
      sunnahRepo = SunnahRepository(database: database);
      fake = _FakeNotificationService();
      service = ReminderSchedulerService(
        settingsRepository: settingsRepo,
        prayerRepository: prayerRepo,
        sunnahRepository: sunnahRepo,
        notificationService: fake,
      );
      ReminderSchedulerService.resetTimedNaflShowCache();

      timeService = PrayerTimeService(baseSettings);
      times = timeService.timesFor(fixedDate);
      dateKey = times.dateKey;
      preSunrise = times.sunrise.subtract(const Duration(minutes: 10));
    });

    tearDown(() async {
      await AppDatabase.instance.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> save(AppSettings settings) =>
        settingsRepo.saveSettings(settings);

    test('Friday Dhuhr notifications use the Jumu\'ah name', () async {
      await save(baseSettings);
      final friday = DateTime(2026, 6, 12, 11, 55); // Friday, before Dhuhr.
      await service.rescheduleAll(now: friday);

      final fridayTimes = timeService.timesFor(friday);
      final dhuhrId = AlarmId.build(
        fridayTimes.dateKey,
        PrayerType.dhuhr,
        0,
      );
      expect(
        fake.nagTitles[dhuhrId],
        ArabicStrings.notifNagTitle.replaceFirst(
          '%s',
          ArabicStrings.fridayPrayer,
        ),
      );
      expect(
        fake.nagBodies[dhuhrId],
        contains(
          ArabicStrings.notifNagBody.replaceFirst(
            '%s',
            ArabicStrings.fridayPrayer,
          ),
        ),
      );
    });

    test('weekday Dhuhr notifications keep the normal name', () async {
      await save(baseSettings);
      await service.rescheduleAll(now: preSunrise);

      final dhuhrId = AlarmId.build(dateKey, PrayerType.dhuhr, 0);
      expect(
        fake.nagTitles[dhuhrId],
        ArabicStrings.notifNagTitle.replaceFirst('%s', ArabicStrings.dhuhr),
      );
    });

    test('schedules the remaining timed Nafl for the day when enabled', () async {
      await save(baseSettings);
      await service.rescheduleAll(now: preSunrise);

      final duhaId = AlarmId.timedNafl(dateKey, 1);
      final witrId = AlarmId.timedNafl(dateKey, 2);
      final qiyamId = AlarmId.timedNafl(dateKey, 3);

      expect(fake.scheduledSunnah, isNot(contains(AlarmId.timedNafl(dateKey, 0))));
      expect(fake.scheduledSunnah[duhaId], times.sunrise.add(const Duration(minutes: 15)));
      expect(fake.scheduledSunnah[witrId], times.isha.add(const Duration(minutes: 10)));
      expect(fake.scheduledSunnah[qiyamId], times.lastThirdOfTheNight);

      for (final id in [duhaId, witrId, qiyamId]) {
        expect(fake.scheduledSunnahActions[id], SunnahReminderAction.markNaflDone);
        final decoded = jsonDecode(fake.scheduledSunnahPayloads[id]!) as Map;
        expect(decoded['dateKey'], dateKey);
        expect(decoded['sunnah'], isNotEmpty);
        expect(fake.scheduledSunnahTimeouts[id], isNotNull);
        expect(fake.shownSunnah, isNot(contains(id)));
      }
    });

    test('alarm mode skips timed Nafl notifications', () async {
      await save(baseSettings.copyWith(sunnahReminderAlarm: true));
      await service.rescheduleAll(now: preSunrise);

      expect(fake.scheduledSunnah, isEmpty);
      expect(fake.shownSunnah, isEmpty);
    });

    test('alarm mode does not show an active timed window as a notification',
        () async {
      await save(baseSettings.copyWith(sunnahReminderAlarm: true));
      final midDuha = times.sunrise.add(const Duration(minutes: 50));
      await service.rescheduleAll(now: midDuha);

      expect(
        fake.shownSunnah,
        isNot(contains(AlarmId.timedNafl(dateKey, 1))),
      );
      expect(fake.scheduledSunnah, isEmpty);
    });

    test('skips a disabled Duha reminder', () async {
      await save(baseSettings.copyWith(sunnahRemindDuha: false));
      await service.rescheduleAll(now: preSunrise);

      expect(
        fake.scheduledSunnah,
        isNot(contains(AlarmId.timedNafl(dateKey, 1))),
      );
    });

    test('skips a timed Nafl that is already logged for that day', () async {
      await save(baseSettings);
      await sunnahRepo.upsertRakahs(dateKey, SunnahType.witr, 3);
      await service.rescheduleAll(now: preSunrise);

      expect(
        fake.scheduledSunnah,
        isNot(contains(AlarmId.timedNafl(dateKey, 2))),
      );
      expect(
        fake.scheduledSunnah,
        contains(AlarmId.timedNafl(dateKey, 1)),
      );
    });

    test('schedules no Sunnah reminders or hints when tracking is off', () async {
      await save(baseSettings.copyWith(sunnahEnabled: false));
      await service.rescheduleAll(now: preSunrise);

      expect(fake.scheduledSunnah, isEmpty);
      expect(fake.shownSunnah, isEmpty);
      for (final body in fake.nagBodies.values) {
        expect(body, isNot(contains(ArabicStrings.sunnahHintPrefix)));
      }
    });

    test('appends remaining-linked hints to pre-adhan and nag bodies', () async {
      await save(baseSettings.copyWith(preReminderMinutes: 30));
      await service.rescheduleAll(now: preSunrise);

      final preBody = fake.nagBodies[AlarmId.build(
        dateKey,
        PrayerType.dhuhr,
        AlarmId.preReminderSlot,
      )]!;
      expect(preBody, contains(ArabicStrings.sunnahHintPrefix));
      expect(preBody, contains(SunnahType.dhuhrBefore.nameAr));
      expect(preBody, isNot(contains(SunnahType.dhuhrAfter.nameAr)));

      final nagBody = fake.nagBodies[AlarmId.build(
        dateKey,
        PrayerType.dhuhr,
        0,
      )]!;
      expect(nagBody, contains(SunnahType.dhuhrBefore.nameAr));
      expect(nagBody, contains(SunnahType.dhuhrAfter.nameAr));
    });

    test('shows an active timed window immediately once', () async {
      await save(baseSettings);
      final midDuha = times.sunrise.add(const Duration(minutes: 50));
      await service.rescheduleAll(now: midDuha);

      final duhaId = AlarmId.timedNafl(dateKey, 1);

      expect(fake.shownSunnah[duhaId], SunnahReminderAction.markNaflDone);
      expect(fake.scheduledSunnah, isNot(contains(duhaId)));
      expect(fake.shownSunnah, isNot(contains(AlarmId.timedNafl(dateKey, 0))));
      expect(
        fake.scheduledSunnah,
        isNot(contains(AlarmId.timedNafl(dateKey, 0))),
      );

      final expectedTimeout = times.dhuhr
          .subtract(const Duration(minutes: 15))
          .difference(midDuha);
      expect(fake.shownTimeouts[duhaId], expectedTimeout);

      await service.rescheduleAll(now: midDuha);
      expect(fake.shownIds.where((id) => id == duhaId).length, 1);
    });

    test('cross-midnight Witr and Qiyam use yesterday date key', () async {
      await save(baseSettings);
      final todayTimes = timeService.timesFor(DateTime(2026, 6, 12, 12));
      final now = todayTimes.fajr.subtract(const Duration(minutes: 10));
      final yesterdayKey = DateKeys.toDateKey(
        DateKeys.normalizeDay(now).subtract(const Duration(days: 1)),
      );

      await service.rescheduleAll(now: now);

      final witrId = AlarmId.timedNafl(yesterdayKey, 2);
      final qiyamId = AlarmId.timedNafl(yesterdayKey, 3);
      expect(fake.shownSunnah, contains(witrId));
      expect(fake.shownSunnah, contains(qiyamId));
    });

    test('follow-up reminds only about Sunnahs after the completed fard',
        () async {
      await save(baseSettings);
      final now = times.dhuhr.add(const Duration(minutes: 10));
      await service.onPrayerCompleted(dateKey, PrayerType.dhuhr, now: now);

      final followupId = AlarmId.followup(dateKey, PrayerType.dhuhr);
      expect(
        fake.shownSunnah[followupId],
        SunnahReminderAction.markSunnahsDone,
      );
      expect(
        fake.shownTitles[followupId],
        ArabicStrings.notifSunnahFollowupTitle.replaceFirst(
          '%s',
          PrayerType.dhuhr.nameForDateKey(dateKey),
        ),
      );
      expect(
        fake.shownBodies[followupId],
        contains(SunnahType.dhuhrAfter.nameAr),
      );
      expect(
        fake.shownBodies[followupId],
        isNot(contains(SunnahType.dhuhrBefore.nameAr)),
      );
      final window = timeService.getWindow(dateKey, PrayerType.dhuhr);
      expect(
        fake.shownTimeouts[followupId],
        window.missedCutoffAt.difference(now),
      );
    });

    test('alarm mode does not post the follow-up as a notification', () async {
      await save(baseSettings.copyWith(sunnahReminderAlarm: true));
      final now = times.dhuhr.add(const Duration(minutes: 10));
      await service.onPrayerCompleted(dateKey, PrayerType.dhuhr, now: now);

      expect(
        fake.shownSunnah,
        isNot(contains(AlarmId.followup(dateKey, PrayerType.dhuhr))),
      );
    });

    test('before-fard Sunnahs never trigger a post-completion follow-up',
        () async {
      await save(baseSettings);
      final now = times.fajr.add(const Duration(minutes: 10));
      await service.onPrayerCompleted(dateKey, PrayerType.fajr, now: now);

      expect(
        fake.shownSunnah,
        isNot(contains(AlarmId.followup(dateKey, PrayerType.fajr))),
      );
    });

    test('follow-up timeout floors at 30 seconds', () async {
      await save(baseSettings);
      final now = times.asr.add(const Duration(minutes: 30));
      await service.onPrayerCompleted(dateKey, PrayerType.dhuhr, now: now);

      expect(
        fake.shownTimeouts[AlarmId.followup(dateKey, PrayerType.dhuhr)],
        const Duration(seconds: 30),
      );
    });

    test('skips the follow-up when all linked Sunnahs are logged', () async {
      await save(baseSettings);
      final now = times.dhuhr.add(const Duration(minutes: 10));
      await sunnahRepo.upsertRakahs(dateKey, SunnahType.dhuhrBefore, 4);
      await sunnahRepo.upsertRakahs(dateKey, SunnahType.dhuhrAfter, 2);

      await service.onPrayerCompleted(dateKey, PrayerType.dhuhr, now: now);

      expect(
        fake.shownSunnah,
        isNot(contains(AlarmId.followup(dateKey, PrayerType.dhuhr))),
      );
    });

    test('skips the follow-up when the fard alert mode is silent', () async {
      final modes = Map<PrayerType, PrayerAlertMode>.from(
        baseSettings.prayerAlertModes,
      )..[PrayerType.fajr] = PrayerAlertMode.silent;
      await save(baseSettings.copyWith(prayerAlertModes: modes));
      final now = times.fajr.add(const Duration(minutes: 10));

      await service.onPrayerCompleted(dateKey, PrayerType.fajr, now: now);

      expect(
        fake.shownSunnah,
        isNot(contains(AlarmId.followup(dateKey, PrayerType.fajr))),
      );
    });

    test('skips the follow-up when Sunnah tracking is disabled', () async {
      await save(baseSettings.copyWith(sunnahEnabled: false));
      final now = times.fajr.add(const Duration(minutes: 10));

      await service.onPrayerCompleted(dateKey, PrayerType.fajr, now: now);

      expect(
        fake.shownSunnah,
        isNot(contains(AlarmId.followup(dateKey, PrayerType.fajr))),
      );
    });

    test('logging the last linked Sunnah cancels its follow-up', () async {
      await save(baseSettings);
      final now = times.fajr.add(const Duration(minutes: 10));
      await sunnahRepo.upsertRakahs(
        dateKey,
        SunnahType.fajrBefore,
        2,
        now: now,
      );

      await service.onSunnahChanged(dateKey, SunnahType.fajrBefore, now: now);

      expect(
        fake.cancelled,
        contains(AlarmId.followup(dateKey, PrayerType.fajr)),
      );
    });

    test('logging a timed Nafl cancels its reminder id', () async {
      await save(baseSettings);
      final now = times.isha.add(const Duration(minutes: 20));
      await sunnahRepo.upsertRakahs(dateKey, SunnahType.witr, 3, now: now);

      await service.onSunnahChanged(dateKey, SunnahType.witr, now: now);

      expect(
        fake.cancelled,
        contains(AlarmId.timedNafl(dateKey, 2)),
      );
    });

    test('follow-up action logs only Sunnahs after the fard', () async {
      await save(baseSettings);
      final response = NotificationResponse(
        notificationResponseType:
            NotificationResponseType.selectedNotificationAction,
        actionId: 'mark_sunnahs_done',
        payload: jsonEncode({
          'action': 'sunnah_followup',
          'dateKey': dateKey,
          'prayer': PrayerType.dhuhr.dbKey,
        }),
      );

      await handleNotificationAction(
        response,
        scheduler: service,
        settingsRepository: settingsRepo,
        prayerRepository: prayerRepo,
        sunnahRepository: sunnahRepo,
      );

      final entries = await sunnahRepo.getByDateKey(dateKey);
      expect(entries.containsKey(SunnahType.dhuhrAfter), isTrue);
      expect(
        entries[SunnahType.dhuhrAfter]?.rakahs,
        SunnahType.dhuhrAfter.defaultRakahs,
      );
      expect(entries.containsKey(SunnahType.dhuhrBefore), isFalse);
      expect(
        fake.cancelled,
        contains(AlarmId.followup(dateKey, PrayerType.dhuhr)),
      );
    });

    test('shared handler logs a timed Nafl on mark_nafl_done', () async {
      await save(baseSettings);
      final response = NotificationResponse(
        notificationResponseType:
            NotificationResponseType.selectedNotificationAction,
        actionId: 'mark_nafl_done',
        payload: jsonEncode({
          'action': 'nafl_reminder',
          'dateKey': dateKey,
          'sunnah': SunnahType.witr.dbKey,
        }),
      );

      await handleNotificationAction(
        response,
        scheduler: service,
        settingsRepository: settingsRepo,
        prayerRepository: prayerRepo,
        sunnahRepository: sunnahRepo,
      );

      final entries = await sunnahRepo.getByDateKey(dateKey);
      expect(entries[SunnahType.witr]?.rakahs, SunnahType.witr.defaultRakahs);
      expect(fake.cancelled, contains(AlarmId.timedNafl(dateKey, 2)));
    });

    test('shared handler mark_done writes the prayer and posts a follow-up', () async {
      await save(baseSettings);
      final response = NotificationResponse(
        notificationResponseType:
            NotificationResponseType.selectedNotificationAction,
        actionId: 'mark_done',
        payload: jsonEncode({
          'action': 'prayer_nag',
          'dateKey': dateKey,
          'prayer': PrayerType.dhuhr.dbKey,
        }),
      );

      await handleNotificationAction(
        response,
        scheduler: service,
        settingsRepository: settingsRepo,
        prayerRepository: prayerRepo,
        sunnahRepository: sunnahRepo,
      );

      final entry = await prayerRepo.getEntry(dateKey, PrayerType.dhuhr);
      expect(entry, isNotNull);
      expect(entry!.status, PrayerStatus.doneOnTime);
      expect(
        fake.shownSunnah,
        contains(AlarmId.followup(dateKey, PrayerType.dhuhr)),
      );
    });
  });
}
