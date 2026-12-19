import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_pack/features/today/hero_scene/day_cycle_view.dart';

void main() {
  test('day cycle progress maps local clock from 0 (midnight) to 99 (night)', () {
    expect(dayCycleProgress(DateTime(2026, 12, 19, 0, 0, 0)), 0);
    expect(dayCycleProgress(DateTime(2026, 12, 19, 23, 59, 59)), 99);
    expect(dayCycleProgress(DateTime(2026, 12, 19, 12, 0, 0)), 50);

    expect(DayPhase.fromStep(0), DayPhase.midnight);
    expect(DayPhase.fromStep(11), DayPhase.lateNight);
    expect(DayPhase.fromStep(20), DayPhase.dawn);
    expect(DayPhase.fromStep(36), DayPhase.morning);
    expect(DayPhase.fromStep(50), DayPhase.afternoon);
    expect(DayPhase.fromStep(68), DayPhase.lateAfternoon);
    expect(DayPhase.fromStep(78), DayPhase.sunsetEvening);
    expect(DayPhase.fromStep(90), DayPhase.night);
  });
}
