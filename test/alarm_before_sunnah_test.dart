import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/domain/models/sunnah_models.dart';
import 'package:muslim_pack/features/alarms/alarm_ring_screen.dart';

Widget _host(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: child,
      ),
    ),
  );
}

void main() {
  testWidgets('shows unmarked before-fard Sunnahs and logs the tapped one',
      (tester) async {
    final logged = <SunnahType>[];

    await tester.pumpWidget(
      _host(
        AlarmBeforeSunnahChips(
          sunnahs: [SunnahType.dhuhrBefore, SunnahType.dhuhrAfter],
          isFriday: false,
          onLog: (sunnah) async => logged.add(sunnah),
        ),
      ),
    );

    expect(find.text(ArabicStrings.alarmBeforePrayerSunnahs), findsOneWidget);
    expect(find.byType(ActionChip), findsNWidgets(2));
    expect(
      find.widgetWithText(ActionChip, SunnahType.dhuhrBefore.nameAr),
      findsOneWidget,
    );

    await tester.tap(
      find.widgetWithText(ActionChip, SunnahType.dhuhrBefore.nameAr),
    );
    await tester.pump();

    expect(logged, [SunnahType.dhuhrBefore]);
  });

  testWidgets('uses Friday names for the chips on Fridays', (tester) async {
    await tester.pumpWidget(
      _host(
        AlarmBeforeSunnahChips(
          sunnahs: [SunnahType.dhuhrBefore],
          isFriday: true,
          onLog: (_) async {},
        ),
      ),
    );

    expect(
      find.widgetWithText(ActionChip, SunnahType.dhuhrBefore.fridayNameAr!),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(ActionChip, SunnahType.dhuhrBefore.nameAr),
      findsNothing,
    );
  });
}
