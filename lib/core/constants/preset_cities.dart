import '../../domain/models/enums.dart' show PrayerType;

/// Offline city presets so manual location selection works with zero network.
class CityPreset {
  const CityPreset({
    required this.nameAr,
    required this.countryAr,
    required this.latitude,
    required this.longitude,
    required this.defaultMethodKey,
  });

  final String nameAr;
  final String countryAr;
  final double latitude;
  final double longitude;
  final String defaultMethodKey;

  String get displayName => '$nameAr - $countryAr';
}

class PresetCities {
  const PresetCities._();

  static const List<CityPreset> all = [
    CityPreset(
      nameAr: 'مكة المكرمة',
      countryAr: 'السعودية',
      latitude: 21.4225,
      longitude: 39.8262,
      defaultMethodKey: 'umm_al_qura',
    ),
    CityPreset(
      nameAr: 'المدينة المنورة',
      countryAr: 'السعودية',
      latitude: 24.5247,
      longitude: 39.5692,
      defaultMethodKey: 'umm_al_qura',
    ),
    CityPreset(
      nameAr: 'الرياض',
      countryAr: 'السعودية',
      latitude: 24.7136,
      longitude: 46.6753,
      defaultMethodKey: 'umm_al_qura',
    ),
    CityPreset(
      nameAr: 'جدة',
      countryAr: 'السعودية',
      latitude: 21.4858,
      longitude: 39.1925,
      defaultMethodKey: 'umm_al_qura',
    ),
    CityPreset(
      nameAr: 'الدمام',
      countryAr: 'السعودية',
      latitude: 26.4207,
      longitude: 50.0888,
      defaultMethodKey: 'umm_al_qura',
    ),
    CityPreset(
      nameAr: 'دبي',
      countryAr: 'الإمارات',
      latitude: 25.2048,
      longitude: 55.2708,
      defaultMethodKey: 'dubai',
    ),
    CityPreset(
      nameAr: 'أبوظبي',
      countryAr: 'الإمارات',
      latitude: 24.4539,
      longitude: 54.3773,
      defaultMethodKey: 'dubai',
    ),
    CityPreset(
      nameAr: 'الدوحة',
      countryAr: 'قطر',
      latitude: 25.2854,
      longitude: 51.5310,
      defaultMethodKey: 'qatar',
    ),
    CityPreset(
      nameAr: 'الكويت',
      countryAr: 'الكويت',
      latitude: 29.3759,
      longitude: 47.9774,
      defaultMethodKey: 'kuwait',
    ),
    CityPreset(
      nameAr: 'المنامة',
      countryAr: 'البحرين',
      latitude: 26.2285,
      longitude: 50.5860,
      defaultMethodKey: 'umm_al_qura',
    ),
    CityPreset(
      nameAr: 'مسقط',
      countryAr: 'عمان',
      latitude: 23.5880,
      longitude: 58.3829,
      defaultMethodKey: 'dubai',
    ),
    CityPreset(
      nameAr: 'صنعاء',
      countryAr: 'اليمن',
      latitude: 15.3694,
      longitude: 44.1910,
      defaultMethodKey: 'umm_al_qura',
    ),
    CityPreset(
      nameAr: 'القاهرة',
      countryAr: 'مصر',
      latitude: 30.0444,
      longitude: 31.2357,
      defaultMethodKey: 'egyptian',
    ),
    CityPreset(
      nameAr: 'الإسكندرية',
      countryAr: 'مصر',
      latitude: 31.2001,
      longitude: 29.9187,
      defaultMethodKey: 'egyptian',
    ),
    CityPreset(
      nameAr: 'عمّان',
      countryAr: 'الأردن',
      latitude: 31.9454,
      longitude: 35.9284,
      defaultMethodKey: 'karachi',
    ),
    CityPreset(
      nameAr: 'القدس',
      countryAr: 'فلسطين',
      latitude: 31.7683,
      longitude: 35.2137,
      defaultMethodKey: 'karachi',
    ),
    CityPreset(
      nameAr: 'بيروت',
      countryAr: 'لبنان',
      latitude: 33.8938,
      longitude: 35.5018,
      defaultMethodKey: 'karachi',
    ),
    CityPreset(
      nameAr: 'دمشق',
      countryAr: 'سوريا',
      latitude: 33.5138,
      longitude: 36.2765,
      defaultMethodKey: 'karachi',
    ),
    CityPreset(
      nameAr: 'بغداد',
      countryAr: 'العراق',
      latitude: 33.3152,
      longitude: 44.3661,
      defaultMethodKey: 'karachi',
    ),
    CityPreset(
      nameAr: 'إسطنبول',
      countryAr: 'تركيا',
      latitude: 41.0082,
      longitude: 28.9784,
      defaultMethodKey: 'turkey',
    ),
    CityPreset(
      nameAr: 'الخرطوم',
      countryAr: 'السودان',
      latitude: 15.5007,
      longitude: 32.5599,
      defaultMethodKey: 'egyptian',
    ),
    CityPreset(
      nameAr: 'طرابلس',
      countryAr: 'ليبيا',
      latitude: 32.8872,
      longitude: 13.1913,
      defaultMethodKey: 'egyptian',
    ),
    CityPreset(
      nameAr: 'تونس',
      countryAr: 'تونس',
      latitude: 36.8065,
      longitude: 10.1815,
      defaultMethodKey: 'muslim_world_league',
    ),
    CityPreset(
      nameAr: 'الجزائر',
      countryAr: 'الجزائر',
      latitude: 36.7538,
      longitude: 3.0588,
      defaultMethodKey: 'muslim_world_league',
    ),
    CityPreset(
      nameAr: 'الرباط',
      countryAr: 'المغرب',
      latitude: 34.0209,
      longitude: -6.8416,
      defaultMethodKey: 'muslim_world_league',
    ),
    CityPreset(
      nameAr: 'نواكشوط',
      countryAr: 'موريتانيا',
      latitude: 18.0735,
      longitude: -15.9582,
      defaultMethodKey: 'muslim_world_league',
    ),
    CityPreset(
      nameAr: 'مقديشو',
      countryAr: 'الصومال',
      latitude: 2.0469,
      longitude: 45.3182,
      defaultMethodKey: 'muslim_world_league',
    ),
    CityPreset(
      nameAr: 'كوالالمبور',
      countryAr: 'ماليزيا',
      latitude: 3.1390,
      longitude: 101.6869,
      defaultMethodKey: 'singapore',
    ),
    CityPreset(
      nameAr: 'جاكرتا',
      countryAr: 'إندونيسيا',
      latitude: -6.2088,
      longitude: 106.8456,
      defaultMethodKey: 'singapore',
    ),
    CityPreset(
      nameAr: 'لندن',
      countryAr: 'بريطانيا',
      latitude: 51.5074,
      longitude: -0.1278,
      defaultMethodKey: 'muslim_world_league',
    ),
    CityPreset(
      nameAr: 'باريس',
      countryAr: 'فرنسا',
      latitude: 48.8566,
      longitude: 2.3522,
      defaultMethodKey: 'muslim_world_league',
    ),
    CityPreset(
      nameAr: 'برلين',
      countryAr: 'ألمانيا',
      latitude: 52.5200,
      longitude: 13.4050,
      defaultMethodKey: 'muslim_world_league',
    ),
    CityPreset(
      nameAr: 'نيويورك',
      countryAr: 'أمريكا',
      latitude: 40.7128,
      longitude: -74.0060,
      defaultMethodKey: 'north_america',
    ),
  ];

  /// All prayers in display order, exposed for convenience imports that only
  /// need the enum pass-through.
  static const List<PrayerType> prayerOrder = PrayerType.values;
}
