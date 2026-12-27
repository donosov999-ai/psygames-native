import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/domino_sums/equations.dart';
import 'package:psygames_flutter/games/puzzles/domino_sums/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

const equationWitness = [
  (0, 8, 7, 4),
  (1, 9, 4, 2),
  (2, 3, 2, 1),
  (10, 11, 0, 5),
  (4, 12, 4, 1),
  (5, 13, 3, 1),
  (6, 14, 5, 6),
  (7, 15, 2, 6),
  (16, 17, 4, 6),
  (24, 25, 7, 3),
  (18, 19, 2, 2),
  (26, 27, 2, 3),
  (20, 21, 1, 5),
  (28, 29, 8, 6),
  (22, 23, 5, 3),
  (30, 31, 1, 0),
  (32, 33, 5, 4),
  (40, 41, 5, 5),
  (34, 42, 3, 3),
  (35, 43, 2, 8),
  (36, 37, 2, 5),
  (44, 45, 5, 7),
  (38, 46, 6, 3),
  (39, 47, 1, 6),
  (48, 49, 6, 6),
  (56, 57, 6, 0),
  (50, 51, 1, 1),
  (58, 59, 2, 0),
  (52, 60, 3, 4),
  (53, 61, 3, 0),
  (54, 55, 4, 4),
  (62, 63, 4, 0),
];

void put(DominoEquations board, int a, int b, int p, int q) {
  final reverse = p > q;
  expect(
    board.place(
      a,
      b,
      reverse ? (first: q, second: p) : (first: p, second: q),
      reverse: reverse,
    ),
    isTrue,
  );
}

void main() {
  test('all 32 unique tiles reconcile all sixteen equations', () {
    final board = DominoEquations();
    expect(board.remaining.length, 32);
    expect(board.remaining[(first: 0, second: 0)], isNull);
    expect(board.lineCorrect(0, vertical: false), isNull);
    for (final (a, b, first, second) in equationWitness) {
      put(board, a, b, first, second);
    }
    expect(board.stockPlaced, isTrue);
    expect(board.expression(1, vertical: false), '4 = 20 + 51 − 1 − 66');
    expect(board.expression(2, vertical: true), '20 + 2 ÷ 2 = 33 − 12');
    expect(board.lineCorrect(2, vertical: true), isTrue);
    expect(board.solved, isTrue);

    board.remove(8);
    put(board, 0, 8, 4, 7);
    expect(board.stockPlaced, isTrue);
    expect(board.lineCorrect(0, vertical: false), isFalse);
    expect(board.solved, isFalse);
  });

  test(
    'special and ordinary inventories cannot cross their slot boundaries',
    () {
      final board = DominoEquations();
      expect(board.place(0, 8, (first: 1, second: 4)), isFalse);
      expect(board.place(1, 9, (first: 4, second: 7)), isFalse);
      expect(board.place(0, 1, (first: 4, second: 7)), isFalse);
      put(board, 8, 0, 4, 7);
      expect(board.pipAt(0), 7);
      expect(board.pipAt(8), 4);
      expect(board.place(24, 25, (first: 4, second: 7)), isFalse);
    },
  );

  test(
    'mathematically equal numbers with leading zero and zero divisors lose',
    () {
      final board = DominoEquations();
      for (final (a, b, p, q) in [
        (56, 57, 0, 6),
        (58, 59, 2, 0),
        (52, 60, 2, 1),
        (53, 61, 3, 6),
        (62, 63, 1, 0),
      ]) {
        put(board, a, b, p, q);
      }
      expect(board.expression(7, vertical: false), '06 + 20 = 16 + 10');
      expect(board.lineCorrect(7, vertical: false), isFalse);

      final division = DominoEquations();
      for (final (a, b, p, q) in equationWitness) {
        if (a != 26 && a != 30) put(division, a, b, p, q);
      }
      put(division, 26, 27, 0, 1);
      expect(division.expression(2, vertical: true), '20 + 2 ÷ 0 = 33 − 12');
      expect(division.lineCorrect(2, vertical: true), isFalse);
    },
  );

  testWidgets('mode picker, row and column selectors, slot placement and win', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(414, 896);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => L.load('en'));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => DominoSumsScreen.choose(context),
              child: const Text('Other modes'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Other modes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Domino equations'));
    await tester.pumpAndSettle();
    // Кнопка ведёт на общий вход режима, партию начинает «Начать».
    await tester.tap(find.byKey(const Key('game-start-face')).hitTestable());
    await tester.pumpAndSettle();

    Finder keyed(String id) => find.byKey(ValueKey('domino-equations-$id'));

    Future<void> tap(Finder finder) async {
      await Scrollable.ensureVisible(tester.element(finder), alignment: 0.55);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(keyed('header-column-2'));
    expect(find.text('C   ·· + · ÷ · = ·· − ··'), findsOneWidget);
    await tap(keyed('tile-1-4'));
    await tap(keyed('cell-0'));
    expect(find.text('This domino does not fit that pair.'), findsOneWidget);
    for (final (a, b, first, second) in equationWitness) {
      final values = [first, second]..sort();
      await tap(keyed('tile-${values.first}-${values.last}'));
      if (first > second) await tap(keyed('flip'));
      await tap(keyed('cell-$a'));
      expect(
        find.descendant(of: keyed('cell-$a'), matching: find.text('$first')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: keyed('cell-$b'), matching: find.text('$second')),
        findsOneWidget,
      );
    }
    expect(find.text('All equations are correct'), findsOneWidget);
  });
}
