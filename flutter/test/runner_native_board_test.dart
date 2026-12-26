import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/runner/native_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'fixtures/runner_native_board_paths.dart';
import 'runner_counting_new_test.dart' show tickCounting;

Future<NativeBoardRunner> open(NativeBoardKind kind) async {
  final library = File('build/tatham/${TathamEngine.libraryName}').absolute;
  expect(
    library.existsSync(),
    isTrue,
    reason: 'build the native host library first',
  );
  return NativeBoardRunner(
    kind,
    TathamEngine.open(library.path),
    await NativeBoardRunner.loadTask(kind),
  )..resume();
}

void cross(NativeBoardRunner run, int lane) {
  final oldRow = run.road.nextRow;
  run.choose(lane);
  tickCounting(run, 1.02);
  expect(run.road.nextRow, oldRow + 1);
}

void crossCell(NativeBoardRunner run, int index) {
  run.selectRow(index ~/ run.kind.cols);
  cross(run, index % run.kind.cols);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Flood keeps authored 12×12 board and rejects over-budget runs',
    () async {
      final run = await open(NativeBoardKind.flood);
      expect(run.task.params, '12x12c3m0');
      expect(run.moveLimit, 9);
      expect(run.score, 10);
      expect(run.cells, hasLength(144));
      expect(run.frame.unknown, isEmpty);
      tickCounting(run, 2);
      expect(run.road.nextRow, 0);
      cross(run, run.cells.first - 2);
      expect(run.moves, 0);
      expect(run.lastMoved, isFalse);
      for (final lane in runnerFloodPath) {
        cross(run, lane);
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.score, 144);
      expect(run.moves, 9);
      run.restart();
      run.resume();
      // Ignore one of the three colours. Real native rule ends after 9 moves.
      for (var i = 0; i < 9; i++) {
        cross(run, run.cells.first == 2 ? 1 : 0);
      }
      expect(run.phase, RunnerPhase.missed);
      expect(run.score, lessThan(144));
    },
  );

  test(
    'Same Game rejects singles, compacts and clears the actual board',
    () async {
      final run = await open(NativeBoardKind.sameGame);
      expect(run.task.params, '5x5c3s2');
      expect(run.cells, hasLength(25));
      run.choose(4);
      tickCounting(run, 2);
      expect(run.road.nextRow, 0);
      final start = run.cells;
      crossCell(run, 0);
      expect(run.moves, 0);
      expect(run.cells, start);
      crossCell(run, runnerSameGamePath.first);
      expect(run.cells, isNot(start));
      expect(run.score, 2);
      run.undoMove();
      expect(run.cells, start);
      expect(run.moves, 0);
      for (final cell in runnerSameGamePath) {
        crossCell(run, cell);
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.score, 25);
      expect(run.groupPoints, 3);
    run.restart();
    run.resume();
    for (final cell in [3, 15, 17, 18, 12, 8]) {
      crossCell(run, cell);
    }
    expect(run.deadEnd, isTrue);
    expect(run.phase, RunnerPhase.running);
    run.undoMove();
    expect(run.deadEnd, isFalse);
    expect(run.moves, 5);
    },
  );

  test(
    'Fifteen exposes all legal line slides, including two-tile moves',
    () async {
      final run = await open(NativeBoardKind.fifteen);
      const start = [6, 4, 1, 7, 8, 2, 3, 0, 5];
      expect(run.cells, start);
      expect(run.question!.choices.toSet(), {'4', '8', '3', '5'});
      cross(run, run.question!.choices.indexOf('4'));
      expect(run.cells, [6, 0, 1, 7, 4, 2, 3, 8, 5]);
      expect(run.moves, 1);
      expect(run.nativeSteps, 2);
      run.undoMove();
      expect(run.cells, start);
      expect(run.nativeSteps, 0);
      for (final tile in runnerFifteenPath) {
        cross(run, run.question!.choices.indexOf('$tile'));
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.cells, [1, 2, 3, 4, 5, 6, 7, 8, 0]);
      expect(run.nativeSteps, 19);
    },
  );

  test('Flip executes the original tile pattern and leaves state frozen while paused', () async {
    final run = await open(NativeBoardKind.flip);
    final start = run.cells;
    run.selectRow(0);
    run.choose(0);
    run.pause();
    tickCounting(run, 2);
    expect(run.cells, start);
    run.resume();
    tickCounting(run, 1.02);
    expect(run.moves, 1);
    expect(run.cells, isNot(start));
    run.undoMove();
    expect(run.cells, start);
    for (final cell in runnerFlipPath) {
      crossCell(run, cell);
    }
    expect(run.phase, RunnerPhase.passed);
    expect(run.score, 9);
  });
}
