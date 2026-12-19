/// Selectable rendering styles for the Home hero-card time-of-day scene.
///
/// The `dbKey` values are persisted in `app_settings.hero_scene_style`.
enum HeroSceneStyle {
  dayCycle('day_cycle', 'التحريك'),
  retroPixel('retro_pixel', 'بيكسل كلاسيكي'),
  smoothVector('smooth_vector', 'رسوم هادئة'),
  minimalGradient('minimal_gradient', 'تدرج بسيط');

  const HeroSceneStyle(this.dbKey, this.labelAr);

  final String dbKey;
  final String labelAr;

  bool get usesDayCycle => this == HeroSceneStyle.dayCycle;

  bool get canAnimate => this != HeroSceneStyle.minimalGradient;

  static HeroSceneStyle fromDbKey(String? key) {
    for (final style in HeroSceneStyle.values) {
      if (style.dbKey == key) return style;
    }
    return HeroSceneStyle.dayCycle;
  }
}
