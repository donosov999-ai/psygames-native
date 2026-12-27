import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:psygames_flutter/games/card_layout/model.dart';
import 'package:psygames_flutter/games/card_layout/course.dart';
import 'package:psygames_flutter/games/card_layout/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';

void main() {
  test('117 short deck distinguishes all nine hands', () {
    bool matches(LayoutHand hand, List<int> ranks, List<int> suits) =>
        CardLayoutBoard.matchesHand(hand, [
          for (final (i, rank) in ranks.indexed) (rank: rank, suit: suits[i]),
        ], shortDeck: true);

    expect(
      matches(LayoutHand.four, [11, 11, 11, 11, 8], [1, 2, 3, 4, 2]),
      isTrue,
    );
    expect(
      matches(LayoutHand.four, [14, 14, 14, 14, 8], [1, 2, 3, 4, 2]),
      isFalse,
    );
    expect(
      matches(LayoutHand.aces, [14, 14, 14, 14, 8], [1, 2, 3, 4, 2]),
      isTrue,
    );
    expect(
      matches(LayoutHand.aces, [11, 11, 11, 11, 8], [1, 2, 3, 4, 2]),
      isFalse,
    );
    expect(matches(LayoutHand.pair, [6, 6, 8, 9, 10], [1, 2, 3, 4, 2]), isTrue);
    expect(
      matches(LayoutHand.pair, [6, 6, 8, 8, 10], [1, 2, 3, 4, 2]),
      isFalse,
    );
    expect(
      matches(LayoutHand.three, [6, 6, 6, 9, 10], [1, 2, 3, 4, 2]),
      isTrue,
    );
    expect(
      matches(LayoutHand.three, [6, 6, 6, 9, 9], [1, 2, 3, 4, 2]),
      isFalse,
    );
    expect(
      matches(LayoutHand.fullHouse, [6, 6, 6, 9, 9], [1, 2, 3, 4, 2]),
      isTrue,
    );
    expect(
      matches(LayoutHand.fullHouse, [6, 6, 6, 9, 10], [1, 2, 3, 4, 2]),
      isFalse,
    );
    expect(
      matches(LayoutHand.straight, [14, 6, 7, 8, 9], [1, 2, 3, 4, 2]),
      isTrue,
    );
    expect(
      matches(LayoutHand.straight, [14, 2, 3, 4, 5], [1, 2, 3, 4, 2]),
      isFalse,
    );
    expect(
      matches(LayoutHand.flush, [6, 8, 10, 12, 14], [1, 1, 1, 1, 1]),
      isTrue,
    );
    expect(
      matches(LayoutHand.flush, [6, 7, 8, 9, 10], [1, 2, 3, 4, 2]),
      isFalse,
    );
    expect(
      matches(LayoutHand.straightFlush, [14, 6, 7, 8, 9], [1, 1, 1, 1, 1]),
      isTrue,
    );
    expect(
      matches(LayoutHand.straightFlush, [6, 8, 10, 12, 14], [1, 1, 1, 1, 1]),
      isFalse,
    );
    expect(
      matches(LayoutHand.straightFlush, [14, 6, 7, 8, 9], [1, 2, 3, 4, 2]),
      isFalse,
    );
    expect(
      matches(LayoutHand.royalFlush, [10, 11, 12, 13, 14], [1, 1, 1, 1, 1]),
      isTrue,
    );
    expect(
      matches(LayoutHand.royalFlush, [9, 10, 11, 12, 13], [1, 1, 1, 1, 1]),
      isFalse,
    );
  });

  test(
    '117 full table requires 35 distinct placements and both crossing hands',
    () {
      final level = cardLayoutCourse[CardLayoutMode.poker]!.last;
      final puzzle = level.puzzle;
      expect(puzzle.deck, hasLength(36));
      expect(puzzle.deck.toSet(), hasLength(36));
      expect(puzzle.deck.map((card) => card.rank).toSet(), {
        for (var rank = 6; rank <= 14; rank++) rank,
      });
      var board = CardLayoutBoard(puzzle);
      for (final move in level.solution.entries) {
        board = board.put(move.key, move.value)!;
      }
      expect(board.placed, hasLength(35));
      expect(puzzle.deck.length - board.placed.values.toSet().length, 1);
      expect(board.solved, isTrue);
      expect(board.remove(0).solved, isFalse);
      expect(board.put(1, board.placed[0]!), isNull);

      // Swapping two unpinned jacks preserves the four and every other row,
      // but breaks both crossing suit combinations.
      final swap = {...board.placed, 0: board.placed[1]!, 1: board.placed[0]!};
      final invalid = CardLayoutBoard(puzzle, swap);
      expect(invalid.solved, isFalse);
    },
  );

  test('the original Patience I board satisfies visibility and counts', () {
    var board = CardLayoutBoard(
      CardLayoutPuzzle.forMode(CardLayoutMode.patience),
    );
    for (final cell in board.puzzle.open) {
      final row = cell ~/ 5;
      final column = cell % 5;
      final rankOffset = (column - row) % 5 - 1;
      board = board.put(cell, row * 4 + rankOffset)!;
    }
    expect(board.solved, isTrue);
    expect(board.remove(1).solved, isFalse);
    expect(board.put(0, 0), isNull);
    final swap = {...board.placed, 1: board.placed[2]!, 2: board.placed[1]!};
    expect(CardLayoutBoard(board.puzzle, swap).solved, isFalse);
  });

  test('109 rejects diagonal neighbors that share a suit or differ by less than three', () {
    final start = CardLayoutBoard(
      const CardLayoutPuzzle(
        CardLayoutMode.neighbors,
        2,
        2,
        [
          (rank: 2, suit: 1),
          (rank: 5, suit: 2),
          (rank: 4, suit: 2),
          (rank: 9, suit: 1),
        ],
        {0, 3},
        rowRanks: [
          [2],
          [4, 5, 9],
        ],
        columnSuits: [
          [1],
          [1, 2],
        ],
      ),
    ).put(0, 0)!;
    expect(start.put(3, 1)!.solved, isTrue);
    expect(start.put(3, 2)!.solved, isFalse);
    expect(start.put(3, 3)!.solved, isFalse);
  });

  test('poker rows check the hand and spare card independently', () {
    final start = CardLayoutBoard(
      CardLayoutPuzzle.forMode(CardLayoutMode.poker),
    );
    final first = start
        .put(0, 0)!
        .put(1, 1)!
        .put(5, 2)!
        .put(6, 3)!
        .put(7, 4)!
        .put(8, 5)!;
    expect(first.put(9, 6)!.solved, isTrue);
    expect(first.put(9, 7)!.solved, isFalse);
    expect(first.put(9, 1), isNull);
  });

  setUpAll(() async => L.load('ru'));

  test('both native routes are registered in the sorting hub', () async {
    final hubs = await rootBundle.loadString('assets/hubs.json');
    expect(hubs, contains('"/games/pentomino"'));
    expect(hubs, contains('"/games/card-layout"'));
    expect(HybridApp.native, contains('/games/pentomino'));
    expect(HybridApp.native, contains('/games/card-layout'));
    expect(HybridApp.native, contains('/games/card-solitaire'));
  });

  testWidgets('a real card can be placed and undone', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: CardLayoutScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sorting-ranked-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('layout-deck-0')));
    await tester.pump();
    final cell = find.byKey(const ValueKey('layout-cell-1'));
    await tester.tap(cell);
    await tester.pump();
    expect(find.descendant(of: cell, matching: find.text('J')), findsOneWidget);
    final undo = find.byTooltip(L.t('btn_undo'));
    await tester.ensureVisible(undo);
    await tester.pumpAndSettle();
    await tester.tap(undo);
    await tester.pump();
    expect(find.descendant(of: cell, matching: find.text('J')), findsNothing);
  });
}
