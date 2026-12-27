import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/bank.dart';
import 'package:psygames_flutter/games/diogen/game.dart';
import 'package:psygames_flutter/games/diogen/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:psygames_flutter/games/diogen/rolling_maze_levels.dart';
import 'package:psygames_flutter/games/diogen/spatial_fields.dart';
import 'package:psygames_flutter/games/spatial_lamps/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';

const walls = [
  {0, 6, 12, 29, 35},
  {0, 1, 2, 3, 23},
  {0, 22, 23, 28, 29},
  {0, 1, 2, 3, 4},
  {0, 1, 2, 6, 8},
  {0, 1, 23, 29, 35},
  {30, 31, 32, 33, 34},
  {3, 4, 5, 11, 30},
  {3, 4, 5, 11, 30},
  {5, 18, 24, 30, 31},
];

LampPuzzle prepareLamps(List<int> wiring) => LampPuzzle(wiring)
  ..toggle(0)
  ..toggle(1)
  ..waitMinute()
  ..waitMinute()
  ..toggle(1)
  ..toggle(2)
  ..waitMinute()
  ..inspect();

void main() {
  test(
    'all ten maze witnesses prolong the shortest route to the exact pose',
    () {
      expect(rollingMazeLevels, hasLength(10));
      expect(rollingMazeLevels.first.maze, same(rollingMaze));
      expect(rollingMazeLevels.first.target, mazeTarget);
      for (final (i, level) in rollingMazeLevels.indexed) {
        final maze = level.maze;
        final witness = maze.shortestPath(walls[i])!;
        expect(walls[i].length, 5);
        expect(witness.length - 1, level.target, reason: 'level ${i + 1}');
        expect(witness.last.toSet(), maze.finish.toSet());
        expect(maze.shortestPath({})!.length - 1, lessThan(level.target));
        expect(maze.shortestPath({maze.blockedCells.first}), isNull);
      }
      expect(
        rollingMazeLevels[8].maze.finish.any((cube) => cube.z > 0),
        isTrue,
      );
    },
  );

  test('one experiment solves all 24 wirings, and inspection stays final', () {
    const ids = [0, 1, 2, 3];
    var count = 0;
    for (final a in ids) {
      for (final b in ids.where((i) => i != a)) {
        for (final c in ids.where((i) => i != a && i != b)) {
          final d = ids.singleWhere((i) => i != a && i != b && i != c);
          final puzzle = prepareLamps([a, b, c, d]);
          expect(puzzle.canIdentify, isTrue);
          expect(puzzle.matches({0: a, 1: b, 2: c, 3: d}), isTrue);
          expect(puzzle.matches({0: b, 1: a, 2: c, 3: d}), isFalse);
          final observed = puzzle.observed;
          puzzle.toggle(0);
          puzzle.waitMinute();
          puzzle.inspect();
          expect(puzzle.observed, same(observed));
          count++;
        }
      }
    }
    expect(count, 24);
    expect((LampPuzzle(ids)..inspect()).canIdentify, isFalse);
  });

  for (final level in [5, 10]) {
    testWidgets('transit level $level opens and wins without personal stars', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      GamePreset.set({'ladderGame': 'spatial_trail', 'lvl': '$level'});
      addTearDown(GamePreset.clear);
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      await tester.pumpWidget(
        MaterialApp(
          home: DiogenScreen(state: state, game: DiogenGame.rollingMaze),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<DiogenMazeField>(find.byType(DiogenMazeField)).maze,
        same(rollingMazeLevels[level - 1].maze),
      );
      for (final cell in walls[level - 1]) {
        await tester.tap(find.byKey(ValueKey('diogen-cell-$cell')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('diogen-check')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('diogen-check')), findsNothing);
      expect(await store.readStars('rolling_maze'), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('312 px / RTL / 1.4x / $brightness keeps both fields usable', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(312, 610));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      L.useForTest('en', {
        'spatialLampOn': 'On',
        'spatialLampOff': 'Off',
        'spatialLampHeat': 'Heat',
      });
      final taps = <int>[];
      final maze = rollingMazeLevels[8].maze;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(312, 610),
              textScaler: TextScaler.linear(1.4),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Column(
                  children: [
                    DiogenMazeField(
                      maze: maze,
                      pose: maze.start,
                      obstacles: walls[8],
                      onTap: taps.add,
                      height: 312,
                    ),
                    Expanded(
                      child: FourLampsField(
                        puzzle: prepareLamps([2, 0, 3, 1]),
                        minutes: 3,
                        assignment: const {},
                        toggle: (_) {},
                        assign: (_, _) {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final cell = find.byKey(const ValueKey('diogen-cell-0'));
      await tester.tap(cell);
      await tester.pumpAndSettle();
      expect(taps, [0]);
      expect(tester.getSize(cell).width, greaterThanOrEqualTo(44));
      expect(find.text('B · On'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('lamps-match-0')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
