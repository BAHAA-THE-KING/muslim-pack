import '../../services/prayer_time_service.dart';

/// The eight time-of-day windows used to illustrate the Home hero card.
enum DayTimespan {
  preDawn('الفجر'),
  sunrise('الشروق'),
  morningDuha('الضحى'),
  midday('الظهيرة'),
  afternoon('العصر'),
  sunset('المغرب'),
  night('العشاء والليل'),
  lateNight('الثلث الأخير');

  const DayTimespan(this.labelAr);

  final String labelAr;
}

class DayTimespanSnapshot {
  const DayTimespanSnapshot({
    required this.timespan,
    required this.progress,
  });

  final DayTimespan timespan;

  /// Progress through the current span, in the inclusive `[0, 1]` range.
  final double progress;
}

class DayTimespanResolver {
  const DayTimespanResolver._();

  static const Duration _sunriseWindow = Duration(minutes: 45);
  static const Duration _sunsetLead = Duration(minutes: 30);

  /// Resolves the current timespan using today's prayer times, consulting
  /// yesterday's times for the pre-Fajr tail of the night.
  static DayTimespanSnapshot resolve({
    required DateTime now,
    required PrayerDayTimes today,
    PrayerDayTimes? yesterday,
  }) {
    if (now.isBefore(today.fajr)) {
      final previous = yesterday ?? today;
      if (now.isBefore(previous.middleOfTheNight)) {
        return _snapshot(
          DayTimespan.night,
          now,
          previous.isha,
          previous.middleOfTheNight,
        );
      }
      return _snapshot(
        DayTimespan.lateNight,
        now,
        previous.middleOfTheNight,
        today.fajr,
      );
    }

    final sunriseEnd = today.sunrise.add(_sunriseWindow);
    if (now.isBefore(today.sunrise)) {
      return _snapshot(DayTimespan.preDawn, now, today.fajr, today.sunrise);
    }
    if (now.isBefore(sunriseEnd)) {
      return _snapshot(
        DayTimespan.sunrise,
        now,
        today.sunrise,
        sunriseEnd,
      );
    }
    if (now.isBefore(today.dhuhr)) {
      return _snapshot(
        DayTimespan.morningDuha,
        now,
        sunriseEnd,
        today.dhuhr,
      );
    }
    if (now.isBefore(today.asr)) {
      return _snapshot(DayTimespan.midday, now, today.dhuhr, today.asr);
    }

    final sunsetStart = today.maghrib.subtract(_sunsetLead);
    if (now.isBefore(sunsetStart)) {
      return _snapshot(
        DayTimespan.afternoon,
        now,
        today.asr,
        sunsetStart,
      );
    }
    if (now.isBefore(today.isha)) {
      return _snapshot(
        DayTimespan.sunset,
        now,
        sunsetStart,
        today.isha,
      );
    }
    if (now.isBefore(today.middleOfTheNight)) {
      return _snapshot(
        DayTimespan.night,
        now,
        today.isha,
        today.middleOfTheNight,
      );
    }
    return _snapshot(
      DayTimespan.lateNight,
      now,
      today.middleOfTheNight,
      today.tomorrowFajr,
    );
  }

  static DayTimespanSnapshot _snapshot(
    DayTimespan timespan,
    DateTime now,
    DateTime start,
    DateTime end,
  ) {
    final total = end.difference(start).inMilliseconds;
    final elapsed = now.difference(start).inMilliseconds;
    final progress = total <= 0 ? 0.0 : (elapsed / total).clamp(0.0, 1.0);
    return DayTimespanSnapshot(timespan: timespan, progress: progress);
  }
}
