import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/suguru_dice/deals.dart';
import 'package:psygames_flutter/games/suguru_dice/model.dart';
import 'package:psygames_flutter/games/suguru_dice/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const suguruDigits = <List<int>>[
  [4, 0, 0, 0, 5, 6, 2, 1, 3, 0, 4, 0, 1, 5, 6, 2, 0, 0, 0, 3],
  [0, 0, 2, 3, 0, 6, 4, 1, 5, 0, 5, 3, 6, 4, 1, 0, 0, 0, 2, 0],
  [0, 0, 0, 4, 0, 0, 1, 2, 6, 5, 0, 3, 4, 0, 0, 5, 1, 2, 6, 0, 0, 0, 0, 3, 0],
  [0, 1, 3, 0, 0, 0, 0, 5, 6, 2, 0, 2, 4, 0, 0, 0, 6, 3, 1, 0, 4, 5, 0, 0, 0],
  [
    0,
    0,
    0,
    3,
    2,
    0,
    0,
    1,
    2,
    6,
    0,
    5,
    5,
    4,
    0,
    4,
    3,
    1,
    0,
    6,
    5,
    1,
    2,
    0,
    0,
    3,
    0,
    6,
    4,
    0,
  ],
  [
    0,
    0,
    1,
    3,
    0,
    0,
    5,
    4,
    2,
    0,
    4,
    0,
    6,
    1,
    6,
    5,
    1,
    2,
    0,
    5,
    3,
    2,
    0,
    3,
    4,
    6,
    0,
    0,
    0,
    0,
  ],
  [5, 0, 2, 4, 0, 1, 3, 6, 1, 0, 2, 4, 5, 4, 0, 0, 6, 1, 6, 2, 0, 3, 5, 3, 0],
  [
    0,
    0,
    3,
    1,
    4,
    1,
    0,
    2,
    6,
    5,
    0,
    3,
    5,
    0,
    0,
    0,
    3,
    6,
    2,
    6,
    3,
    0,
    5,
    1,
    0,
    4,
    1,
    2,
    6,
    4,
    0,
    0,
    5,
    0,
    4,
    2,
    0,
    0,
    0,
    0,
    0,
    0,
  ],
  [
    0,
    2,
    0,
    0,
    0,
    0,
    0,
    0,
    4,
    0,
    5,
    4,
    1,
    0,
    6,
    5,
    6,
    3,
    2,
    5,
    0,
    3,
    4,
    2,
    0,
    1,
    6,
    0,
    1,
    0,
    1,
    3,
    5,
    2,
    3,
    0,
    0,
    0,
    0,
    6,
    4,
    0,
  ],
  [
    0,
    0,
    3,
    0,
    0,
    0,
    0,
    0,
    0,
    2,
    6,
    5,
    1,
    0,
    5,
    3,
    4,
    1,
    0,
    4,
    0,
    0,
    1,
    0,
    2,
    3,
    5,
    2,
    0,
    4,
    0,
    6,
    4,
    6,
    3,
    0,
    6,
    2,
    1,
    5,
    0,
    0,
  ],
];

const suguruRegions = <List<List<int>>>[
  [
    [0, 4, 5, 6, 7, 8],
    [10, 14, 13, 12, 15, 19],
  ],
  [
    [2, 3, 7, 6, 5, 10],
    [8, 13, 12, 11, 14, 18],
  ],
  [
    [3, 8, 7, 6, 9, 11],
    [12, 17, 16, 15, 18, 23],
  ],
  [
    [1, 2, 7, 8, 9, 12],
    [11, 16, 17, 18, 21, 20],
  ],
  [
    [3, 4, 9, 15, 21, 20],
    [7, 8, 13, 12, 19, 25],
    [11, 17, 16, 22, 28, 27],
  ],
  [
    [2, 3, 8, 7, 6, 12],
    [10, 16, 15, 14, 17, 23],
    [13, 19, 20, 21, 25, 24],
  ],
  [
    [0, 5, 10, 11, 16, 21],
    [2, 3, 7, 6, 12, 17],
    [8, 13, 18, 19, 23, 22],
  ],
  [
    [2, 3, 4, 9, 8, 7],
    [5, 12, 19, 20, 27, 34],
    [11, 18, 17, 25, 26, 32],
    [16, 23, 22, 29, 28, 35],
  ],
  [
    [1, 8, 15, 14, 21, 28],
    [10, 17, 16, 23, 22, 30],
    [11, 12, 19, 26, 33, 34],
    [18, 25, 32, 31, 39, 40],
  ],
  [
    [2, 9, 10, 11, 12, 19],
    [14, 15, 22, 29, 36, 37],
    [16, 17, 24, 25, 26, 31],
    [27, 34, 33, 32, 39, 38],
  ],
];

