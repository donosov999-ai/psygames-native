import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/level_map.dart';

/// Ranked wins briefly show field feedback before displaying their rewards.
Future<void> finishVictoryCelebration(WidgetTester tester) async {
  final celebration = find.byKey(const Key('level-victory-celebration'));
  for (var i = 0; i < 20 && celebration.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(celebration, findsOneWidget);
  expect(find.byKey(const Key('level-result-stars')), findsNothing);
  expect(find.byKey(const Key('level-result-next')), findsNothing);
  await tester.pump(); // The first ticker frame establishes elapsed time zero.
  await tester.pump(VictoryTrailTiming.celebration);
  for (var i = 0; i < 12 && celebration.evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(celebration, findsNothing);
}
