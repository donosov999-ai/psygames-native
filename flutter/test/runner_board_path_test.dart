import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/dots_connect/model.dart' as dots;
import 'package:psygames_flutter/games/runner/board_path_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/traffic_jam/model.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_counting_new_test.dart' show tickCounting;
import 'runner_reading_test.dart' show cross;

int dotLane(DotsPathRunner run, dots.Cell cell) =>
    Iterable<int>.generate(4)
        .firstWhere((lane) => run.destination(lane) == cell);

int lineLane(OneLinePathRunner run, String id) => run.vertexIds.indexOf(id);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('traffic uses the first native board, full displacements and source undo cost', () async {
    final run = await TrafficPathRunner.load()
      ..resume();
    final initial = run.board;
    expect(run.level.id, 'tj-001');
    final solution = tjSolve(initial);
    expect(solution, hasLength(run.level.minMoves));
    expect(initial.apply(const TjMove(0, 4)), isNull);
    expect(run.laneMoves[4], isNull);
    run.choose(4);
    tickCounting(run, 3);
    expect(run.road.z, 0);
    expect(run.board.key, initial.key);
    cross(run, run.laneMoves.indexOf(const TjMove(0, 1)));
    final distance = run.road.z;
    run.undo();
    expect(run.moves, 2);
    expect(run.board.key, initial.key);
    expect(run.road.z, distance);
    var source = initial;
    for (final move in solution) {
      run.selectCar(move.car);
      expect(run.laneMoves.indexOf(move), greaterThanOrEqualTo(0));
      cross(run, run.laneMoves.indexOf(move));
      source = source.apply(move)!;
      expect(run.board.key, source.key);
    }
    expect(run.moves, 4);
    expect(run.phase, RunnerPhase.passed);
    expect(run.score, run.goal);
  });

  test('dots: four complete original paths, reverse, edit and no crossing through foreign endpoints', () async {
    final run = await DotsPathRunner.load()
      ..resume();
    final reference = dots.DotsGame(run.level);
    expect(run.level.level, 1);
    expect(run.level.pairs, hasLength(4));
    final first = run.level.pairs.first;
    final path = run.level.solution[first.id]!;
    run.beginAt(path.first);
    expect(run.destination(0), path[1]);
    expect(
      run.destination(3),
      isNull,
      reason: 'moving off the board is not a gate',
    );
    cross(run, dotLane(run, path[1]));
    cross(run, dotLane(run, path.first));
    expect(run.draft, [path.first]);
    run.cancelEdit();
    expect(run.activePair, isNull);
    for (final pair in run.level.pairs) {
      final solution = run.level.solution[pair.id]!;
      run.beginAt(solution.first);
      for (final cell in solution.skip(1)) {
        cross(run, dotLane(run, cell));
      }
      expect(reference.drawPath(pair.id, solution), isTrue);
      expect(run.game.paths, reference.paths);
      if (pair == first) {
        // Re-entering a saved line lets it be redrawn. Cancelling restores
        // the complete original segment without taking a new gate.
        run.beginAt(solution[2]);
        expect(run.draft, solution.take(3));
        expect(run.game.paths.containsKey(first.id), isFalse);
        run.cancelEdit();
        expect(run.game.paths[first.id], solution);
        final second = run.level.pairs[1];
        run.beginAt(second.ends.first);
        expect(
          run.destination(0),
          isNull,
          reason: 'a neighbouring cell is owned by the first pair',
        );
        run.cancelEdit();
      }
    }
    expect(run.game.isWon, isTrue);
    expect(run.score, 25);
    expect(run.phase, RunnerPhase.passed);
  });

  test(
    'one-line gates preserve the authored start, every edge and source undo',
    () async {
      final run = await OneLinePathRunner.load()
        ..resume();
      final vertices = run.level.solutionVertexIds;
      expect(run.level.startHint, vertices.first);
      expect(run.possible, 7);
      cross(run, lineLane(run, vertices.first));
      expect(run.game.current, vertices.first);
      expect(run.score, 0);
      cross(run, lineLane(run, vertices[1]));
      expect(run.game.trail, [run.level.solutionEdgeIds.first]);
      expect(run.gates[lineLane(run, vertices.first)], BoardPathRunner.blank);
      run.undo();
      expect(run.game.current, isNull);
      final road = run.road.z;
      for (final id in vertices) {
        cross(run, lineLane(run, id));
      }
      expect(run.road.z, greaterThan(road));
      expect(run.game.trail, run.level.solutionEdgeIds);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  for (final example in [(0, 2, true), (0, 3, false), (17, 0, false)]) {
    final (delay, errors, win) = example;
    test(
      'chain keeps six spatial choices, deadline and error threshold ($delay/$errors)',
      () {
        final run = TrailMakingPathRunner(174, 'ru')..resume();
        expect(run.gates, hasLength(6));
        expect(run.gates.toSet(), {'1', '2', '3', '4', '5', '6'});
        expect(run.gates, isNot(['1', '2', '3', '4', '5', '6']));
        tickCounting(run, delay.toDouble());
        expect(run.road.z, 0);
        expect(run.remainingSeconds, delay == 0 ? 16 : 0);
        for (var i = 0; i < errors; i++) {
          cross(run, run.laneNodes.indexOf(5));
          expect(run.score, 0);
        }
        for (var index = 0; index < 6; index++) {
          final lane = run.laneNodes.indexOf(index);
          cross(run, lane);
          if (run.question != null) {
            expect(run.gates[lane], BoardPathRunner.blank);
          }
        }
        expect(run.score, 6);
        expect(run.game.errors, errors);
        expect(run.elapsed <= 16, delay == 0);
        expect(run.phase, win ? RunnerPhase.passed : RunnerPhase.missed);
      },
    );
  }

  test(
    'public copy and hint strings are embedded in both English and Russian',
    () async {
      for (final locale in ['ru', 'en']) {
        await L.load(locale);
        for (final key in [
          'runnerTrafficPath',
          'runnerDotsPath',
          'runnerOneLinePath',
          'runnerChainPath',
        ]) {
          expect(L.t(key), isNot(key));
          expect(L.t('${key}Desc'), isNot('${key}Desc'));
        }
      }
    },
  );
}
