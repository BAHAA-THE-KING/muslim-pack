import '../../core/constants/arabic_strings.dart';
import '../../services/prayer_time_service.dart';
import 'app_settings.dart';
import 'enums.dart';

/// Broad grouping used by the settings UI and the tracking engine.
enum SunnahCategory {
  rawatibConfirmed('rawatib_confirmed', 'السنن الرواتب المؤكدة'),
  rawatibNonConfirmed('rawatib_non_confirmed', 'السنن غير المؤكدة'),
  dailyNawafil('daily_nawafil', 'النوافل اليومية المستقلة'),
  occasionalNawafil('occasional_nawafil', 'نوافل الأسباب والتطوع');

  const SunnahCategory(this.dbKey, this.nameAr);

  final String dbKey;
  final String nameAr;
}

/// Where a Sunnah sits relative to the obligatory prayer timeline.
enum SunnahTiming { beforeFard, afterFard, independent, occasional }

/// A one-shot timed reminder window for an independent daily Nafl.
class NaflWindow {
  const NaflWindow({
    required this.sunnah,
    required this.dateKey,
    required this.start,
    required this.end,
  });

  final SunnahType sunnah;
  final String dateKey;
  final DateTime start;
  final DateTime end;
}

/// Every tracked Sunnah / Nafl. The `dbKey` is what gets persisted in the
/// `daily_sunnahs` table.
enum SunnahType {
  // ---- Confirmed Rawatib: 5 items / 12 rak'ahs -------------------------
  fajrBefore(
    'fajr_before',
    'سنة الفجر القبلية',
    SunnahCategory.rawatibConfirmed,
    SunnahTiming.beforeFard,
    PrayerType.fajr,
    2,
    2,
    2,
    2,
  ),
  dhuhrBefore(
    'dhuhr_before',
    'سنة الظهر القبلية',
    SunnahCategory.rawatibConfirmed,
    SunnahTiming.beforeFard,
    PrayerType.dhuhr,
    4,
    2,
    4,
    2,
    'نفل قبل الجمعة',
  ),
  dhuhrAfter(
    'dhuhr_after',
    'سنة الظهر البعدية',
    SunnahCategory.rawatibConfirmed,
    SunnahTiming.afterFard,
    PrayerType.dhuhr,
    2,
    2,
    4,
    2,
    'سنة الجمعة البعدية',
  ),
  maghribAfter(
    'maghrib_after',
    'سنة المغرب البعدية',
    SunnahCategory.rawatibConfirmed,
    SunnahTiming.afterFard,
    PrayerType.maghrib,
    2,
    2,
    2,
    2,
  ),
  ishaAfter(
    'isha_after',
    'سنة العشاء البعدية',
    SunnahCategory.rawatibConfirmed,
    SunnahTiming.afterFard,
    PrayerType.isha,
    2,
    2,
    2,
    2,
  ),

  // ---- Non-confirmed prayer-linked Sunnahs: 4 items --------------------
  dhuhrAfterExtra(
    'dhuhr_after_extra',
    'ركعتان إضافيتان بعد الظهر',
    SunnahCategory.rawatibNonConfirmed,
    SunnahTiming.afterFard,
    PrayerType.dhuhr,
    2,
    2,
    2,
    2,
  ),
  asrBefore(
    'asr_before',
    'سنة العصر القبلية',
    SunnahCategory.rawatibNonConfirmed,
    SunnahTiming.beforeFard,
    PrayerType.asr,
    4,
    2,
    4,
    2,
  ),
  maghribBefore(
    'maghrib_before',
    'سنة المغرب القبلية',
    SunnahCategory.rawatibNonConfirmed,
    SunnahTiming.beforeFard,
    PrayerType.maghrib,
    2,
    2,
    2,
    2,
  ),
  ishaBefore(
    'isha_before',
    'سنة العشاء القبلية',
    SunnahCategory.rawatibNonConfirmed,
    SunnahTiming.beforeFard,
    PrayerType.isha,
    2,
    2,
    2,
    2,
  ),

