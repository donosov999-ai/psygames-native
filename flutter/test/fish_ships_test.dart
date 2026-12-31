import 'package:flutter/material.dart';
import 'package:psygames_flutter/games/fish_ships/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/fish_ships/deals.dart';
import 'package:psygames_flutter/games/fish_ships/model.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';

const fishAssembly = <FleetCell>[
  (row: 0, column: 0),
  (row: 0, column: 6),
  (row: 6, column: 0),
  (row: 6, column: 6),
];

const fishHulls = <List<List<(int, int)>>>[
  [
    [(0, 0), (0, 3), (0, 4), (1, 0), (2, 0), (4, 1), (4, 2), (4, 3), (4, 4)],
    [(0, 0), (0, 2), (0, 3), (0, 4), (0, 5), (1, 0), (2, 0), (4, 3), (4, 4)],
    [(1, 0), (1, 1), (1, 2), (1, 3), (3, 0), (3, 1), (3, 2), (3, 4), (4, 4)],
    [(1, 0), (1, 1), (1, 2), (1, 4), (2, 4), (4, 1), (4, 2), (4, 3), (4, 4)],
  ],
  [
    [(0, 3), (1, 3), (2, 0), (2, 3), (3, 0), (3, 3), (3, 5), (4, 0), (4, 5)],
    [(1, 1), (1, 3), (1, 4), (1, 5), (2, 1), (3, 1), (4, 1), (4, 3), (4, 4)],
    [(1, 1), (1, 2), (3, 0), (3, 1), (3, 2), (3, 3), (5, 1), (5, 2), (5, 3)],
    [(0, 3), (1, 3), (1, 5), (2, 0), (2, 3), (2, 5), (3, 0), (3, 5), (4, 5)],
  ],
  [
    [(0, 3), (1, 1), (1, 3), (1, 5), (2, 1), (2, 3), (2, 5), (3, 1), (3, 3)],
    [(1, 1), (1, 2), (1, 3), (1, 4), (3, 1), (4, 1), (4, 3), (4, 4), (4, 5)],
    [(0, 0), (1, 0), (2, 0), (2, 3), (2, 4), (4, 1), (4, 2), (4, 3), (4, 4)],
    [(0, 2), (0, 3), (2, 1), (2, 4), (3, 1), (3, 4), (4, 1), (4, 4), (5, 1)],
  ],
  [
    [(0, 1), (0, 2), (0, 3), (2, 1), (2, 2), (4, 1), (4, 2), (4, 3), (4, 4)],
    [(0, 1), (0, 2), (0, 3), (3, 0), (3, 1), (3, 2), (3, 3), (5, 4), (5, 5)],
    [(1, 1), (1, 2), (1, 3), (1, 4), (4, 0), (4, 3), (4, 4), (4, 5), (5, 0)],
    [(1, 4), (1, 5), (2, 1), (3, 1), (3, 4), (4, 1), (4, 4), (5, 1), (5, 4)],
  ],
  [
    [(0, 1), (0, 2), (0, 3), (2, 2), (2, 3), (2, 4), (2, 5), (4, 2), (4, 3)],
    [(2, 1), (2, 5), (3, 1), (3, 3), (3, 5), (4, 3), (4, 5), (5, 3), (5, 5)],
    [(0, 1), (0, 2), (2, 1), (2, 3), (3, 1), (3, 3), (4, 1), (4, 3), (5, 3)],
    [(2, 1), (2, 3), (2, 5), (3, 1), (3, 3), (3, 5), (4, 1), (4, 3), (5, 1)],
  ],
  [
    [(1, 1), (1, 2), (1, 3), (1, 4), (3, 1), (3, 3), (4, 1), (4, 3), (5, 1)],
    [(0, 2), (0, 3), (0, 5), (1, 5), (2, 3), (2, 5), (3, 3), (4, 3), (5, 3)],
    [(1, 4), (1, 5), (2, 0), (3, 0), (3, 4), (4, 0), (4, 4), (5, 0), (5, 4)],
    [(1, 5), (2, 1), (2, 2), (2, 3), (2, 5), (4, 1), (4, 2), (4, 3), (4, 4)],
  ],
  [
    [(0, 0), (0, 1), (0, 2), (1, 4), (1, 5), (3, 0), (3, 1), (3, 2), (3, 3)],
    [(1, 1), (1, 3), (1, 4), (1, 5), (2, 1), (3, 1), (4, 1), (5, 4), (5, 5)],
    [(0, 0), (0, 3), (1, 0), (1, 3), (2, 3), (3, 3), (5, 2), (5, 3), (5, 4)],
    [(1, 0), (2, 0), (2, 2), (2, 3), (2, 4), (2, 5), (4, 1), (4, 2), (4, 3)],
  ],
  [
    [(0, 2), (0, 3), (0, 4), (2, 1), (2, 2), (2, 3), (2, 4), (4, 3), (4, 4)],
    [(0, 1), (1, 1), (1, 3), (1, 4), (1, 5), (3, 1), (3, 2), (3, 3), (3, 4)],
    [(0, 0), (1, 0), (1, 3), (2, 0), (2, 3), (3, 0), (5, 1), (5, 2), (5, 3)],
    [(2, 3), (3, 3), (3, 5), (4, 1), (4, 3), (4, 5), (5, 1), (5, 3), (5, 5)],
  ],
  [
    [(0, 3), (0, 4), (2, 2), (2, 3), (2, 4), (2, 5), (4, 1), (4, 2), (4, 3)],
    [(0, 4), (0, 5), (1, 2), (2, 2), (2, 5), (3, 2), (3, 5), (4, 2), (4, 5)],
    [(0, 1), (1, 1), (1, 3), (1, 4), (1, 5), (2, 1), (3, 1), (3, 3), (4, 3)],
    [(1, 2), (1, 4), (1, 5), (2, 2), (3, 2), (3, 5), (4, 2), (4, 5), (5, 5)],
  ],
  [
    [(1, 0), (1, 1), (1, 2), (3, 0), (3, 2), (3, 3), (3, 4), (3, 5), (4, 0)],
    [(2, 1), (2, 2), (2, 3), (2, 4), (4, 1), (4, 2), (4, 3), (4, 5), (5, 5)],
    [(0, 2), (0, 4), (1, 2), (1, 4), (2, 2), (4, 0), (4, 1), (4, 2), (4, 3)],
    [(1, 2), (1, 3), (1, 4), (1, 5), (4, 0), (4, 2), (4, 3), (4, 4), (5, 0)],
  ],
];

