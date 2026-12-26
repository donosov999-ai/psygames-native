import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/road.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/water_runner.dart';
import 'package:psygames_flutter/games/sort_tubes/model.dart';

void cross(WaterRunner run, int destination) {
  final station = run.road.nextRow;
  final lane = run.targets.indexOf(destination);
  expect(lane, isNonNegative, reason: 'missing tube $destination');
  run.choose(lane);
  for (var i = 0; i < 85 && run.road.nextRow == station; i++) {
    run.advance(.1);
  }
  expect(run.road.nextRow, station + 1);
}

TubeLevel fixture(List<List<int>> tubes) => TubeLevel(
  level: 1,
  field: TubeField(tubes: tubes, cap: 4),
  colors: 3,
  empty: 1,
  moveLimit: 0,
  reference: 9,
  hidden: const {},
  hiddenLevel: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('D and E both work on the real first station and B does not', () async {
    final level = await WaterRunner.loadLevel();
    final run = WaterRunner(level)..resume();
    final course = run.course;
    final initial = run.field.toJson();
    final first = run.course.rows.first;
    final encoded = first.toJson();
    final roundtrip = RoadRow.fromFullJson(encoded);
    expect(roundtrip.toJson(), encoded);
    expect(
      run.targets.where((id) => first.acceptsLane(run.targets.indexOf(id))),
      [3, 4],
    );

    cross(run, 1);
    expect(run.field.toJson(), initial);
    expect(run.lastAnswer!.ok, isFalse);
    expect(run.takeCues().single.kind, RunnerCueKind.gateWrong);
    for (final target in [3, 4]) {
      cross(run, target);
      expect(run.lastAnswer!.ok, isTrue);
      expect(run.field.toJson(), pour(level.field, 0, target)!.toJson());
      expect(run.lastPour, (from: 0, to: target, amount: 1));
      final z = run.road.z;
      run.undoPour();
      expect(run.field.toJson(), initial);
      expect(run.road.z, z);
      expect(run.course, same(course));
    }
  });

  test(
    'partial transfer respects destination capacity, not the held amount',
    () {
      final level = fixture([
        [0, 1, 1, 1],
        [2, 2, 1],
        [0, 0, 0, 2],
        [2],
        [],
      ]);
      final run = WaterRunner(level)..resume();
      cross(run, 1);
      expect(run.lastPour!.amount, 1);
      expect(run.field.tubes[0], [0, 1, 1]);
      expect(run.field.tubes[1], [2, 2, 1, 1]);
      expect(run.takeCues().single.value, 1);
    },
  );

  test('a fourth truly legal target is reachable without resetting time', () {
    final level = fixture([
      [2, 0, 2, 1],
      [0, 0, 1],
      [0, 2, 1],
      [2, 1],
      [],
    ]);
    final run = WaterRunner(level)..resume();
    final course = run.course;
    expect(run.hasMoreGates, isTrue);
    expect(run.targets, [1, 2, 3]);
    run.advance(.2);
    final z = run.road.z;
    run.cycleGates();
    expect(run.targets, [2, 3, 4]);
    expect(run.course, same(course));
    expect(run.road.z, z);
    cross(run, 4);
    expect(run.field.tubes[4], [1]);
  });

  test('player can solve, pause and restart the authored board', () async {
    final level = await WaterRunner.loadLevel();
    final run = WaterRunner(level)..resume();
    for (final (from, to) in [
      (0, 3),
      (1, 0),
      (1, 3),
      (2, 1),
      (2, 3),
      (0, 2),
      (0, 1),
      (0, 2),
    ]) {
      final before = run.road.z;
      run.pause();
      run.advance(.2);
      expect(run.road.z, before);
      run.resume();
      run.selectSource(from);
      expect(run.source, from);
      final expected = pour(run.field, from, to)!;
      if (!run.targets.contains(to)) run.cycleGates();
      cross(run, to);
      expect(run.field.toJson(), expected.toJson());
    }
    expect(run.phase, RunnerPhase.passed);
    expect(run.score, 3);
    expect(run.takeCues().last.kind, RunnerCueKind.won);
    run.restart();
    expect(run.phase, RunnerPhase.ready);
    expect(run.score, 0);
    expect(run.field.toJson(), level.field.toJson());
  });
}