  // ---- Independent daily Nawafil: 4 items ------------------------------
  ishraq(
    'ishraq',
    'صلاة الإشراق',
    SunnahCategory.dailyNawafil,
    SunnahTiming.independent,
    null,
    2,
    2,
    4,
    2,
  ),
  duha(
    'duha',
    'صلاة الضحى',
    SunnahCategory.dailyNawafil,
    SunnahTiming.independent,
    null,
    2,
    2,
    12,
    2,
  ),
  witr(
    'witr',
    'صلاة الوتر',
    SunnahCategory.dailyNawafil,
    SunnahTiming.independent,
    null,
    3,
    1,
    11,
    2,
  ),
  qiyam(
    'qiyam',
    'قيام الليل / التهجد',
    SunnahCategory.dailyNawafil,
    SunnahTiming.independent,
    null,
    2,
    2,
    20,
    2,
  ),

  // ---- Occasional / reason-based Nawafil: 9 items ----------------------
  tahiyyatMasjid(
    'tahiyyat_masjid',
    'تحية المسجد',
    SunnahCategory.occasionalNawafil,
    SunnahTiming.occasional,
    null,
    2,
    2,
    4,
    2,
  ),
  sunnahWudu(
    'sunnah_wudu',
    'سنة الوضوء',
    SunnahCategory.occasionalNawafil,
    SunnahTiming.occasional,
    null,
    2,
    2,
    4,
    2,
  ),
  istikharah(
    'istikharah',
    'صلاة الاستخارة',
    SunnahCategory.occasionalNawafil,
    SunnahTiming.occasional,
    null,
    2,
    2,
    2,
    2,
  ),
  tawbah(
    'tawbah',
    'صلاة التوبة',
    SunnahCategory.occasionalNawafil,
    SunnahTiming.occasional,
    null,
    2,
    2,
    2,
    2,
  ),
  hajah(
    'hajah',
    'صلاة الحاجة',
    SunnahCategory.occasionalNawafil,
    SunnahTiming.occasional,
    null,
    2,
    2,
    2,
    2,
  ),
  tarawih(
    'tarawih',
    'صلاة التراويح',
    SunnahCategory.occasionalNawafil,
    SunnahTiming.occasional,
    null,
    8,
    2,
    20,
    2,
  ),
  kusuf(
    'kusuf',
    'صلاة الكسوف / الخسوف',
    SunnahCategory.occasionalNawafil,
    SunnahTiming.occasional,
    null,
    2,
    2,
    2,
    2,
  ),
  eid(
    'eid',
    'صلاة العيد',
    SunnahCategory.occasionalNawafil,
    SunnahTiming.occasional,
    null,
    2,
    2,
    2,
    2,
  ),
  generalNafl(
    'general_nafl',
    'نفل مطلق',
    SunnahCategory.occasionalNawafil,
    SunnahTiming.occasional,
    null,
    2,
    2,
    40,
    2,
  );

  const SunnahType(
    this.dbKey,
    this.nameAr,
    this.category,
    this.timing,
    this.linkedPrayer,
    this.defaultRakahs,
    this.minRakahs,
    this.maxRakahs,
    this.rakahStep, [
    this.fridayNameAr,
  ]);

  final String dbKey;
  final String nameAr;
  final SunnahCategory category;
  final SunnahTiming timing;
  final PrayerType? linkedPrayer;
  final int defaultRakahs;
  final int minRakahs;
  final int maxRakahs;
  final int rakahStep;

  /// Alternate name used on Fridays (Jumu'ah replaces Dhuhr).
  final String? fridayNameAr;

  bool get isFlexible => maxRakahs > minRakahs;

  /// True when this Sunnah must be performed before its linked fard prayer.
  /// Once the fard is logged, reminding about it is too late.
  bool get isBeforeFard => timing == SunnahTiming.beforeFard;

  String nameFor({bool isFriday = false}) =>
      isFriday && fridayNameAr != null ? fridayNameAr! : nameAr;

  static SunnahType? tryFromDbKey(String key) {
    for (final type in SunnahType.values) {
      if (type.dbKey == key) return type;
    }
    return null;
  }
}

extension SunnahTypeTimedReminder on SunnahType {
  /// Index in the 3_100_000 AlarmId range, or null for reminder-free types.
  int? get timedReminderIndex => switch (this) {
    SunnahType.ishraq => 0,
    SunnahType.duha => 1,
    SunnahType.witr => 2,
    SunnahType.qiyam => 3,
    _ => null,
  };
}

/// Pure helper methods that answer the tracking rules.
class SunnahCatalog {
  const SunnahCatalog._();

