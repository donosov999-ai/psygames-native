import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/goods_sort/model.dart';
import 'package:psygames_flutter/games/runner/goods_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';

void cross(GoodsRunner run, int lane) {
  final before = run.road.nextRow;
  run.choose(lane);
  for (var i = 0; i < 85 && run.road.nextRow == before; i++) {
    run.advance(.1);
  }
  expect(run.road.nextRow, before + 1);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'all four triples from the real local trail; miss, pause, finish, replay',
    () async {
      final level = await loadGoodsRunnerLevel();
      final run = GoodsRunner(level);
      expect(run.possible, 4);
      final course = run.course;
      final first = run.cargo;
      final options = run.shelves;
      run.resume();
      cross(run, (run.question!.correctLane + 1) % 3);
      expect(run.score, 0);
      expect(run.board.cells, level.cells);
      expect(run.cargo, first);
      expect(run.shelves, options);
      expect(run.takeCues().single.kind, RunnerCueKind.gateWrong);

      for (var i = 0; i < run.possible; i++) {
        final lane = run.question!.correctLane;
        final cargo = run.cargo!;
        final destination = run.shelves[lane];
        final before = run.board;
        final expected = GoodsPlay(
          level: level,
          board: before,
          obstacles: level.obstacles,
        ).move(cargo.from, cargo.index, destination)!;
        final previousZ = run.road.z;
        cross(run, lane);
        expect(run.course, same(course));
        expect(run.score, i + 1);
        expect(run.road.z, greaterThan(previousZ));
        expect(run.board.cells, expected.board.cells);
        if (i == 0) {
          run.pause();
          final pausedAt = run.road.z;
          run.advance(.25);
          expect(run.road.z, pausedAt);
          run.resume();
        }
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.board.isCleared, isTrue);
      expect(run.takeCues().last.kind, RunnerCueKind.won);
      run.restart();
      expect(run.phase, RunnerPhase.ready);
      expect(run.board.cells, level.cells);
      expect(run.score, 0);
      expect(run.takeCues(), isEmpty);
    },
  );

  test('a full shelf does not accept cargo or change the board', () {
    final level = GoodsLevel.fromJson({
      'level': 1,
      'cols': 5,
      'rows': 1,
      'slots': 5,
      'types': 3,
      'mask': [true, true, true, true, true],
      'moveLimit': 0,
      'cells': [
        [1, 1],
        [1],
        [2, 2, 3],
        [2],
        [3, 3],
      ],
      'caps': [3, 3, 3, 3, 3],
      'obstacles': List<Object?>.filled(5, null),
      'covered': <String>[],
      'goal': {'kind': 'all'},
      'reference': 3,
    });
    final run = GoodsRunner(level)..resume();
    final full = run.shelves.indexOf(2);
    expect(full, isNonNegative);
    expect(run.board.roomIn(2), 0);
    cross(run, full);
    expect(run.board.cells, level.cells);
    expect(run.score, 0);
    expect(run.cargo!.type, 1);
  });
}