void main() {
  test('the existing cube folder distinguishes a net from a rectangle', () {
    final puzzle = SuguruDiceDeal(
      width: 3,
      height: 4,
      active: {for (var cell = 0; cell < 12; cell++) cell},
      givens: const {},
    );
    expect(puzzle.fold({0, 1, 2, 3, 4, 5}), isNull);
    final faces = puzzle.fold({1, 3, 4, 5, 7, 10})!;
    final numbers = [0, 1, 0, 3, 2, 4, 0, 6, 0, 0, 5, 0];
    expect(puzzle.formsDie(faces, numbers), isTrue);
    numbers[1] = 2;
    numbers[4] = 1;
    expect(puzzle.formsDie(faces, numbers), isFalse);
  });

  test('all ten authored nets and digits must both be present for victory', () {
    expect(suguruDiceCourse, hasLength(10));
    for (final (i, puzzle) in suguruDiceCourse.indexed) {
      final groups = List.filled(puzzle.cellCount, -1);
      for (final (region, members) in suguruRegions[i].indexed) {
        expect(puzzle.fold(members.toSet()), isNotNull);
        for (final cell in members) {
          groups[cell] = region;
        }
      }
      expect(puzzle.solved(suguruDigits[i], groups), isTrue);
      expect(
        puzzle.solved(suguruDigits[i], [...groups]..[puzzle.active.first] = -1),
        isFalse,
      );
      expect(puzzle.solved(puzzle.opening(), groups), isFalse);
    }
  });

  testWidgets(
    'exact trail level reports one result and preserves the personal nets',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(GamePreset.clear);
      addTearDown(() => LevelLadder.onOutcome = null);
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      final save = ResumeStore(state, suguruDiceGameId, 1);
      await store.writeStars(suguruDiceGameId, {1: 2});
      await save.save({
        'level': 1,
        'pending': [0, 4],
      });
      final draft = save.peek();
      final outcomes = <bool>[];
      LevelLadder.onOutcome = (won, lesson) => outcomes.add(won && !lesson);
      GamePreset.set({'lvl': '10', 'ladderGame': 'counting'});
      await t.pumpWidget(
        MaterialApp(home: HybridApp.native[suguruDiceRoute]!(state)),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('game-start')), findsNothing);

      Future<void> press(String suffix) async {
        final target = find
            .byKey(ValueKey('suguru-dice-$suffix'))
            .hitTestable();
        expect(target, findsOneWidget);
        await t.tap(target);
        await t.pump();
      }

      final puzzle = suguruDiceCourse.last;
      for (final cell in puzzle.active.where(
        (i) => !puzzle.givens.containsKey(i),
      )) {
        await press('cell-$cell');
        await press('digit-${suguruDigits.last[cell]}');
      }
      expect(outcomes, isEmpty);
      await press('outline');
      for (final region in suguruRegions.last) {
        for (final cell in region) {
          await press('cell-$cell');
        }
      }
      await t.pumpAndSettle();
      expect(outcomes, [true]);
      expect(await store.readStars(suguruDiceGameId), {1: 2});
      expect(save.peek(), draft);
    },
  );
}
