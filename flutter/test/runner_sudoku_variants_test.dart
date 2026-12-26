import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/board_path_runner.dart';
import 'package:psygames_flutter/games/runner/followup_runner_kind.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/sudoku_variant_road.dart';
import 'package:psygames_flutter/games/sudoku/junior.dart';
import 'package:psygames_flutter/games/sudoku/modes.dart';
import 'package:psygames_flutter/games/sudoku/one_map.dart';
import 'package:psygames_flutter/games/sudoku/rules.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/hub_roster.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'runner_counting_new_test.dart' show tickCounting;
import 'runner_reading_test.dart' show cross;

const sudokuVariants = {
  FollowupRunnerKind.towers: SudokuRoadVariant.towers,
  FollowupRunnerKind.unequal: SudokuRoadVariant.unequal,
  FollowupRunnerKind.killer: SudokuRoadVariant.killer,
  FollowupRunnerKind.juniorSudoku: SudokuRoadVariant.junior,
};

Iterable<GridAddress> blankCells(SudokuVariantRoad run) sync* {
  for (var r = 0; r < run.board.n; r++) {
    for (var c = 0; c < run.board.n; c++) {
      if (!run.givens[r][c]) yield (r: r, c: c);
    }
  }
}

void dropValue(SudokuVariantRoad run, GridAddress cell, int value) {
  run.carry(value);
  run.lineUp(cell.r, cell.c);
  final lane = cell.c % 3;
  expect(run.gates[lane], run.cellName(cell));
  cross(run, lane);
  expect(run.grid[cell.r][cell.c], value);
}