const fishLines = <List<List<(int, int, int)>>>[
  [
    [(0, 5, 0), (2, 0, 0)],
    [(1, 5, 4), (3, 0, 4)],
    [(2, 0, 4), (0, 5, 4)],
    [(2, 2, 5), (3, 2, 0)],
    [(3, 0, 1), (1, 5, 1)],
    [(3, 4, 0), (2, 4, 5)],
    [(0, 3, 5), (1, 3, 0)],
    [(1, 4, 0), (0, 4, 5)],
  ],
  [
    [(2, 4, 5), (3, 4, 0)],
    [(3, 1, 0), (2, 1, 5)],
    [(0, 1, 5), (1, 1, 0)],
    [(0, 5, 2), (2, 0, 2)],
    [(1, 2, 0), (0, 2, 5)],
    [(1, 5, 5), (3, 0, 5)],
    [(2, 0, 3), (0, 5, 3)],
    [(3, 0, 4), (1, 5, 4)],
  ],
  [
    [(0, 5, 1), (2, 0, 1)],
    [(1, 5, 1), (3, 0, 1)],
    [(2, 0, 4), (0, 5, 4)],
    [(2, 4, 5), (3, 4, 0)],
    [(3, 0, 4), (1, 5, 4)],
    [(3, 2, 0), (2, 2, 5)],
    [(3, 0, 5), (3, 1, 5), (3, 2, 5)],
    [(0, 3, 5), (1, 3, 0)],
    [(1, 4, 0), (0, 4, 5)],
  ],
  [
    [(0, 0, 5), (1, 0, 0)],
    [(1, 2, 0), (0, 2, 5)],
    [(2, 5, 5), (3, 5, 0)],
    [(3, 1, 0), (2, 1, 5)],
    [(0, 5, 2), (2, 0, 2)],
    [(1, 5, 2), (3, 0, 2)],
    [(1, 4, 2), (1, 4, 1), (1, 4, 0)],
    [(2, 0, 3), (0, 5, 3)],
    [(3, 0, 1), (1, 5, 1)],
  ],
  [
    [(0, 5, 3), (2, 0, 3)],
    [(2, 0, 0), (0, 5, 0)],
    [(2, 4, 5), (3, 4, 0)],
    [(3, 2, 0), (2, 2, 5)],
    [(3, 4, 4), (3, 3, 4), (3, 2, 4)],
    [(0, 3, 5), (1, 3, 0)],
    [(1, 4, 0), (0, 4, 5)],
    [(1, 5, 2), (3, 0, 2)],
    [(3, 0, 1), (1, 5, 1)],
  ],
  [
    [(0, 1, 5), (1, 1, 0)],
    [(1, 3, 0), (0, 3, 5)],
    [(1, 5, 5), (3, 0, 5)],
    [(3, 0, 4), (3, 0, 3), (3, 0, 2)],
    [(0, 5, 3), (2, 0, 3)],
    [(2, 0, 2), (0, 5, 2)],
    [(2, 5, 5), (3, 5, 0)],
    [(3, 0, 1), (1, 5, 1)],
    [(3, 4, 0), (2, 4, 5)],
  ],
  [
    [(0, 4, 5), (1, 4, 0)],
    [(1, 2, 0), (0, 2, 5)],
    [(2, 3, 5), (3, 3, 0)],
    [(2, 4, 1), (2, 4, 2), (2, 4, 3)],
    [(3, 5, 0), (2, 5, 5)],
    [(0, 5, 1), (2, 0, 1)],
    [(1, 5, 3), (3, 0, 3)],
    [(1, 4, 3), (1, 4, 4), (1, 4, 5)],
    [(2, 0, 2), (0, 5, 2)],
    [(3, 0, 2), (1, 5, 2)],
  ],
  [
    [(0, 2, 5), (1, 2, 0)],
    [(0, 5, 1), (2, 0, 1)],
    [(1, 0, 0), (0, 0, 5)],
    [(1, 5, 4), (3, 0, 4)],
    [(1, 0, 2), (1, 0, 3), (1, 0, 4)],
    [(2, 0, 4), (0, 5, 4)],
    [(2, 4, 5), (3, 4, 0)],
    [(2, 3, 1), (2, 3, 2), (2, 3, 3)],
    [(3, 0, 2), (1, 5, 2)],
    [(3, 2, 0), (2, 2, 5)],
  ],
  [
    [(0, 3, 5), (1, 3, 0)],
    [(1, 0, 0), (0, 0, 5)],
    [(1, 5, 3), (3, 0, 3)],
    [(1, 1, 5), (1, 1, 4), (1, 1, 3)],
    [(2, 2, 5), (3, 2, 0)],
    [(2, 5, 5), (2, 5, 4), (2, 5, 3)],
    [(3, 0, 5), (1, 5, 5)],
    [(3, 4, 0), (2, 4, 5)],
    [(0, 5, 4), (2, 0, 4)],
    [(2, 0, 3), (0, 5, 3)],
  ],
  [
    [(0, 5, 3), (2, 0, 3)],
    [(1, 0, 1), (1, 0, 2), (1, 0, 3)],
    [(2, 0, 0), (0, 5, 0)],
    [(3, 3, 3), (3, 3, 4), (3, 3, 5)],
    [(0, 0, 5), (1, 0, 0)],
    [(1, 1, 0), (0, 1, 5)],
    [(1, 5, 1), (3, 0, 1)],
    [(2, 3, 5), (3, 3, 0)],
    [(3, 0, 2), (1, 5, 2)],
    [(3, 2, 0), (2, 2, 5)],
  ],
];

