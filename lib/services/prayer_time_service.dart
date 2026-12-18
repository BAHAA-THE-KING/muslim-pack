import 'package:adhan/adhan.dart';
import 'package:intl/intl.dart';

import '../core/utils/date_keys.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/daily_prayer_entry.dart';
import '../domain/models/enums.dart';

/// The five obligatory prayer instants (plus passive milestones) for one
/// Gregorian calendar day.
class PrayerDayTimes {
  const PrayerDayTimes({
    required this.dateKey,
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    required this.middleOfTheNight,
    required this.lastThirdOfTheNight,
    required this.tomorrowFajr,
  });

  final String dateKey;
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;
  final DateTime middleOfTheNight;
  final DateTime lastThirdOfTheNight;
  final DateTime tomorrowFajr;

  DateTime startOf(PrayerType prayer) => switch (prayer) {
    PrayerType.fajr => fajr,
    PrayerType.dhuhr => dhuhr,
    PrayerType.asr => asr,
    PrayerType.maghrib => maghrib,
    PrayerType.isha => isha,
  };
}

class ActivePrayerWindow {
  const ActivePrayerWindow({
    required this.dateKey,
    required this.prayer,
    required this.window,
  });

  final String dateKey;
  final PrayerType prayer;
  final ComputedPrayerWindow window;
}

/// Wraps the `adhan` package and applies the app's dual-cutoff rules.
class PrayerTimeService {
  PrayerTimeService(this.settings);

  final AppSettings settings;

  static final DateFormat _timeFormat = DateFormat.jm('ar');

  static String formatTime(DateTime time) => _timeFormat.format(time);

  CalculationMethod get calculationMethod {
    switch (settings.calculationMethod) {
      case 'muslim_world_league':
        return CalculationMethod.muslim_world_league;
      case 'egyptian':
        return CalculationMethod.egyptian;
      case 'karachi':
        return CalculationMethod.karachi;
      case 'dubai':
        return CalculationMethod.dubai;
      case 'qatar':
        return CalculationMethod.qatar;
      case 'kuwait':
        return CalculationMethod.kuwait;
      case 'turkey':
        return CalculationMethod.turkey;
      case 'north_america':
        return CalculationMethod.north_america;
      case 'singapore':
        return CalculationMethod.singapore;
      case 'umm_al_qura':
      default:
        return CalculationMethod.umm_al_qura;
    }
  }

  CalculationParameters get parameters {
    final params = calculationMethod.getParameters();
    params.madhab = settings.madhab == 'hanafi' ? Madhab.hanafi : Madhab.shafi;
    final adjustments = settings.prayerAdjustments;
    params.adjustments = PrayerAdjustments(
      fajr: adjustments[PrayerType.fajr] ?? 0,
      sunrise: 0,
      dhuhr: adjustments[PrayerType.dhuhr] ?? 0,
      asr: adjustments[PrayerType.asr] ?? 0,
      maghrib: adjustments[PrayerType.maghrib] ?? 0,
      isha: adjustments[PrayerType.isha] ?? 0,
    );
    return params;
  }

  Coordinates get coordinates =>
      Coordinates(settings.latitude, settings.longitude);

  PrayerDayTimes timesFor(DateTime date) {
    final local = DateKeys.normalizeDay(date);
    final today = PrayerTimes(
      coordinates,
      DateComponents(local.year, local.month, local.day),
      parameters,
    );
    final tomorrowDate = local.add(const Duration(days: 1));
    final tomorrow = PrayerTimes(
      coordinates,
      DateComponents(
        tomorrowDate.year,
        tomorrowDate.month,
        tomorrowDate.day,
      ),
      parameters,
    );
    final sunnah = SunnahTimes(today);

    return PrayerDayTimes(
      dateKey: DateKeys.toDateKey(local),
      fajr: today.fajr,
      sunrise: today.sunrise,
      dhuhr: today.dhuhr,
      asr: today.asr,
      maghrib: today.maghrib,
      isha: today.isha,
      middleOfTheNight: sunnah.middleOfTheNight,
      lastThirdOfTheNight: sunnah.lastThirdOfTheNight,
      tomorrowFajr: tomorrow.fajr,
    );
  }

  ComputedPrayerWindow getWindow(String dateKey, PrayerType prayer) {
    return _windowFor(timesFor(DateKeys.fromDateKey(dateKey)), prayer);
  }

