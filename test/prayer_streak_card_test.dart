import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_pack/core/constants/arabic_strings.dart';
import 'package:muslim_pack/domain/models/prayer_streak.dart';
import 'package:muslim_pack/features/today/prayer_streak_card.dart';

Widget _host(PrayerStreakSummary summary) {
  return MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: PrayerStreakCard(summary: summary)),
    ),
  );
}

void main() {
  testWidgets('hides silver when it matches gold', (tester) async {
    await tester.pumpWidget(
      _host(
        const PrayerStreakSummary(
          goldCurrent: 4,
          goldBest: 4,
          silverCurrent: 4,
          silverBest: 4,
          silverPending: false,
        ),
      ),
    );

    expect(find.text(ArabicStrings.streakGold), findsOneWidget);
    expect(find.text(ArabicStrings.streakSilver), findsNothing);
  });

  testWidgets('shows silver when it differs from gold', (tester) async {
    await tester.pumpWidget(
      _host(
        const PrayerStreakSummary(
          goldCurrent: 1,
          goldBest: 3,
          silverCurrent: 3,
          silverBest: 3,
          silverPending: false,
        ),
      ),
    );

    expect(find.text(ArabicStrings.streakGold), findsOneWidget);
    expect(find.text(ArabicStrings.streakSilver), findsOneWidget);
  });
}