Set<FishCell> hullsAt(int level) => {
  for (final (part, cells) in fishHulls[level].indexed)
    for (final (r, c) in cells) (part: part, cell: (row: r, column: c)),
};

List<List<FishCell>> linesAt(int level) => [
  for (final path in fishLines[level])
    [for (final (part, r, c) in path) (part: part, cell: (row: r, column: c))],
];

Future<void> pressFish(WidgetTester t, String suffix) async {
  final target = find.byKey(ValueKey('fish-ships-$suffix')).hitTestable();
  expect(target, findsOneWidget, reason: suffix);
  await t.tap(target);
  await t.pump();
}

String fishTarget(FishCell c) =>
    'cell-${c.part}-${c.cell.row}-${c.cell.column}';

Future<void> finishAssembly(WidgetTester t, {bool resumed = false}) async {
  await pressFish(t, 'part-1');
  if (!resumed) await pressFish(t, 'move-3');
  await pressFish(t, 'move-3');
  await pressFish(t, 'part-2');
  await pressFish(t, 'move-0');
  await pressFish(t, 'move-0');
  await pressFish(t, 'part-3');
  await pressFish(t, 'move-0');
  await pressFish(t, 'move-0');
  await pressFish(t, 'move-3');
  await pressFish(t, 'move-3');
}

