import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/domino_sums/loop.dart';
import 'package:psygames_flutter/games/puzzles/domino_sums/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const trainingLoop = [
  (0, 1, 2, 1),
  (2, 3, 1, 1),
  (4, 9, 1, 0),
  (14, 13, 0, 0),
  (12, 11, 0, 2),
  (10, 5, 2, 2),
];

const fullLoop = [
  (157, 158, 6, 6),
  (159, 160, 6, 5),
  (161, 162, 5, 5),
  (163, 164, 5, 4),
  (165, 166, 4, 4),
  (167, 168, 4, 3),
  (155, 142, 3, 3),
  (129, 116, 3, 2),
  (103, 90, 2, 4),
  (77, 64, 4, 1),
  (51, 38, 1, 0),
  (25, 12, 0, 0),
  (11, 10, 0, 4),
  (9, 8, 4, 6),
  (21, 34, 6, 2),
  (47, 60, 2, 2),
  (59, 58, 2, 1),
  (57, 56, 1, 5),
  (43, 30, 5, 0),
  (17, 4, 0, 6),
  (3, 2, 6, 3),
  (1, 0, 3, 5),
  (13, 26, 5, 2),
  (39, 52, 2, 0),
  (65, 78, 0, 3),
  (91, 104, 3, 1),
  (117, 130, 1, 1),
  (143, 156, 1, 6),
];

void place(DominoLoop board, int a, int b, int first, int second) {
  final reverse = first > second;
  expect(
    board.place(
      a,
      b,
      reverse ? (first: second, second: first) : (first: first, second: second),
      reverse: reverse,
    ),
    isTrue,
  );
}

void main() {
  test(
    'constructive witnesses satisfy matching ends, geometry and both targets',
    () {
      for (final (index, witness) in [trainingLoop, fullLoop].indexed) {
        final board = DominoLoop.levels()[index];
        for (final (a, b, p, q) in witness) {
          place(board, a, b, p, q);
        }
        expect(board.stockPlaced, isTrue);
        expect(board.validLoop, isTrue);
        expect(board.score, board.target);
        expect(board.solved, isTrue);
      }
    },
  );

  test('a valid complete loop below the maximum gives no victory', () {
    final board = DominoLoop.levels().first;
    int transpose(int cell) => cell % 5 * 5 + cell ~/ 5;
    for (final (a, b, p, q) in trainingLoop) {
      place(board, transpose(a), transpose(b), p, q);
    }
    expect(board.validLoop, isTrue);
    expect(board.score, lessThan(board.target));
    expect(board.solved, isFalse);
  });

  test(
    'reversing one domino breaks matching even at a sufficient numeric score',
    () {
      final board = DominoLoop.levels().first;
      for (final (a, b, p, q) in trainingLoop) {
        place(board, a, b, p, q);
      }
      board.remove(4);
      place(board, 4, 9, 0, 1);
      expect(board.stockPlaced, isTrue);
      expect(board.validLoop, isFalse);
      expect(board.solved, isFalse);
    },
  );

  test(
    'a closed loop with correct joins can still touch itself diagonally',
    () {
      final board = DominoLoop(size: 7, largestPip: 2, target: BigInt.zero);
      for (final (a, b, p, q) in [
        (0, 1, 2, 1),
        (2, 9, 1, 1),
        (10, 17, 1, 0),
        (24, 23, 0, 0),
        (22, 15, 0, 2),
        (14, 7, 2, 2),
      ]) {
        place(board, a, b, p, q);
      }
      expect(board.stockPlaced, isTrue);
      expect(board.validLoop, isFalse);
    },
  );

  testWidgets('choose the loop, complete training and inspect the full stock', (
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
    await tester.tap(find.text('Optimum dominoes'));
    await tester.pumpAndSettle();
    // Кнопка ведёт на общий вход режима, партию начинает «Начать».
    await tester.tap(find.byKey(const Key('game-start-face')).hitTestable());
    await tester.pumpAndSettle();

    Finder keyed(String id) => find.byKey(ValueKey('domino-loop-$id'));

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    for (final (a, b, first, second) in trainingLoop) {
      final values = [first, second]..sort();
      await tap(keyed('tile-${values.first}-${values.last}'));
      if (first > second) await tap(keyed('flip'));
      await tap(keyed('cell-$a'));
      await tap(keyed('cell-$b'));
    }
    final store = SharedLevelStore(await SharedState.open());
    expect(await store.readStars('domino_loop'), {1: 3});
    await tap(find.byKey(const Key('level-result-next')));
    expect(keyed('tile-6-6'), findsOneWidget);
    expect(find.text('Sum: 0  ·  Target: 6666555713388'), findsOneWidget);
    // Уровень выбирают на входе: пройденный остаётся со звёздами и открыт для повтора.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other modes').hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Optimum dominoes'));
    await tester.pumpAndSettle();
    await tap(find.byKey(const Key('level-node-1')));
    await tester.tap(find.byKey(const Key('game-start-face')).hitTestable());
    await tester.pumpAndSettle();
    expect(await store.readStars('domino_loop'), {1: 3});
    expect(keyed('tile-6-6'), findsNothing);
  });
}
