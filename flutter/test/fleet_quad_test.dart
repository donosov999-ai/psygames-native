import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';
import 'package:psygames_flutter/games/logical_fleet/quad_deals.dart';
import 'package:psygames_flutter/games/logical_fleet/quad_fleet.dart';
import 'package:psygames_flutter/games/logical_fleet/quad_screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const firstQuadFleet = [
  [0, 1, 10, 12],
  [1, 2, 10, 12],
  [7, 8, 12, 14],
  [3, 4, 5, 11],
];
const altFirstQuadFleet = [1, 2, 8, 14];
const lastQuadFleet = [
  [0, 5, 7, 18, 23],
  [0, 1, 3, 8, 10],
  [1, 8, 13, 22, 23],
  [0, 5, 15, 17, 22],
];

Map<FleetCell, int> marks(int size, List<int> cells) => {
  for (final index in cells) (row: index ~/ size, column: index % size): 1,
};

void main() {
  test(
    'seam clues use the nearest on either side and require matching ties',
    () {
      expect(
        QuadFleetPuzzle.nearestLength(
          (distance: 3, length: 2),
          (distance: 1, length: 1),
        ),
        1,
      );
      expect(
        QuadFleetPuzzle.nearestLength(
          (distance: 2, length: 2),
          (distance: 2, length: 1),
        ),
        isNull,
      );
      expect(
        QuadFleetPuzzle.nearestLength(
          (distance: 2, length: 2),
          (distance: 2, length: 2),
        ),
        2,
      );
    },
  );

  test('four locally valid fleets can still fail the shared clues', () {
    final board = quadFleetCourse.first;
    final solution = [for (final quad in firstQuadFleet) marks(4, quad)];
    expect(board.won(solution), isTrue);
    solution[1] = marks(4, altFirstQuadFleet);
    expect(board.solvedQuadrant(1, solution[1]), isNotNull);
    expect(board.won(solution), isFalse);
  });

  testWidgets(
    'the exact trail level solves across four quadrants, preserving personal state',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(GamePreset.clear);
      addTearDown(() => LevelLadder.onOutcome = null);
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      await store.writeStars(quadFleetGameId, {1: 2});
      final resume = ResumeStore(state, quadFleetGameId, 1);
      await resume.save({'level': 1, 'keep': true});
      final before = resume.peek();
      final reports = <bool>[];
      LevelLadder.onOutcome = (won, lesson) => reports.add(won && !lesson);
      GamePreset.set({'lvl': '10', 'ladderGame': 'search'});
      await t.pumpWidget(MaterialApp(home: QuadFleetScreen(state: state)));
      await t.pumpAndSettle();

      Future<void> tap(String key) async {
        await t.tap(find.byKey(ValueKey(key)).hitTestable());
        await t.pumpAndSettle();
      }

      for (final (index, cells) in lastQuadFleet.indexed) {
        await tap('quad-fleet-focus-$index');
        for (final cell in cells) {
          await tap('quad-fleet-$index-${cell ~/ 5}-${cell % 5}');
        }
        if (index < 3) expect(reports, isEmpty);
      }

      expect(reports, [true]);
      expect(await store.readStars(quadFleetGameId), {1: 2});
      expect(resume.peek(), before);
    },
  );
}