Future<void> completeFishRound(WidgetTester t, int level) async {
  await pressFish(t, 'mode-fleets');
  for (var i = 0; i < 4; i++) {
    await pressFish(t, 'part-$i');
    for (final c in hullsAt(level).where((c) => c.part == i)) {
      await pressFish(t, fishTarget(c));
    }
  }
  await pressFish(t, 'mode-lines');
  for (final line in linesAt(level)) {
    for (final c in line) {
      await pressFish(t, fishTarget(c));
    }
  }
}

void main() {
  test(
    'all ten fixtures require four assembled fleets and reciprocal seam lines',
    () {
      expect(fishShipsCourse, hasLength(10));
      for (final (level, puzzle) in fishShipsCourse.indexed) {
        final hulls = hullsAt(level);
        final lines = linesAt(level);
        expect(puzzle.seams(fishAssembly), {(0, 1), (0, 2), (1, 3), (2, 3)});
        expect(
          puzzle.solved(origins: fishAssembly, hulls: hulls, lines: lines),
          isTrue,
        );
        expect(
          puzzle.solved(
            origins: fishAssembly,
            hulls: hulls,
            lines: lines.skip(1).toList(),
          ),
          isFalse,
        );
        expect(
          puzzle.solved(
            origins: fishAssembly,
            hulls: {...hulls}..remove(hulls.first),
            lines: lines,
          ),
          isFalse,
        );
        final overlap = [...fishAssembly]..[2] = fishAssembly[1];
        expect(
          puzzle.solved(origins: overlap, hulls: hulls, lines: lines),
          isFalse,
        );
      }
    },
  );
  test('line validation rejects short, non-adjacent and overlapping paths', () {
    final deal = fishShipsCourse.last;
    final hulls = hullsAt(9);
    final paths = linesAt(9);
    final long = paths.firstWhere((path) => path.length == 3);
    expect(deal.canLayLine(long, fishAssembly, hulls, complete: true), isTrue);
    expect(
      deal.canLayLine(
        [long.first, long.last],
        fishAssembly,
        hulls,
        complete: true,
      ),
      isFalse,
    );
    expect(
      deal.canLayLine(long, fishAssembly, {...hulls, long[1]}, complete: true),
      isFalse,
    );
    final duplicate = [...paths]..[1] = paths.first;
    expect(
      deal.solved(origins: fishAssembly, hulls: hulls, lines: duplicate),
      isFalse,
    );
  });

  testWidgets(
    'authored level ten advances the trail once and keeps personal saves',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(GamePreset.clear);
      addTearDown(() => LevelLadder.onOutcome = null);
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      final resume = ResumeStore(state, fishShipsGameId, 1);
      await store.writeStars(fishShipsGameId, {1: 2});
      await resume.save({'level': 1, 'keep': true});
      final draft = resume.peek();
      final outcomes = <bool>[];
      LevelLadder.onOutcome = (won, lesson) => outcomes.add(won && !lesson);
      GamePreset.set({'lvl': '10', 'ladderGame': 'search'});
      await t.pumpWidget(
        MaterialApp(home: HybridApp.native[fishShipsRoute]!(state)),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('game-start')), findsNothing);

      await finishAssembly(t);
      await completeFishRound(t, 9);
      await t.pumpAndSettle();
      expect(outcomes, [true]);
      expect(await store.readStars(fishShipsGameId), {1: 2});
      expect(resume.peek(), draft);
    },
  );
}
