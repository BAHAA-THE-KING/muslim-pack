import 'app_settings.dart';
import 'enums.dart';
import 'sunnah_models.dart';

/// Internal visual elevation tier for a calendar day.
///
/// IMPORTANT: these names are code-only identifiers. Never display RPG-style
/// words such as "نادر" / "أسطوري" in the UI.
enum CalendarDayTier { none, rare, epic, legendary, mythic }

class CalendarDayTierResolver {
  const CalendarDayTierResolver._();

  static const int _requiredFards = 5;

  /// Resolves the earned tier for a single day.
  static CalendarDayTier resolve({
    required bool tracked,
    required Map<PrayerType, PrayerStatus> statuses,
    required Set<SunnahType> completedSunnahs,
    required AppSettings settings,
    required DateTime date,
  }) {
    if (!tracked || !settings.calendarTierStylesEnabled) {
      return CalendarDayTier.none;
    }

    final completedFards = PrayerType.values
        .where((prayer) => statuses[prayer]?.isCompleted ?? false)
        .length;
    if (completedFards < _requiredFards) return CalendarDayTier.none;

    final anyQada = PrayerType.values.any(
      (prayer) => statuses[prayer] == PrayerStatus.qadaDone,
    );
    if (anyQada) return CalendarDayTier.rare;

    // All five obligatory prayers were prayed on time.
    if (!settings.sunnahEnabled) return CalendarDayTier.epic;

    final requiredRawatib = SunnahCatalog.requiredRawatibForDate(
      date,
      settings,
    );
    final rawatibComplete = requiredRawatib.isNotEmpty &&
        requiredRawatib.every(completedSunnahs.contains);
    if (!rawatibComplete) return CalendarDayTier.epic;

    final topTier = SunnahCatalog.topTierNawafil(settings);
    if (topTier.isNotEmpty && topTier.every(completedSunnahs.contains)) {
      return CalendarDayTier.mythic;
    }
    return CalendarDayTier.legendary;
  }
}
