import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/invisible_mathrax/deals.dart';
import 'package:psygames_flutter/games/invisible_mathrax/model.dart';
import 'package:psygames_flutter/games/invisible_mathrax/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const mathraxDigits = <List<int>>[
  [1, 3, 4, 2, 4, 2, 1, 3, 2, 4, 3, 1, 3, 1, 2, 4],
  [1, 2, 3, 4, 4, 3, 2, 1, 3, 4, 1, 2, 2, 1, 4, 3],
  [2, 4, 3, 1, 4, 2, 1, 3, 1, 3, 4, 2, 3, 1, 2, 4],
  [4, 2, 3, 1, 3, 1, 4, 2, 1, 3, 2, 4, 2, 4, 1, 3],
  [4, 1, 3, 2, 3, 2, 4, 1, 2, 3, 1, 4, 1, 4, 2, 3],
  [2, 3, 4, 1, 5, 4, 1, 5, 2, 3, 1, 5, 2, 3, 4, 3, 4, 1, 5, 2, 5, 2, 3, 4, 1],
  [2, 4, 1, 3, 5, 4, 1, 5, 2, 3, 5, 3, 2, 1, 4, 3, 2, 4, 5, 1, 1, 5, 3, 4, 2],
  [3, 1, 5, 2, 4, 2, 4, 3, 1, 5, 1, 5, 2, 4, 3, 4, 3, 1, 5, 2, 5, 2, 4, 3, 1],
  [5, 2, 1, 3, 4, 3, 5, 4, 1, 2, 1, 3, 2, 4, 5, 4, 1, 5, 2, 3, 2, 4, 3, 5, 1],
  [3, 1, 4, 2, 5, 1, 4, 2, 5, 3, 5, 3, 1, 4, 2, 4, 2, 5, 3, 1, 2, 5, 3, 1, 4],
];

const mathraxInvisible = <Set<int>>[
  {0, 7, 9, 14},
  {3, 6, 8, 13},
  {2, 5, 8, 15},
  {0, 5, 10, 15},
  {3, 6, 9, 12},
  {2, 8, 11, 15, 24},
  {3, 5, 12, 19, 21},
  {2, 6, 10, 19, 23},
  {3, 6, 12, 15, 24},
  {1, 9, 13, 17, 20},
];

void main() {
  test('invisible pairs and parity use the authored tournament semantics', () {
    const difference = MathraxClue(0, MathraxOperation.difference, 3);
    expect(difference.accepts(5, 3, null, 2), isTrue);
    expect(difference.accepts(5, null, null, 2), isFalse);
    expect(difference.accepts(5, 1, 4, 2), isTrue);
    const parity = MathraxClue(0, MathraxOperation.even);
    expect(parity.accepts(2, null, 4, 2), isTrue);
    expect(parity.accepts(2, 3, 4, null), isFalse);
  });

  test(
    'all boards require both the Latin digits and the invisible positions',
    () {
      expect(invisibleMathraxCourse, hasLength(10));
      for (final (i, board) in invisibleMathraxCourse.indexed) {
        final marks = mathraxInvisible[i];
        final values = mathraxDigits[i];
        expect(board.solved(values, marks), isTrue);
        expect(board.solved(values, {}), isFalse);
        final first = marks.first;
        final fake = List<int>.generate(
          board.size * board.size,
          (i) => i,
        ).firstWhere((i) => !marks.contains(i));
        expect(
          board.solved(
            values,
            {...marks}
              ..remove(first)
              ..add(fake),
          ),
          isFalse,
        );
      }
    },
  );

  testWidgets(
    'exact trail level reports one result and leaves the personal draft',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(GamePreset.clear);
      addTearDown(() => LevelLadder.onOutcome = null);
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      final resume = ResumeStore(state, invisibleMathraxGameId, 1);
      await store.writeStars(invisibleMathraxGameId, {1: 1});
      await resume.save({
        'level': 1,
        'invisible': [0],
      });
      final draft = resume.peek();
      final outcomes = <bool>[];
      LevelLadder.onOutcome = (won, lesson) => outcomes.add(won && !lesson);
      GamePreset.set({'lvl': '10', 'ladderGame': 'counting'});
      await t.pumpWidget(
        MaterialApp(home: HybridApp.native[invisibleMathraxRoute]!(state)),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('game-start')), findsNothing);
      Future<void> press(String suffix) async {
        final target = find
            .byKey(ValueKey('invisible-mathrax-$suffix'))
            .hitTestable();
        expect(target, findsOneWidget);
        await t.tap(target);
        await t.pump();
      }

      final puzzle = invisibleMathraxCourse.last;
      for (final (i, digit) in mathraxDigits.last.indexed) {
        if (puzzle.givens.containsKey(i)) continue;
        await press('cell-$i');
        await press('digit-$digit');
      }
      for (final mark in mathraxInvisible.last) {
        await press('cell-$mark');
        await press('toggle');
      }
      await t.pumpAndSettle();
      expect(outcomes, [true]);
      expect(await store.readStars(invisibleMathraxGameId), {1: 1});
      expect(resume.peek(), draft);
    },
  );
}
