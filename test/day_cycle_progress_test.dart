import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_pack/features/today/hero_scene/day_cycle_view.dart';

void main() {
  test('day cycle progress maps local clock from 0 to 99', () {
    expect(dayCycleProgress(DateTime(2026, 12, 19, 0, 0, 0)), 0);
    expect(dayCycleProgress(DateTime(2026, 12, 19, 23, 59, 59)), 99);
    expect(dayCycleProgress(DateTime(2026, 12, 19, 12, 0, 0)), 50);
  });
}
