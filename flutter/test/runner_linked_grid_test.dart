import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cats/ladder.dart';
import 'package:psygames_flutter/games/cats/one_map.dart';
import 'package:psygames_flutter/games/cats/rules.dart';
import 'package:psygames_flutter/games/fractal/levels.dart';
import 'package:psygames_flutter/games/fractal/rules.dart' as tree;
import 'package:psygames_flutter/games/runner/followup_runner_kind.dart';
import 'package:psygames_flutter/games/runner/linked_grid_road.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/sudoku_variant_road.dart'
    show GridAddress;
import 'package:psygames_flutter/games/samurai/levels.dart';
import 'package:psygames_flutter/games/samurai/rules.dart' as sam;
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/hub_roster.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'runner_reading_test.dart' show cross;

final addresses = [
  for (var r = 0; r < 9; r++)
    for (var c = 0; c < 9; c++) (r: r, c: c),
];

int paneIndex(List<int> origin) => sam.gridOrigins.indexOf(origin);
GridAddress localTo(List<int> origin, GridAddress shared) =>
    (r: shared.r - origin[0], c: shared.c - origin[1]);

GridAddress sharedBlank(SamuraiPaneRoad run) {
  final at = sam.samuraiCells.firstWhere(
    (p) =>
        run.board.puzzle[p[0]][p[1]] == 0 &&
        sam.gridsOf(p[0], p[1]).length == 2,
  );
  return (r: at[0], c: at[1]);
}

