import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/cats/rules.dart';
import 'package:psygames_flutter/games/fractal/rules.dart' as tree;
import 'package:psygames_flutter/games/runner/linked_grid_road.dart';
import 'package:psygames_flutter/games/runner/linked_grid_road_hud.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/sudoku_variant_road.dart'
    show GridAddress;
import 'package:psygames_flutter/games/samurai/rules.dart' as sam;

import '../test/runner_linked_grid_test.dart'
    show addresses, localTo, paneIndex, sharedBlank;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;
import 'runner_sudoku_areas_ios_test.dart' show press;

Future<T> openLinked<T extends LinkedGridRoad>(
  WidgetTester tester,
  String slug,
) async {
  await openPilot(tester, slug);
  final hud = find.byType(LinkedGridRoadHud);
  await until(tester, hud);
  expect(key('runner-linked-board').hitTestable(), findsOneWidget);
  return tester.widget<LinkedGridRoadHud>(hud).run as T;
}

Future<void> deliver(
  WidgetTester tester,
  DigitPaneRoad run,
  GridAddress cell,
  int value, {
  bool realtime = false,
}) async {
  if (run.cargo != value) await press(tester, 'runner-linked-carry-$value');
  await press(tester, 'runner-linked-cell-${cell.r}_${cell.c}');
  expect(run.gates[cell.c % 3], run.nameOf(cell));
  if (!realtime) {
    await drive(tester, run, cell.c % 3);
    return;
  }
  final previous = run.road.nextRow;
  await press(tester, 'runner-pilot-lane-${cell.c % 3}');
  expect(run.road.nextRow, previous);
  expect(key('runner-linked-transit'), findsOneWidget);
  expect(key('runner-linked-board'), findsNothing);
  for (var frame = 0; frame < 20 && run.road.nextRow == previous; frame++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
  expect(run.road.nextRow, previous + 1);
  expect(key('runner-linked-board'), findsOneWidget);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Samurai uses five views of one board and completes all source blanks',
    (tester) async {
      final run = await openLinked<SamuraiPaneRoad>(tester, 'samurai');
      final p = sharedBlank(run);
      final origins = sam.gridsOf(p.r, p.c);
      final a = localTo(origins.first, p), b = localTo(origins.last, p);
      final want = run.board.solution[p.r][p.c];
      await press(tester, 'runner-linked-pane-${paneIndex(origins.first)}');
      await deliver(tester, run, a, want, realtime: true);
      expect(run.moves, 1);
      await press(tester, 'runner-linked-pane-${paneIndex(origins.last)}');
      expect(run.valueAt(b), want);
      await press(tester, 'runner-linked-undo');
      expect(run.valueAt(b), 0);
      expect(run.moves, 0);

      for (var pane = 0; pane < run.paneCount; pane++) {
        await press(tester, 'runner-linked-pane-$pane');
        for (final at in addresses) {
          if (run.valueAt(at) != 0) continue;
          final global = run.global(at);
          await deliver(
            tester,
            run,
            at,
            run.board.solution[global.r][global.c],
          );
        }
      }
      expect(run.phase, RunnerPhase.passed);
      expect(sam.isSolved(run.grid, run.board.solution), isTrue);
      expect(run.moves, run.board.blanks);
      expect(run.road.mistakes, 0);
      await result(tester);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets(
    'Fractal opens a child from the root, feeds each threshold and solves the real root',
    (tester) async {
      final run = await openLinked<FractalPaneRoad>(tester, 'fractal');
      expect(run.pane, 0);
      final puzzle = run.puzzle;
      final first = puzzle.children.first;
      await press(
        tester,
        'runner-linked-cell-${first.feedsCell[0]}_${first.feedsCell[1]}',
      );
      expect(run.pane, 1);
      expect(run.moves, 0);
      for (var i = 0; i < puzzle.children.length; i++) {
        final t = puzzle.children[i];
        await press(tester, 'runner-linked-pane-${i + 1}');
        final cells = addresses
            .where((p) => t.puzzle[p.r][p.c] == 0)
            .take(t.unlockCells)
            .toList();
        for (final (index, p) in cells.indexed) {
          await deliver(
            tester,
            run,
            p,
            t.solution[p.r][p.c],
            realtime: i == 0 && index == 0,
          );
        }
        expect(run.pane, 0);
        expect(run.unlocked, i + 1);
        expect(
          run.play.rootGrid[t.feedsCell[0]][t.feedsCell[1]],
          t.solution[4][4],
        );
        if (i == 0) {
          expect(key('runner-cue-checkpoint'), findsOneWidget);
          await press(tester, 'runner-linked-undo');
          expect(run.pane, 1);
          expect(run.unlocked, 0);
          expect(run.play.rootGrid[t.feedsCell[0]][t.feedsCell[1]], 0);
          final p = cells.last;
          await deliver(tester, run, p, t.solution[p.r][p.c]);
        }
      }
      for (final p in addresses.where(
        (a) => tree.rootEditable(puzzle.rootPuzzle, a.r, a.c),
      )) {
        await deliver(tester, run, p, puzzle.rootSolution[p.r][p.c]);
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.score, run.possible);
      expect(tree.rootSolved(run.play.rootGrid, puzzle.rootSolution), isTrue);
      await result(tester);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets(
    'Cats shows reversible notes, a permanent miss, then all real cats',
    (tester) async {
      final run = await openLinked<CatsPaneRoad>(tester, 'cats');
      final miss = (run.board.solution.first + 1) % run.board.n;
      await press(tester, 'runner-cats-note-tool');
      await press(tester, 'cell_0_$miss');
      expect(run.marks, isEmpty);
      await drive(tester, run, miss % 3, realtime: true);
      expect(key('cross_0_$miss'), findsOneWidget);
      await press(tester, 'runner-linked-undo');
      expect(key('cross_0_$miss'), findsNothing);

      await press(tester, 'runner-cats-reveal-tool');
      await drive(tester, run, miss % 3);
      expect(key('miss_0_$miss'), findsOneWidget);
      expect(run.errors, 1);
      expect(run.canUndo, isFalse);
      for (final (r, c) in run.board.solution.indexed) {
        await press(tester, 'cell_${r}_$c');
        await drive(tester, run, c % 3);
      }
      expect(run.phase, RunnerPhase.passed);
      expect(catsSolved(run.board, run.found), isTrue);
      expect(run.road.mistakes, 1);
      await result(tester);
    },
  );
}
