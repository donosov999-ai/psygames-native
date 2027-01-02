import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/math_slider/bracket_extrema.dart';
import 'package:psygames_flutter/games/math_slider/bracket_extrema_screen.dart';
import 'package:psygames_flutter/games/math_slider/exact_arithmetic.dart';
import 'package:psygames_flutter/games/math_slider/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('both exact extrema on each original board are playable', () {
    final cases = [
      (
        ['0', '4'],
        [
          [1, 1, 0],
          [1, 0, 0],
        ],
      ),
      (
        ['1/2', '10'],
        [
          [1, 1, 0, 0],
          [3, 2, 1, 0],
        ],
      ),
      (
        ['3/28', '-49'],
        [
          [0, 0, 0, 1, 0],
          [2, 1, 2, 1, 0],
        ],
      ),
    ];
    for (final (index, (results, paths)) in cases.indexed) {
      for (final goal in BracketGoal.values) {
        final round = BracketRound(BracketPuzzle.boards[index], goal);
        expect(round.solved, isFalse);
        for (final move in paths[goal.index]) {
          expect(round.group(move), BracketMove.grouped);
        }
        expect(round.result.toString(), results[goal.index]);
        expect(round.solved, isTrue);
      }
    }
  });

  test('valid grouping below the absolute maximum gives no credit', () {
    final round = BracketRound(BracketPuzzle.boards[2], BracketGoal.maximum);
    for (final move in [2, 1, 1, 0, 0]) {
      round.group(move);
    }
    expect(round.result.toString(), '-33');
    expect(round.solved, isFalse);
    round.undo();
    expect(round.result, isNull);
    round.reset();
    expect(round.expression, '7 ÷ 4 − 3 + 2 ÷ 5 + 2');
  });

  test(
    'zero divisor is excluded from the optimum and does not move the board',
    () {
      final puzzle = BracketPuzzle(
        [6, 3, 3],
        [ArithmeticSign.divide, ArithmeticSign.subtract],
      );
      final round = BracketRound(puzzle, BracketGoal.maximum);
      round.group(1);
      expect(round.group(0), BracketMove.divisionByZero);
      expect(round.expression, '6 ÷ (3 − 3)');
      expect(round.solved, isFalse);
      expect(puzzle.target(BracketGoal.maximum).toString(), '1');
      round.undo();
      expect(round.expression, '6 ÷ 3 − 3');
    },
  );

  testWidgets(
    'Math Slider links to both objectives without changing its route',
    (tester) async {
      await tester.runAsync(() => L.load('en'));
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await tester.pumpWidget(
        MaterialApp(home: MathSliderScreen(state: state)),
      );
      await tester.pumpAndSettle();
      final entry = find.text('Minimum and maximum');
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      // Кнопка ведёт на общий вход режима, партию начинает «Начать».
      await tester.tap(find.byKey(const Key('game-start-face')).hitTestable());
      await tester.pumpAndSettle();
      expect(find.byType(BracketExtremaScreen), findsOneWidget);

      Future<void> tapKey(String key) async {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }

      await tapKey('extrema-group-1');
      await tapKey('extrema-group-1');
      await tapKey('extrema-group-0');
      expect(find.byKey(const Key('extrema-solved')), findsOneWidget);
      expect(find.byKey(const Key('level-result-next')), findsNothing);
      await tapKey('extrema-maximum');
      await tapKey('extrema-group-1');
      await tapKey('extrema-group-0');
      await tapKey('extrema-group-0');
      expect(find.byKey(const Key('extrema-solved')), findsOneWidget);
      await tester.tap(find.byKey(const Key('level-result-next')));
      await tester.pumpAndSettle();
      expect(
        find.text('Puzzle 2/${BracketPuzzle.boards.length}'),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MathSliderScreen), findsOneWidget);
    },
  );
}