void verifyExtraRule(SudokuVariantRoad run) {
  final values = run.grid;
  final n = run.board.n;
  switch (run.variant) {
    case SudokuRoadVariant.towers:
      final clues = run.board.geometry.towers!;
      for (var i = 0; i < n; i++) {
        final col = [for (final row in values) row[i]];
        if (clues.top[i] > 0) expect(visibleCount(col), clues.top[i]);
        if (clues.bottom[i] > 0) {
          expect(visibleCount(col.reversed.toList()), clues.bottom[i]);
        }
        if (clues.left[i] > 0) expect(visibleCount(values[i]), clues.left[i]);
        if (clues.right[i] > 0) {
          expect(visibleCount(values[i].reversed.toList()), clues.right[i]);
        }
      }
    case SudokuRoadVariant.unequal:
      final signs = run.board.geometry.unequal!;
      for (var r = 0; r < n; r++) {
        for (var c = 0; c < n; c++) {
          final value = values[r][c];
          if (c + 1 < n && signs.h[r][c] != 0) {
            expect((values[r][c + 1] - value).sign, signs.h[r][c]);
          }
          if (r + 1 < n && signs.v[r][c] != 0) {
            expect((values[r + 1][c] - value).sign, signs.v[r][c]);
          }
        }
      }
    case SudokuRoadVariant.killer:
      final cages = run.board.geometry.cages!;
      for (final (i, cage) in cages.cells.indexed) {
        if (cage.isEmpty) continue;
        final digits = [for (final at in cage) values[at[0]][at[1]]];
        expect(digits.toSet(), hasLength(cage.length));
        expect(digits.reduce((a, b) => a + b), cages.sum[i]);
      }
    case SudokuRoadVariant.junior:
      expect(run.symbols.isDigits, isFalse);
      expect(run.symbols.images!.skip(1).toSet(), hasLength(n));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('variants have separate flag-gated cards and ordinary routes stay available', () async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    final hub = HybridApp.native['/games/sudoku-hub']!(state) as HubScreen;
    for (final kind in sudokuVariants.keys) {
      expect(
        hub.additionalCards.any((card) => card.route == kind.route),
        runnerPilotEnabled,
      );
      expect(HybridApp.native.containsKey(kind.route), runnerPilotEnabled);
      expect(HubTrailRoster.runnerPaths, contains(kind.route));
    }
    for (final name in ['towers', 'unequal', 'killer', 'junior']) {
      expect(HybridApp.native, contains('/games/sudoku?mode=$name'));
    }
  });

  for (final e in sudokuVariants.entries) {
    test(
      '${e.key.slug}: exact authored first field and physical crossings solve it',
      () async {
        final run = await e.key.load(174) as SudokuVariantRoad..resume();
        final modes = await SideModes.load();
        if (e.value.mode case final mode?) {
          final source = modes.sizedBoard(
            mode,
            sudokuGrowthFirstSize,
            seed: 174,
          )!;
          expect(run.board.puzzle, source.puzzle);
          expect(run.board.geometryJson, source.geometryJson);
        } else {
          final kids = await KidsBoards.load();
          final source = juniorMapBoard(
            juniorOneMap(kids, modes),
            kids,
            modes,
            1,
            174,
          )!;
          expect(run.board.puzzle, source.puzzle);
        }
        expect(run.board.n, 4);
        expect(run.board.level, 1);
        expect(run.grid, run.board.puzzle);
        expect(run.gates, List.filled(3, BoardPathRunner.blank));
        final cell = blankCells(run).first;
        final answer = run.board.solution[cell.r][cell.c];
        final wrong = answer % run.board.n + 1;
        run.lineUp(cell.r, cell.c);
        final lane = cell.c % 3;
        run.carry(answer);
        final offered = run.gates;
        run.carry(wrong);
        expect(
          run.gates,
          offered,
          reason: 'gates do not hint which digit belongs in a blank',
        );
        final before = run.segment;
        run.choose(lane);
        run.lineUp((cell.r + 1) % run.board.n, cell.c);
        run.carry(answer);
        expect(run.segment, before);
        expect(run.cargo, wrong);
        expect(run.grid[cell.r][cell.c], 0);
        run.pause();
        tickCounting(run, 2);
        expect(run.grid[cell.r][cell.c], 0);
        run.resume();
        tickCounting(run, 1.8);
        expect(run.grid[cell.r][cell.c], wrong);
        expect(run.errors, 1);
        expect(
          run.takeCues().map((cue) => cue.kind),
          contains(RunnerCueKind.gateWrong),
        );
        run.undo();
        expect(run.grid[cell.r][cell.c], 0);
        expect(run.errors, 1);

        for (final at in blankCells(run)) {
          dropValue(run, at, run.board.solution[at.r][at.c]);
        }
        expect(run.phase, RunnerPhase.passed);
        expect(run.score, run.possible);
        expect(run.grid, run.board.solution);
        expect(run.road.mistakes, run.errors);
        verifyExtraRule(run);
      },
    );
  }

  test(
    'protected givens and off-board lanes cannot commit; erase is a crossing',
    () async {
      final run = await SudokuVariantRoad.load(SudokuRoadVariant.junior, 174)
        ..resume();
      final n = run.board.n;
      final given = [
        for (var r = 0; r < n; r++)
          for (var c = 0; c < n; c++) (r: r, c: c),
      ].firstWhere((p) => run.givens[p.r][p.c]);
      run.lineUp(given.r, given.c);
      run.carry(1);
      expect(run.animalId, 0);
      expect(run.canAim(given.c % 3), isFalse);
      run.lineUp(given.r, 3);
      expect(run.cellForLane(1), isNull);
      expect(run.cellForLane(2), isNull);
      expect(run.moves, 0);
      final cell = blankCells(run).first;
      final value = run.board.solution[cell.r][cell.c];
      dropValue(run, cell, value);
      dropValue(run, cell, 0);
      expect(run.score, 0);
      run.undo();
      expect(run.score, 1);
    },
  );

  test('uses the original failed-at-error-limit outcome without editing source progress', () async {
    final run = await SudokuVariantRoad.load(SudokuRoadVariant.towers, 174)
      ..resume();
    final cell = blankCells(run).first;
    final answer = run.board.solution[cell.r][cell.c];
    final wrongs = [
      for (var v = 1; v <= run.board.n; v++)
        if (v != answer) v,
    ];
    expect(run.errorLimit, 3);
    for (final wrong in wrongs) {
      dropValue(run, cell, wrong);
    }
    expect(run.phase, RunnerPhase.missed);
    expect(run.errors, run.errorLimit);
    expect(run.board.puzzle[cell.r][cell.c], 0);
    run.restart();
    expect(run.grid, run.board.puzzle);
    expect(run.errors, 0);
  });
}