  /// The four independently toggleable timed Nafl reminders.
  static const List<SunnahType> timedReminderTypes = [
    SunnahType.ishraq,
    SunnahType.duha,
    SunnahType.witr,
    SunnahType.qiyam,
  ];

  static List<SunnahType> get confirmedRawatib => [
    for (final type in SunnahType.values)
      if (type.category == SunnahCategory.rawatibConfirmed) type,
  ];

  static List<SunnahType> get nonConfirmed => [
    for (final type in SunnahType.values)
      if (type.category == SunnahCategory.rawatibNonConfirmed) type,
  ];

  static List<SunnahType> get dailyNawafil => [
    for (final type in SunnahType.values)
      if (type.category == SunnahCategory.dailyNawafil) type,
  ];

  static List<SunnahType> get occasionalNawafil => [
    for (final type in SunnahType.values)
      if (type.category == SunnahCategory.occasionalNawafil) type,
  ];

  static List<SunnahType> byCategory(SunnahCategory category) => [
    for (final type in SunnahType.values)
      if (type.category == category) type,
  ];

  /// Confirmed Rawatib linked to [prayer] (plus non-confirmed when enabled and
  /// Witr after Isha when configured). Disabled keys are filtered out.
  static List<SunnahType> linkedForPrayer(
    PrayerType prayer,
    AppSettings settings, {
    required bool isFriday,
  }) {
    final result = <SunnahType>[];
    for (final type in SunnahType.values) {
      if (type.linkedPrayer != prayer) continue;
      if (settings.sunnahDisabledKeys.contains(type.dbKey)) continue;
      switch (type.category) {
        case SunnahCategory.rawatibConfirmed:
          result.add(type);
        case SunnahCategory.rawatibNonConfirmed:
          if (settings.sunnahShowNonConfirmed) result.add(type);
        case SunnahCategory.dailyNawafil:
        case SunnahCategory.occasionalNawafil:
          break;
      }
    }
    if (prayer == PrayerType.isha &&
        settings.sunnahShowWitrAfterIsha &&
        !settings.sunnahDisabledKeys.contains(SunnahType.witr.dbKey)) {
      result.add(SunnahType.witr);
    }
    result.sort((a, b) {
      final byTiming = a.timing.index.compareTo(b.timing.index);
      if (byTiming != 0) return byTiming;
      return a.index.compareTo(b.index);
    });
    return result;
  }

  /// Same order as [linkedForPrayer], minus anything already logged that day.
  static List<SunnahType> remainingLinkedForPrayer(
    PrayerType prayer,
    AppSettings settings, {
    required bool isFriday,
    required Set<SunnahType> completed,
  }) {
    return [
      for (final type in linkedForPrayer(
        prayer,
        settings,
        isFriday: isFriday,
      ))
        if (!completed.contains(type)) type,
    ];
  }

  /// Unlogged Sunnahs that still need to be done before the fard. These belong
  /// on the alarm screen, where the user can log them before pressing "prayed".
  static List<SunnahType> remainingBeforeFardForPrayer(
    PrayerType prayer,
    AppSettings settings, {
    required bool isFriday,
    required Set<SunnahType> completed,
  }) => [
    for (final type in remainingLinkedForPrayer(
      prayer,
      settings,
      isFriday: isFriday,
      completed: completed,
    ))
      if (type.isBeforeFard) type,
  ];

  /// Unlogged Sunnahs still relevant after the fard was completed. Before-fard
  /// Sunnahs are excluded on purpose: after completion it is too late to do
  /// them, so they must not appear in the follow-up reminder.
  static List<SunnahType> remainingAfterFardForPrayer(
    PrayerType prayer,
    AppSettings settings, {
    required bool isFriday,
    required Set<SunnahType> completed,
  }) => [
    for (final type in remainingLinkedForPrayer(
      prayer,
      settings,
      isFriday: isFriday,
      completed: completed,
    ))
      if (!type.isBeforeFard) type,
  ];

  /// Short Arabic clause such as `لا تنسَ: سنة الفجر القبلية`.
  static String formatLinkedHint(
    List<SunnahType> types, {
    required bool isFriday,
  }) {
    if (types.isEmpty) return '';
    final names = types
        .map((type) => type.nameFor(isFriday: isFriday))
        .join(ArabicStrings.sunnahListSeparator);
    return '${ArabicStrings.sunnahHintPrefix} $names';
  }

