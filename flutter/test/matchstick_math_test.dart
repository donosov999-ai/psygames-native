import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/matchstick_math/model.dart';
import 'package:psygames_flutter/games/matchstick_math/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'each match equation has exactly one target within three relocations',
    () {
      for (final init in MatchEquation.deals) {
        final start = init.map((n) => digitSegments[n]).toList();
        final answers = <List<int>>[];
        for (var a = 0; a < 10; a++) {
          for (var b = 0; a + b < 10; b++) {
            final target = [a, b, a + b].map((n) => digitSegments[n]).toList();
            final take = <MatchSlot>[];
            final add = <MatchSlot>[];
            for (var digit = 0; digit < start.length; digit++) {
              for (var segment = 0; segment < 7; segment++) {
                final mask = 1 << segment;
                if (start[digit] & mask != 0 && target[digit] & mask == 0) {
                  take.add((digit: digit, segment: segment));
                }
                if (start[digit] & mask == 0 && target[digit] & mask != 0) {
                  add.add((digit: digit, segment: segment));
                }
              }
            }
            if (take.length != add.length || take.length > 3) continue;
            expect(take.length, 3);
            final equation = MatchEquation(init);
            for (var i = 0; i < take.length; i++) {
              expect(equation.move(take[i], add[i]), isTrue);
              expect(equation.solved, i == take.length - 1);
            }
            equation.reset();
            expect(equation.solved, isFalse);
            answers.add([a, b, a + b]);
          }
        }
        expect(answers, hasLength(1));
      }
    },
  );

  test(
    'the drawn signs give the unique four-digit solution without extra clues',
    () {
      expect(romanMatchStrokes.values.map((strokes) => strokes.length), [
        2,
        4,
        4,
        3,
        4,
        5,
        8,
      ]);
      expect(List.generate(10, (digit) => arabicMatchStrokes(digit).length), [
        6,
        2,
        5,
        5,
        4,
        5,
        6,
        3,
        7,
        6,
      ]);
      expect(romanNumber(2003), 'MMIII');
      expect(Iterable<int>.generate(4000).where(solvesTwentyTwo), [2003]);
      expect(solvesTwentyTwo(2390), isFalse);
      expect(solvesTwentyTwo(4003), isFalse);
    },
  );

  testWidgets('the new game switches to 22 matches and accepts an answer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    L.useForTest('en', {'matchstickMath': 'Matchstick math'});
    await tester.pumpWidget(const MaterialApp(home: MatchstickMathScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('22 matches'));
    await tester.pumpAndSettle();
    final field = find.byType(TextFormField);
    await tester.ensureVisible(field);
    await tester.enterText(field, '2390');
    await tester.pumpAndSettle();
    expect(find.text('Both forms need 22 matches'), findsNothing);
    await tester.enterText(field, '2003');
    await tester.pumpAndSettle();
    expect(find.text('MMIII · 22/22'), findsOneWidget);
    expect(find.text('Both forms need 22 matches'), findsOneWidget);
  });
}