  ComputedPrayerWindow _windowFor(
    PrayerDayTimes times,
    PrayerType prayer,
  ) {
    switch (prayer) {
      case PrayerType.fajr:
        final nagCutoff = settings.fajrCutoffMode == FajrCutoffMode.dhuhr
            ? times.dhuhr
            : times.sunrise;
        return ComputedPrayerWindow(
          dateKey: times.dateKey,
          prayer: prayer,
          startAt: times.fajr,
          nagCutoffAt: nagCutoff,
          missedCutoffAt: nagCutoff,
          sunrise: times.sunrise,
        );
      case PrayerType.dhuhr:
        return ComputedPrayerWindow(
          dateKey: times.dateKey,
          prayer: prayer,
          startAt: times.dhuhr,
          nagCutoffAt: times.asr,
          missedCutoffAt: times.asr,
          sunrise: times.sunrise,
        );
      case PrayerType.asr:
        return ComputedPrayerWindow(
          dateKey: times.dateKey,
          prayer: prayer,
          startAt: times.asr,
          nagCutoffAt: times.maghrib,
          missedCutoffAt: times.maghrib,
          sunrise: times.sunrise,
        );
      case PrayerType.maghrib:
        return ComputedPrayerWindow(
          dateKey: times.dateKey,
          prayer: prayer,
          startAt: times.maghrib,
          nagCutoffAt: times.isha,
          missedCutoffAt: times.isha,
          sunrise: times.sunrise,
        );
      case PrayerType.isha:
        final nagCutoff =
            settings.ishaNagCutoffMode == IshaNagCutoffMode.fajr
            ? times.tomorrowFajr
            : times.middleOfTheNight;
        return ComputedPrayerWindow(
          dateKey: times.dateKey,
          prayer: prayer,
          startAt: times.isha,
          nagCutoffAt: nagCutoff,
          missedCutoffAt: times.tomorrowFajr,
          sunrise: times.sunrise,
        );
    }
  }

  Map<PrayerType, ComputedPrayerWindow> windowsForDate(DateTime date) {
    final times = timesFor(date);
    return {
      for (final prayer in PrayerType.values) prayer: _windowFor(times, prayer),
    };
  }

  /// Finds the currently active prayer window, including yesterday's Isha when
  /// `now` falls between midnight and today's Fajr.
  ActivePrayerWindow? findActiveWindow(DateTime now) {
    final today = DateKeys.normalizeDay(now);
    final todayTimes = timesFor(today);

    if (now.isBefore(todayTimes.fajr)) {
      final yesterday = today.subtract(const Duration(days: 1));
      final isha = _windowFor(
        timesFor(yesterday),
        PrayerType.isha,
      );
      if (isha.contains(now)) {
        return ActivePrayerWindow(
          dateKey: isha.dateKey,
          prayer: PrayerType.isha,
          window: isha,
        );
      }
    }

    for (final prayer in PrayerType.values) {
      final window = _windowFor(todayTimes, prayer);
      if (window.contains(now)) {
        return ActivePrayerWindow(
          dateKey: window.dateKey,
          prayer: prayer,
          window: window,
        );
      }
    }
    return null;
  }

  /// The next prayer that has not started yet (today, otherwise tomorrow Fajr).
  ComputedPrayerWindow nextUpcomingWindow(DateTime now) {
    final today = DateKeys.normalizeDay(now);
    final windows = windowsForDate(today);
    for (final prayer in PrayerType.values) {
      final window = windows[prayer]!;
      if (window.startAt.isAfter(now)) return window;
    }
    return windowsForDate(
      today.add(const Duration(days: 1)),
    )[PrayerType.fajr]!;
  }

  /// Windows whose active range intersects `[from, to]`, used by the rolling
  /// scheduler. Order is chronological by start time.
  List<ComputedPrayerWindow> windowsIntersecting(
    DateTime from,
    DateTime to,
  ) {
    final firstDay = DateKeys.normalizeDay(
      from.subtract(const Duration(days: 1)),
    );
    final lastDay = DateKeys.normalizeDay(to.add(const Duration(days: 1)));
    final result = <ComputedPrayerWindow>[];
    var cursor = firstDay;
    while (!cursor.isAfter(lastDay)) {
      final windows = windowsForDate(cursor);
      for (final window in windows.values) {
        if (window.startAt.isBefore(to) &&
            window.missedCutoffAt.isAfter(from)) {
          result.add(window);
        }
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    result.sort((a, b) => a.startAt.compareTo(b.startAt));
    return result;
  }
}
