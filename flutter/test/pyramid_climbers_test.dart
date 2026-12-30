import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pyramid_climbers/deals.dart';
import 'package:psygames_flutter/games/pyramid_climbers/model.dart';
import 'package:psygames_flutter/games/pyramid_climbers/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const climberSolutions = <List<List<int>>>[
  [
    [6, 3, 1],
    [7, 4],
    [8],
    [9, 5, 2, 0],
  ],
  [
    [6, 3, 1, 0],
    [7, 4, 2],
    [8],
    [9, 5],
  ],
  [
    [10],
    [11, 6, 3, 1, 0],
    [12, 7],
    [13, 8, 4, 2],
    [14, 9, 5],
  ],
  [
    [10],
    [11, 6, 3, 1],
    [12, 7, 4],
    [13, 8, 5, 2, 0],
    [14, 9],
  ],
  [
    [10],
    [11, 6, 3],
    [12, 7, 4, 1, 0],
    [13, 8, 5, 2],
    [14, 9],
  ],
  [
    [15],
    [16, 10, 6, 3, 1, 0],
    [17, 11, 7, 4],
    [18, 12, 8, 5, 2],
    [19, 13, 9],
    [20, 14],
  ],
  [
    [15, 10, 6],
    [16, 11, 7, 3, 1, 0],
    [17],
    [18, 12, 8, 4, 2],
    [19, 13, 9, 5],
    [20, 14],
  ],
  [
    [15],
    [16, 10, 6],
    [17, 11, 7, 3, 1],
    [18, 12, 8, 4, 2, 0],
    [19, 13, 9, 5],
    [20, 14],
  ],
  [
    [21],
    [22, 15, 10, 6, 3],
    [23, 16, 11, 7],
    [24, 17, 12, 8, 4, 1, 0],
    [25, 18],
    [26, 19, 13, 9, 5, 2],
    [27, 20, 14],
  ],
  [
    [21, 15, 10, 6],
    [22, 16, 11, 7, 3],
    [23, 17, 12],
    [24, 18],
    [25, 19, 13, 8, 4, 1, 0],
    [26],
    [27, 20, 14, 9, 5, 2],
  ],
];

void main() {
  test('projection is complete, and all boards require a full cover', () {
    expect(pyramidClimbersCourse, hasLength(10));
    for (final (i, deal) in pyramidClimbersCourse.indexed) {
      expect(deal.rows, [...deal.sideLetters, ...deal.baseLetters]);
      final paths = deal.start();
      for (final (climber, solution) in climberSolutions[i].indexed) {
        for (final to in solution.skip(1)) {
          expect(deal.legalExtension(paths, climber, to), isTrue);
          paths[climber].add(to);
        }
      }
      expect(deal.solved(paths), isTrue);
      paths.firstWhere((p) => p.length > 1).removeLast();
      expect(deal.solved(paths), isFalse);
    }
  });

  test(
    'both directions, letter repeats and occupied destinations are checked',
    () {
      final deal = ClimbersDeal(
        sideLetters: const ['A'],
        baseLetters: const ['AB', 'BCA'],
      );
      final paths = deal.start();
      expect(deal.legalExtension(paths, 0, 1), isTrue);
      paths[0].add(1);
      expect(
        deal.legalExtension(paths, 0, 0),
        isFalse,
        reason: 'A would repeat',
      );
      expect(deal.legalExtension(paths, 0, 2), isFalse, reason: 'sideways');
      expect(deal.legalExtension(paths, 1, 1), isFalse, reason: 'occupied');
      expect(
        deal.canRestore([
          [3, 1, 0],
          [4, 2],
          [5],
        ]),
        isFalse,
      );
    },
  );

  testWidgets('level ten in a trail counts once and keeps the personal paths', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(GamePreset.clear);
    addTearDown(() => LevelLadder.onOutcome = null);
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    final resume = ResumeStore(state, pyramidClimbersGameId, 1);
    await store.writeStars(pyramidClimbersGameId, {1: 2});
    await resume.save({
      'level': 1,
      'paths': [
        [6, 3],
        [7],
        [8],
        [9],
      ],
    });
    final draft = resume.peek();
    final outcomes = <bool>[];
    LevelLadder.onOutcome = (won, lesson) => outcomes.add(won && !lesson);
    GamePreset.set({'lvl': '10', 'ladderGame': 'search'});
    await t.pumpWidget(
      MaterialApp(home: HybridApp.native[pyramidClimbersRoute]!(state)),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('game-start')), findsNothing);
    for (final path in climberSolutions.last.where((path) => path.length > 1)) {
      for (final cell in path) {
        final target = find
            .byKey(ValueKey('pyramid-climber-cell-$cell'))
            .hitTestable();
        expect(target, findsOneWidget);
        await t.tap(target);
        await t.pump();
      }
    }
    await t.pumpAndSettle();
    expect(outcomes, [true]);
    expect(await store.readStars(pyramidClimbersGameId), {1: 2});
    expect(resume.peek(), draft);
  });
}
