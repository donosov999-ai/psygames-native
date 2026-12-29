import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/math_slider/arithmetic_grid.dart';
import 'package:psygames_flutter/games/math_slider/arithmetic_grid_screen.dart';
import 'package:psygames_flutter/games/math_slider/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const solutions = [
  [1, 2, 5, 7, 4, 1, 1, 3, 4, 1, 1, 3, 1, 2, 4, 8],
  [3, 8, 3, 8, 8, 1, 1, 8, 2, 1, 4, 8, 9, 8, 8, 8],
];

void fill(ArithmeticGrid board, List<int> solution) {
  for (final (cell, value) in solution.indexed) {
    if (!board.given.containsKey(cell)) {
      expect(board.put(cell, value), isTrue);
    } else {
      expect(board.digit(cell), value);
    }
  }
}

void main() {
  test(
    'author solutions require all eight equations and allow repeated digits',
    () {
      for (final (index, solution) in solutions.indexed) {
        final board = ArithmeticGrid.board(index);
        expect(board.solved, isFalse);
        fill(board, solution);
        expect(board.score(vertical: false), 4);
        expect(board.score(vertical: true), 4);
        expect(board.solved, isTrue);
        final chosen = board.given.keys.first;
        expect(board.put(chosen, null), isFalse);
        expect(board.put(chosen, 9), isFalse);
        expect(board.solved, isTrue);
      }
    },
  );

  test('four valid rows alone do not win and blank cells stop the win', () {
    final board = ArithmeticGrid.board(0);
    fill(board, solutions.first);
    board.put(0, 2);
    board.put(1, 1);
    expect(board.score(vertical: false), 4);
    expect(board.score(vertical: true), 2);
    expect(board.solved, isFalse);
    board.put(0, 1);
    board.put(1, null);
    expect(board.solved, isFalse);
    expect(board.put(1, 0), isFalse);
    expect(board.put(1, 10), isFalse);
  });

  test('priority and exact fractional intermediate are both enforced', () {
    final board = ArithmeticGrid(
      rows: ['+/', '/*', '++', '++'],
      columns: ['++', '++', '++', '++'],
      given: {0: 3, 1: 4, 2: 2, 4: 3, 5: 2, 6: 4},
    );
    board.put(3, 5);
    board.put(7, 6);
    expect(board.lineCorrect(0, vertical: false), isTrue);
    expect(board.lineCorrect(1, vertical: false), isTrue);
    board.put(3, 4); // (3 + 4) ÷ 2, wrongly rounded up.
    board.put(7, 4); // (3 ÷ 2), wrongly truncated before multiplying.
    expect(board.lineCorrect(0, vertical: false), isFalse);
    expect(board.lineCorrect(1, vertical: false), isFalse);
  });

  testWidgets('Math Slider settings lead to a playable grid and next round', (
    tester,
  ) async {
    await tester.runAsync(() => L.load('en'));
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await tester.pumpWidget(MaterialApp(home: MathSliderScreen(state: state)));
    await tester.pumpAndSettle();
    final entry = find.text('Arithmetic grid');
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    // Кнопка ведёт на общий вход режима, партию начинает «Начать».
    await tester.tap(find.byKey(const Key('game-start-face')).hitTestable());
    await tester.pumpAndSettle();
    expect(find.byType(ArithmeticGridScreen), findsOneWidget);

    Future<void> tapKey(String key) async {
      final widget = find.byKey(ValueKey(key));
      await tester.ensureVisible(widget);
      await tester.tap(widget);
      await tester.pumpAndSettle();
    }

    final first = ArithmeticGrid.board(0);
    for (final (cell, value) in solutions.first.indexed) {
      if (!first.given.containsKey(cell)) {
        await tapKey('arithmetic-grid-cell-$cell');
        await tapKey('arithmetic-grid-digit-$value');
      }
    }
    expect(find.byKey(const Key('arithmetic-grid-solved')), findsOneWidget);
    await tester.tap(find.byKey(const Key('level-result-next')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('spatial-hud-level')),
        matching: find.textContaining('2/'),
      ),
      findsOneWidget,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MathSliderScreen), findsOneWidget);
  });
}
