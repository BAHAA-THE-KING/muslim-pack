import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_pack/features/today/hero_scene/day_cycle_view.dart';
import 'package:muslim_pack/features/today/hero_scene/hero_scene_background.dart';

void main() {
  test('day cycle paints land across the bottom of the scene', () async {
    const size = Size(400, 220);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    DayCyclePainter(t: 0.20, step: 20).paint(canvas, size);
    final image = await recorder.endRecording().toImage(400, 220);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final data = bytes!.buffer.asUint8List();

    Color pixel(int x, int y) {
      final i = (y * 400 + x) * 4;
      return Color.fromARGB(data[i + 3], data[i], data[i + 1], data[i + 2]);
    }

    final bottom = pixel(200, 210);
    expect(bottom.green, greaterThan(bottom.blue));
    expect(bottom.green, greaterThan(80));

    final raisedLand = pixel(200, 150);
    expect(raisedLand.green, greaterThan(raisedLand.blue));
    expect(raisedLand.green, greaterThan(80));
  });

  test('cloud motion changes the painted scene', () async {
    Future<List<int>> paint(double motion) async {
      const size = Size(400, 220);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      DayCyclePainter(t: 0.20, step: 20, motion: motion).paint(canvas, size);
      final image = await recorder.endRecording().toImage(400, 220);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      return bytes!.buffer.asUint8List();
    }

    final first = await paint(0);
    final later = await paint(0.35);
    expect(first, isNot(orderedEquals(later)));
  });

  testWidgets('day cycle fills the hero card inside a scrolling list', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: const [
              HeroSceneBackground(
                progress: 20,
                child: SizedBox(height: 180, child: Text('hero')),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final scene = tester.getSize(find.byType(DayCycleView));
    final card = tester.getSize(find.byType(HeroSceneBackground));
    expect(scene.width, card.width);
    expect(scene.height, card.height);
    expect(card.height, greaterThan(180));
  });
}
