import '../../core/constants/arabic_strings.dart';
import '../../core/utils/date_keys.dart';

enum PrayerType {
  fajr('fajr', 'الفجر', 2),
  dhuhr('dhuhr', 'الظهر', 4),
  asr('asr', 'العصر', 4),
  maghrib('maghrib', 'المغرب', 3),
  isha('isha', 'العشاء', 4);

  const PrayerType(this.dbKey, this.nameAr, this.rakahs);

  final String dbKey;
  final String nameAr;
  final int rakahs;

  String get rakahLabel => switch (rakahs) {
    2 => 'ركعتان',
    3 => '3 ركعات',
    _ => '$rakahs ركعات',
  };

  /// Display name for a specific day. Jumu'ah replaces Dhuhr on Fridays.
  String nameFor({bool isFriday = false}) =>
      isFriday && this == PrayerType.dhuhr
          ? ArabicStrings.fridayPrayer
          : nameAr;

  /// Convenience wrapper for call sites that only have a date key.
  String nameForDateKey(String dateKey) => nameFor(
        isFriday: DateKeys.fromDateKey(dateKey).weekday == DateTime.friday,
      );

  static PrayerType fromDbKey(String key) {
    return PrayerType.values.firstWhere(
      (prayer) => prayer.dbKey == key,
      orElse: () => PrayerType.fajr,
    );
  }

  static PrayerType? tryFromDbKey(String key) {
    for (final prayer in PrayerType.values) {
      if (prayer.dbKey == key) return prayer;
    }
    return null;
  }
}

enum PrayerStatus {
  upcoming('upcoming', 'قادمة'),
  activePending('active_pending', 'حالية - بانتظار الصلاة'),
  doneOnTime('done_on_time', 'تمت في وقتها'),
  missed('missed', 'فائتة'),
  qadaDone('qada_done', 'تم قضاؤها');

  const PrayerStatus(this.dbKey, this.nameAr);

  final String dbKey;
  final String nameAr;

  /// Statuses that may be persisted in `daily_prayers.status`.
  static const persisted = <PrayerStatus>{
    PrayerStatus.doneOnTime,
    PrayerStatus.missed,
    PrayerStatus.qadaDone,
  };

  bool get isCompleted =>
      this == PrayerStatus.doneOnTime || this == PrayerStatus.qadaDone;

  static PrayerStatus fromDbKey(String key) {
    return PrayerStatus.values.firstWhere(
      (status) => status.dbKey == key,
      orElse: () => PrayerStatus.upcoming,
    );
  }
}

enum PrayerAlertMode {
  notification('notification', 'إشعار تفاعلي'),
  fullscreenAlarm('fullscreen_alarm', 'منبه كامل الشاشة'),
  silent('silent', 'صامت بدون تنبيه');

  const PrayerAlertMode(this.dbKey, this.nameAr);

  final String dbKey;
  final String nameAr;

  static PrayerAlertMode fromDbKey(String key) {
    return PrayerAlertMode.values.firstWhere(
      (mode) => mode.dbKey == key,
      orElse: () => PrayerAlertMode.notification,
    );
  }
}

enum FajrCutoffMode {
  sunrise('sunrise', 'عند الشروق (الأصل الشرعي)'),
  dhuhr('dhuhr', 'الاستمرار بالتذكير حتى الظهر');

  const FajrCutoffMode(this.dbKey, this.nameAr);

  final String dbKey;
  final String nameAr;

  static FajrCutoffMode fromDbKey(String key) {
    return FajrCutoffMode.values.firstWhere(
      (mode) => mode.dbKey == key,
      orElse: () => FajrCutoffMode.sunrise,
    );
  }
}

enum IshaNagCutoffMode {
  islamicMidnight('islamic_midnight', 'التوقف عند منتصف الليل الشرعي'),
  fajr('fajr', 'الاستمرار طوال الليل حتى الفجر');

  const IshaNagCutoffMode(this.dbKey, this.nameAr);

  final String dbKey;
  final String nameAr;

  static IshaNagCutoffMode fromDbKey(String key) {
    return IshaNagCutoffMode.values.firstWhere(
      (mode) => mode.dbKey == key,
      orElse: () => IshaNagCutoffMode.islamicMidnight,
    );
  }
}

enum QadaResolvedSource {
  custom('custom'),
  calendar('calendar');

  const QadaResolvedSource(this.dbKey);

  final String dbKey;

  static QadaResolvedSource fromDbKey(String key) {
    return QadaResolvedSource.values.firstWhere(
      (source) => source.dbKey == key,
      orElse: () => QadaResolvedSource.custom,
    );
  }
}

enum SpecificResolveMode {
  prayedOnTimeCorrection,
  madeUpSpecificDayNow,
}