  /// One-shot reminder window for a timed daily Nafl, or null when the type
  /// has no timed reminder.
  static NaflWindow? timedReminderWindow(
    SunnahType type,
    PrayerDayTimes times, {
    required bool ishraqReminderEnabled,
  }) {
    switch (type) {
      case SunnahType.ishraq:
        return NaflWindow(
          sunnah: type,
          dateKey: times.dateKey,
          start: times.sunrise.add(const Duration(minutes: 15)),
          end: times.sunrise.add(const Duration(minutes: 45)),
        );
      case SunnahType.duha:
        final start = times.sunrise.add(
          Duration(minutes: ishraqReminderEnabled ? 45 : 20),
        );
        final end = times.dhuhr.subtract(const Duration(minutes: 15));
        if (!end.isAfter(start)) return null;
        return NaflWindow(
          sunnah: type,
          dateKey: times.dateKey,
          start: start,
          end: end,
        );
      case SunnahType.witr:
        return NaflWindow(
          sunnah: type,
          dateKey: times.dateKey,
          start: times.isha.add(const Duration(minutes: 10)),
          end: times.tomorrowFajr,
        );
      case SunnahType.qiyam:
        return NaflWindow(
          sunnah: type,
          dateKey: times.dateKey,
          start: times.lastThirdOfTheNight,
          end: times.tomorrowFajr,
        );
      default:
        return null;
    }
  }

  /// Confirmed Rawatib required to earn the top calendar tiers. On Fridays the
  /// pre-Dhuhr Rawatib are skipped because Jumu'ah replaces Dhuhr.
  static List<SunnahType> requiredRawatibForDate(
    DateTime date,
    AppSettings settings,
  ) {
    final isFriday = date.weekday == DateTime.friday;
    return [
      for (final type in confirmedRawatib)
        if (!(isFriday && type == SunnahType.dhuhrBefore))
          if (!settings.sunnahDisabledKeys.contains(type.dbKey)) type,
    ];
  }

  /// Whether an independent daily Nafl is currently inside its allowed time.
  static bool isDailyNaflActiveNow(
    SunnahType type,
    PrayerDayTimes times,
    DateTime now,
  ) {
    switch (type) {
      case SunnahType.ishraq:
        final start = times.sunrise.add(const Duration(minutes: 15));
        final end = times.sunrise.add(const Duration(minutes: 45));
        return !now.isBefore(start) && now.isBefore(end);
      case SunnahType.duha:
        final start = times.sunrise.add(const Duration(minutes: 15));
        final end = times.dhuhr.subtract(const Duration(minutes: 15));
        return !now.isBefore(start) && now.isBefore(end);
      case SunnahType.witr:
      case SunnahType.qiyam:
        if (now.isBefore(times.fajr)) {
          // The tail of the previous night, before today's Fajr.
          return true;
        }
        return !now.isBefore(times.isha) && now.isBefore(times.tomorrowFajr);
      default:
        return false;
    }
  }

  /// The daily Nawafil that gate the highest calendar tier.
  static List<SunnahType> topTierNawafil(AppSettings settings) {
    final primary = [
      SunnahType.duha,
      SunnahType.witr,
      SunnahType.qiyam,
    ].where((type) => !settings.sunnahDisabledKeys.contains(type.dbKey)).toList();
    if (primary.isNotEmpty) return primary;
    return dailyNawafil
        .where((type) => !settings.sunnahDisabledKeys.contains(type.dbKey))
        .toList();
  }
}

/// A completed Sunnah row for one calendar day.
class DailySunnahEntry {
  const DailySunnahEntry({
    required this.dateKey,
    required this.sunnah,
    required this.rakahs,
    required this.completedAt,
    required this.updatedAt,
  });

  final String dateKey;
  final SunnahType sunnah;
  final int rakahs;
  final DateTime completedAt;
  final DateTime updatedAt;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'date_key': dateKey,
      'sunnah_key': sunnah.dbKey,
      'rakahs': rakahs,
      'completed_at': completedAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  static DailySunnahEntry? tryFromMap(Map<String, Object?> map) {
    final type = SunnahType.tryFromDbKey(map['sunnah_key'] as String? ?? '');
    if (type == null) return null;
    return DailySunnahEntry(
      dateKey: map['date_key'] as String,
      sunnah: type,
      rakahs: (map['rakahs'] as int?) ?? type.defaultRakahs,
      completedAt: DateTime.parse(map['completed_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}
