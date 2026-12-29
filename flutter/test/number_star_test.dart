import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counter/number_star.dart';
import 'package:psygames_flutter/games/counter/number_star_screen.dart';
import 'package:psygames_flutter/games/counter/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const solutions = [
  [10, 4, 3, 6, 1, 7, 12, 9, 8, 11, 2, 5],
  [9, 11, 4, 2, 3, 7, 5, 12, 1, 8, 10, 6],
  [10, 1, 11, 6, 7, 2, 8, 3, 12, 4, 9, 5],
];

void fill(NumberStar board, List<int> values) {
  for (final (cell, value) in values.indexed) {
    if (board.given.containsKey(cell)) {
      expect(board.valueAt(cell), value);
    } else {
      expect(board.put(cell, value), isTrue);
    }
  }
}

void main() {
  test('three complete stars satisfy all six directional sums', () {
    for (final (index, values) in solutions.indexed) {
      final board = NumberStar.board(index);
      expect(board.solved, isFalse);
      fill(board, values);
      expect(board.solved, isTrue);
      expect(
        List.generate(NumberStar.lines.length, board.lineTotal),
        board.targets,
      );
    }
  });

  test('the givens and six clues determine one solution on each star', () {
    for (var index = 0; index < NumberStar.boardCount; index++) {
      final board = NumberStar.board(index);
      final values = [
        for (var cell = 0; cell < NumberStar.cellCount; cell++)
          board.given[cell],
      ];
      final used = board.given.values.toSet();

      int countSolutions(int cell) {
        if (cell == NumberStar.cellCount) return 1;
        if (values[cell] != null) return countSolutions(cell + 1);
        var count = 0;
        for (var value = 1; value <= NumberStar.cellCount; value++) {
          if (!used.add(value)) continue;
          values[cell] = value;
          final obeysCompletedLines = NumberStar.lines.indexed.every((line) {
            final (lineIndex, cells) = line;
            final entries = cells.map((cell) => values[cell]);
            return entries.contains(null) ||
                entries.whereType<int>().reduce((a, b) => a + b) ==
                    board.targets[lineIndex];
          });
          if (obeysCompletedLines) count += countSolutions(cell + 1);
          values[cell] = null;
          used.remove(value);
          if (count > 1) break;
        }
        return count;
      }

      expect(countSolutions(0), 1, reason: 'board $index');
    }
  });

  test('preserving both horizontal sums does not excuse diagonal errors', () {
    final board = NumberStar.board(0);
    final swapped = [...solutions.first];
    swapped[4] = 7;
    swapped[5] = 1;
    fill(board, swapped);
    expect(board.lineCorrect(0), isTrue);
    expect(board.lineCorrect(1), isTrue);
    expect(board.lineCorrect(3), isTrue);
    expect(board.lineCorrect(5), isFalse);
    expect(board.solved, isFalse);
  });

  test('a number can occupy only one triangle and givens are immutable', () {
    final board = NumberStar.board(0);
    expect(board.put(0, null), isFalse);
    expect(board.put(4, 10), isFalse);
    expect(board.put(4, 13), isFalse);
    expect(board.put(4, 0), isFalse);
    expect(board.put(4, 1), isTrue);
    expect(board.put(5, 1), isFalse);
    expect(board.put(4, null), isTrue);
    expect(board.put(5, 1), isTrue);
  });

  testWidgets(
    'opens from Sum Builder settings, highlights a clue and completes a board',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.runAsync(() => L.load('en'));
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await tester.pumpWidget(MaterialApp(home: CounterScreen(state: state)));
      await tester.pumpAndSettle();
      final entry = find.text('Number star');
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      // Кнопка ведёт на общий вход режима, партию начинает «Начать».
      await tester.tap(find.byKey(const Key('game-start-face')).hitTestable());
      await tester.pumpAndSettle();
      expect(find.byType(NumberStarScreen), findsOneWidget);

      Future<void> tapKey(String key) async {
        final widget = find.byKey(ValueKey(key));
        await tester.ensureVisible(widget);
        await tester.tap(widget);
        await tester.pumpAndSettle();
      }

      await tapKey('number-star-line-0');
      expect(find.text('4 + 3 + 6 + · + · = 21'), findsOneWidget);
      final board = NumberStar.board(0);
      for (final (cell, value) in solutions.first.indexed) {
        if (!board.given.containsKey(cell)) {
          await tapKey('number-star-cell-$cell');
          for (final digit in '$value'.split('')) {
            await tapKey('number-star-digit-$digit');
          }
          if (value == 1 &&
              find.byKey(const Key('number-star-solved')).evaluate().isEmpty) {
            await tapKey('number-star-cell-$cell');
          }
        }
      }
      expect(find.byKey(const Key('number-star-solved')), findsOneWidget);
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
      expect(find.byType(CounterScreen), findsOneWidget);
    },
  );
}
