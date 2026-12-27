import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/domino_sums/abc.dart';
import 'package:psygames_flutter/games/puzzles/domino_sums/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

const abcSolution = [
  (0, 8, 5, 4),
  (4, 12, 4, 5),
  (5, 6, 2, 1),
  (7, 15, 3, 2),
  (10, 11, 3, 1),
  (16, 17, 1, 2),
  (19, 27, 4, 3),
  (22, 23, 3, 5),
  (28, 29, 2, 4),
  (30, 31, 5, 1),
  (33, 41, 4, 1),
  (34, 42, 2, 5),
  (35, 43, 5, 2),
  (36, 37, 3, 1),
  (45, 46, 3, 4),
  (48, 49, 3, 5),
  (50, 58, 1, 4),
  (54, 55, 2, 4),
  (56, 57, 2, 3),
  (60, 61, 1, 5),
];

void populate(DominoAbc board) {
  for (final (a, b, first, second) in abcSolution.skip(1)) {
    final reverse = first > second;
    expect(
      board.place(
        a,
        b,
        reverse
            ? (first: second, second: first)
            : (first: first, second: second),
        reverse: reverse,
      ),
      isTrue,
    );
  }
}

void main() {
  test(
    'all twenty dominoes with gaps satisfy the sixteen lines and all edges',
    () {
      final board = DominoAbc.level();
      expect(board.pipAt(0), 5);
      expect(board.pipAt(8), 4);
      expect(board.solved, isFalse);
      populate(board);
      expect(board.stockPlaced, isTrue);
      expect(board.solved, isTrue);
      expect(board.pipAt(1), isNull);
      expect(board.line(0, vertical: false), [5, 4, 2, 1, 3]);
      expect(board.line(3, vertical: true), [1, 4, 3, 5, 2]);
      expect(board.lineCorrect(0, vertical: false), isTrue);
    },
  );

  test(
    'good counts and valid lines do not excuse a wrong opposite-edge clue',
    () {
      final original = DominoAbc.level();
      final board = DominoAbc(
        left: original.left,
        right: [2, ...original.right.skip(1)],
        top: original.top,
        bottom: original.bottom,
        given: const (
          first: 0,
          second: 8,
          tile: (first: 4, second: 5),
          reverse: true,
        ),
      );
      populate(board);
      expect(board.stockPlaced, isTrue);
      expect(board.line(0, vertical: false).toSet(), {1, 2, 3, 4, 5});
      expect(board.lineCorrect(0, vertical: false), isFalse);
      expect(board.solved, isFalse);
    },
  );

  test('duplicate pips, doubles, a third tile and wraparound are rejected appropriately', () {
    final board = DominoAbc.level();
    board.remove(8);
    expect(board.partnerAt(0), 8);
    expect(board.remaining[(first: 4, second: 5)], 1);
    expect(board.place(1, 2, (first: 1, second: 1)), isFalse);
    expect(board.place(15, 16, (first: 1, second: 2)), isFalse);
    expect(board.place(1, 2, (first: 1, second: 5)), isTrue);
    expect(board.lineCorrect(0, vertical: false), isFalse);
    expect(board.place(16, 17, (first: 1, second: 5)), isTrue);
    expect(board.place(24, 25, (first: 1, second: 5)), isFalse);
    board.remove(2);
    expect(board.remaining[(first: 1, second: 5)], 1);
    expect(board.place(24, 25, (first: 1, second: 5)), isTrue);
  });

  testWidgets(
    'Dominosa mode picker leads to a playable eight-by-eight ABC board',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(414, 896);
      addTearDown(tester.view.reset);
      await tester.runAsync(() => L.load('en'));
      SharedPreferences.setMockInitialValues({});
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
      await tester.tap(find.text('ABC dominoes'));
      await tester.pumpAndSettle();
      // Кнопка ведёт на общий вход режима, партию начинает «Начать».
      await tester.tap(find.byKey(const Key('game-start-face')).hitTestable());
      await tester.pumpAndSettle();

      Finder keyed(String id) => find.byKey(ValueKey('domino-abc-$id'));

      Future<void> tap(Finder widget) async {
        await tester.ensureVisible(widget);
        await tester.tap(widget);
        await tester.pumpAndSettle();
      }

      expect(tester.widget<InkWell>(keyed('cell-0')).onTap, isNull);
      for (final (a, b, first, second) in abcSolution.skip(1)) {
        final values = [first, second]..sort();
        final chip = keyed('tile-${values.first}-${values.last}');
        if (!tester.widget<ChoiceChip>(chip).selected) await tap(chip);
        if (find
            .descendant(
              of: keyed('flip'),
              matching: find.text('$first → $second'),
            )
            .evaluate()
            .isEmpty) {
          await tap(keyed('flip'));
        }
        await tap(keyed('cell-$a'));
        await tap(keyed('cell-$b'));
      }

      expect(find.text('All lines are correct'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Other modes'), findsOneWidget);
    },
  );
}
