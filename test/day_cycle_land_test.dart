import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_pack/domain/models/hero_scene_style.dart';
import 'package:muslim_pack/features/today/hero_scene/day_cycle_view.dart';
import 'package:muslim_pack/features/today/hero_scene/hero_scene_background.dart';

void main() {
  Future<List<int>> renderScene({
    required int step,
    double elapsedSec = 0.0,
    Size size = const Size(400, 260),
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    DayCyclePainter(
      dayT: step / 100.0,
      step: step,
      elapsedSec: elapsedSec,
    ).paint(canvas, size);
    final image = await recorder.endRecording().toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return bytes!.buffer.asUint8List();
  }

  (int r, int g, int b) rgbAt(List<int> data, int width, int x, int y) {
    final i = (y * width + x) * 4;
    return (data[i], data[i + 1], data[i + 2]);
  }

  test('afternoon scene paints exact sky, lake, and green peninsula shore', () async {
    final data = await renderScene(step: 46, elapsedSec: 0.0);

    // Top sky at step 46 (#1E88E5)
    final sky = rgbAt(data, 400, 200, 4);
    expect(sky.$3, greaterThan(sky.$1));
    expect(sky.$3, greaterThan(200));

    // Right-side lake water below 0.62h (#039BE5)
    final lake = rgbAt(data, 400, 340, 185);
    expect(lake.$3, greaterThan(lake.$2));
    expect(lake.$3, greaterThan(180));

    // Left foreground shore (#2E7D32)
    final shore = rgbAt(data, 400, 80, 225);
    expect(shore.$2, greaterThan(shore.$3));
    expect(shore.$2, greaterThan(90));
  });

  test('midnight scene paints dark sky and continuous ambient animation', () async {
    final frame0 = await renderScene(step: 0, elapsedSec: 0.2);
    final frame1 = await renderScene(step: 0, elapsedSec: 1.9);

    // Midnight sky (#090D1A) is dark navy, not daytime blue.
    final midnightSky = rgbAt(frame0, 400, 200, 4);
    expect(midnightSky.$1, lessThan(20));
    expect(midnightSky.$2, lessThan(25));
    expect(midnightSky.$3, lessThan(40));

    expect(frame0, isNot(orderedEquals(frame1)));
  });

  testWidgets('day cycle fills the hero card and animates over time', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: const [
              HeroSceneBackground(
                progress: 50,
                child: SizedBox(height: 180, child: Text('hero')),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final scene = tester.getSize(find.byType(DayCycleView));
    final card = tester.getSize(find.byType(HeroSceneBackground));
    expect(scene.width, card.width);
    expect(scene.height, card.height);
    expect(card.height, 180);
  });

  testWidgets('pixel scene keeps the hero card sized to its content', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: HeroSceneBackground(
            style: HeroSceneStyle.retroPixel,
            animated: false,
            child: SizedBox(height: 180, child: Text('hero')),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(DayCycleView), findsNothing);
    expect(tester.getSize(find.byType(HeroSceneBackground)).height, 180);
  });
}
