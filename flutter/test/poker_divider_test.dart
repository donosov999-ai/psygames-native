import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/poker_divider/deals.dart';
import 'package:psygames_flutter/games/poker_divider/model.dart';
import 'package:psygames_flutter/games/poker_divider/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const pokerDividerSolutions = <List<List<int>>>[
  [
    [0, 1, 5, 6, 10],
    [2, 7, 8, 12, 11],
    [3, 4, 9, 14, 13],
  ],
  [
    [0, 1, 2, 3, 8],
    [4, 9, 14, 13, 12],
    [5, 6, 7, 10, 11],
  ],
  [
    [0, 1, 2, 5, 7],
    [3, 4, 8, 9, 14],
    [6, 11, 10, 12, 13],
  ],
  [
    [0, 1, 5, 10, 11],
    [2, 3, 7, 6, 8],
    [4, 9, 14, 13, 12],
  ],
  [
    [0, 1, 2, 3, 6],
    [4, 9, 8, 7, 14],
    [5, 10, 11, 12, 13],
    [15, 16, 17, 18, 19],
  ],
  [
    [0, 1, 5, 6, 7],
    [2, 3, 4, 8, 9],
    [10, 11, 12, 13, 15],
    [14, 19, 18, 17, 16],
  ],
  [
    [0, 1, 2, 3, 4],
    [5, 6, 7, 10, 12],
    [8, 9, 13, 14, 19],
    [11, 16, 15, 17, 18],
  ],
  [
    [0, 1, 2, 7, 12],
    [3, 4, 8, 9, 13],
    [5, 6, 10, 15, 20],
    [11, 16, 17, 21, 22],
    [14, 19, 18, 23, 24],
  ],
  [
    [0, 1, 2, 6, 11],
    [3, 4, 8, 7, 9],
    [5, 10, 15, 16, 20],
    [12, 13, 17, 22, 21],
    [14, 19, 18, 23, 24],
  ],
  [
    [0, 5, 6, 7, 12],
    [1, 2, 3, 4, 9],
    [8, 13, 18, 17, 16],
    [10, 11, 15, 20, 21],
    [14, 19, 24, 23, 22],
  ],
];

void main() {
  test('highest card hand counts once, including ace at either end', () {
    expect(
      PokerRegionHand.strongest([
        for (final rank in [14, 5, 4, 3, 2]) (rank: rank, suit: 1),
      ]),
      PokerRegionHand.straightFlush,
    );
    expect(
      PokerRegionHand.strongest([
        for (final rank in [10, 11, 12, 13, 14]) (rank: rank, suit: 1),
      ]),
      PokerRegionHand.royalFlush,
    );
    expect(
      PokerRegionHand.strongest([
        for (final rank in [12, 13, 14, 2, 3]) (rank: rank, suit: rank % 3 + 1),
      ]),
      PokerRegionHand.highCard,
    );
    expect(
      PokerRegionHand.strongest([
        for (var suit = 1; suit <= 4; suit++) (rank: 14, suit: suit),
        (rank: 2, suit: 1),
      ]),
      PokerRegionHand.four,
    );
  });

  test('bank enforces orthogonal connectedness and exact hand multiset', () {
    expect(pokerDividerCourse, hasLength(10));
    for (final (i, deal) in pokerDividerCourse.indexed) {
      final ids = List.filled(deal.cards.length, -1);
      for (final (id, group) in pokerDividerSolutions[i].indexed) {
        expect(deal.connected(group.toSet()), isTrue);
        for (final cell in group) {
          ids[cell] = id;
        }
      }
      expect(deal.solved(ids), isTrue);
      expect(deal.solved([...ids]..[0] = -1), isFalse);
      expect(deal.classify({0, 4, 6, 8, 12}), isNull);
    }
    final first = pokerDividerCourse.first;
    final invalid = [for (var i = 0; i < first.cards.length; i++) i ~/ 5];
    for (var row = 0; row < first.height; row++) {
      expect(
        first.classify({for (var x = 0; x < 5; x++) row * 5 + x}),
        isNotNull,
      );
    }
    expect(first.solved(invalid), isFalse);
  });

  testWidgets(
    'exact trail level counts once and preserves personal partition',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(GamePreset.clear);
      addTearDown(() => LevelLadder.onOutcome = null);
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      final resume = ResumeStore(state, pokerDividerGameId, 1);
      await store.writeStars(pokerDividerGameId, {1: 1});
      await resume.save({
        'level': 1,
        'selection': [0, 1],
      });
      final draft = resume.peek();
      final outcomes = <bool>[];
      LevelLadder.onOutcome = (won, lesson) => outcomes.add(won && !lesson);
      GamePreset.set({'lvl': '10', 'ladderGame': 'counting'});
      await t.pumpWidget(
        MaterialApp(home: HybridApp.native[pokerDividerRoute]!(state)),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('game-start')), findsNothing);
      for (final part in pokerDividerSolutions.last) {
        for (final cell in part) {
          final findCell = find
              .byKey(ValueKey('poker-divider-cell-$cell'))
              .hitTestable();
          expect(findCell, findsOneWidget);
          await t.tap(findCell);
          await t.pump();
        }
      }
      await t.pumpAndSettle();
      expect(outcomes, [true]);
      expect(await store.readStars(pokerDividerGameId), {1: 1});
      expect(resume.peek(), draft);
    },
  );
}