void entry(LinkedGridRoad run, GridAddress p, [int? value]) {
  if (value != null) (run as DigitPaneRoad).carry(value);
  run.lineUp(p.r, p.c);
  expect(run.gates[p.c % 3], run.nameOf(p));
  cross(run, p.c % 3);
  expect(run.road.mistakes, run.errors);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'three distinct pilot cards stay out of the ordinary Sudoku trail',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      final hub = HybridApp.native['/games/sudoku-hub']!(state) as HubScreen;
      for (final kind in [
        FollowupRunnerKind.samurai,
        FollowupRunnerKind.fractal,
        FollowupRunnerKind.cats,
      ]) {
        expect(HubTrailRoster.runnerPaths, contains(kind.route));
        expect(HybridApp.native.containsKey(kind.route), runnerPilotEnabled);
        expect(
          hub.additionalCards.any((card) => card.route == kind.route),
          runnerPilotEnabled,
        );
      }
      expect(
        HybridApp.native,
        containsPair('/games/sudoku-samurai', isNotNull),
      );
      expect(
        HybridApp.native,
        containsPair('/games/sudoku-fractal', isNotNull),
      );
      expect(HybridApp.native, containsPair('/games/cats', isNotNull));
    },
  );

  test(
    'Samurai solves all 155 blanks; an overlap is one move across two panes',
    () async {
      final run = await SamuraiPaneRoad.load(174)
        ..resume();
      final source = (await SamuraiLevels.load()).boardFor(1, seed: 174)!;
      expect(run.grid, source.puzzle);
      expect(run.paneCount, 5);
      expect(run.possible, 155);
      expect(sam.samuraiCells, hasLength(369));
      final seam = sharedBlank(run);
      final parts = sam.gridsOf(seam.r, seam.c);
      run.openPane(paneIndex(parts.first));
      final from = localTo(parts.first, seam);
      final to = localTo(parts.last, seam);
      expect(run.shared(from), isTrue);
      final answer = source.solution[seam.r][seam.c];
      entry(run, from, answer % 9 + 1);
      expect(run.wrongAt(from), isTrue);
      expect(run.moves, 1);
      run.openPane(paneIndex(parts.last));
      expect(run.valueAt(to), answer % 9 + 1);
      run.undo();
      expect(run.valueAt(to), 0);
      expect(run.errors, 1, reason: 'undo cannot refund a life');
      entry(run, to, answer);
      run.openPane(paneIndex(parts.first));
      expect(run.valueAt(from), answer);
      for (var pane = 0; pane < run.paneCount; pane++) {
        run.openPane(pane);
        for (final at in addresses) {
          if (run.valueAt(at) != 0) continue;
          final p = run.global(at);
          entry(run, at, source.solution[p.r][p.c]);
        }
      }
      expect(
        run.moves,
        source.blanks,
        reason: 'shared cells must not be double counted',
      );
      expect(run.phase, RunnerPhase.passed);
      expect(sam.isSolved(run.grid, source.solution), isTrue);
      final independent = [
        for (final row in run.grid) [...row],
      ];
      for (final [r, c] in sam.samuraiCells) {
        final v = independent[r][c];
        independent[r][c] = 0;
        expect(sam.isValid(independent, r, c, v), isTrue);
        independent[r][c] = v;
      }
    },
  );

  test('Fractal advances through all nine authored thresholds, undoing a real feed before finishing', () async {
    final run = await FractalPaneRoad.load(174)
      ..resume();
    final source = (await FractalLevels.load()).gameFor(1, seed: 174)!;
    expect(run.play.rootGrid, source.rootPuzzle);
    expect(run.paneCount, 10);
    final first = source.children.first;
    run.lineUp(first.feedsCell[0], first.feedsCell[1]);
    expect(run.pane, 1);
    expect(run.moves, 0);
    final undetermined = [
      for (final p in addresses)
        if (first.puzzle[p.r][p.c] == 0)
          for (var v = 1; v <= 9; v++)
            if (v != first.solution[p.r][p.c] &&
                !tree.conflictsInChild(first.puzzle, p.r, p.c, v))
              (p, v),
    ].first;
    entry(run, undetermined.$1, undetermined.$2);
    expect(run.errors, 0);
    expect(run.undecided, isTrue);
    expect(run.childProgress(0), 0);
    run.undo();
    expect(run.play.children.first.grid, first.puzzle);
    for (var i = 0; i < source.children.length; i++) {
      final t = source.children[i];
      run.openPane(i + 1);
      final available = addresses
          .where((p) => t.puzzle[p.r][p.c] == 0)
          .take(t.unlockCells)
          .toList();
      for (final at in available) {
        entry(run, at, t.solution[at.r][at.c]);
      }
      expect(run.pane, 0);
      expect(run.unlocked, i + 1);
      expect(
        run.play.rootGrid[t.feedsCell[0]][t.feedsCell[1]],
        t.solution[4][4],
      );
      expect(
        run.takeCues().any((cue) => cue.kind == RunnerCueKind.checkpoint),
        isTrue,
      );
      if (i == 0) {
        run.undo();
        expect(run.pane, 1);
        expect(run.unlocked, 0);
        expect(run.play.rootGrid[t.feedsCell[0]][t.feedsCell[1]], 0);
        final p = available.last;
        entry(run, p, t.solution[p.r][p.c]);
        expect(run.unlocked, 1);
      }
    }
    for (final p in addresses.where(
      (p) => tree.rootEditable(source.rootPuzzle, p.r, p.c),
    )) {
      entry(run, p, source.rootSolution[p.r][p.c]);
    }
    expect(run.phase, RunnerPhase.passed);
    expect(run.score, run.possible);
    expect(tree.rootSolved(run.play.rootGrid, source.rootSolution), isTrue);
  });

  test('Fractal applies and undoes a source portal in both panes with one crossing', () async {
    final bank = await FractalLevels.load();
    final source = [
      for (var i = 1; i <= fractalMaxLevel; i++) bank.gameAt(i, 0)!,
    ].firstWhere((p) => p.portals.isNotEmpty);
    final run = FractalPaneRoad(source)..resume();
    final link = source.portals.first;
    final at = (r: link.fromCell[0], c: link.fromCell[1]);
    final target = (r: link.toCell[0], c: link.toCell[1]);
    run.openPane(link.from + 1);
    expect(run.portalAt(at), isTrue);
    entry(run, at, link.digit);
    expect(run.play.children[link.to].grid[target.r][target.c], link.digit);
    expect(run.moves, 1);
    run.openPane(link.to + 1);
    run.undo();
    expect(run.pane, link.from + 1);
    expect(
      run.play.children[link.from].grid,
      source.children[link.from].puzzle,
    );
    expect(run.play.children[link.to].grid, source.children[link.to].puzzle);
  });

  test(
    'Cats uses the first source deal, reversible notes and permanent reveals',
    () async {
      final run = await CatsPaneRoad.load()
        ..resume();
      final step = catsMapAt(1);
      expect(step.size, isTrue);
      expect(
        run.board.regions,
        dealCatsSizeLevel(step.level, 0)!.puzzle.board.regions,
      );
      final solution = run.board.solution;
      final miss = (r: 0, c: (solution[0] + 1) % run.board.n);
      run.setNoteTool(true);
      entry(run, miss);
      expect(run.marks[run.index(miss)], CatMark.cross);
      run.undo();
      expect(run.marks, isEmpty);
      entry(run, miss);
      run.setNoteTool(false);
      entry(run, miss);
      expect(run.marks[run.index(miss)], CatMark.miss);
      expect(run.canAim(miss.c % 3), isFalse);
      expect(run.canUndo, isFalse);
      expect(run.errors, 1);
      for (final (r, c) in solution.indexed) {
        entry(run, (r: r, c: c));
      }
      expect(run.found, run.board.solutionCells);
      expect(catsSolved(run.board, run.found), isTrue);
      expect(countCatSolutions(run.board.regions, run.board.n), 1);
      expect(run.phase, RunnerPhase.passed);
    },
  );
}
