import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_native_route_board_test.dart'
    show ensureTestEngine, freshEngine, withReference;
import 'runner_reading_test.dart' show cross;

List<Offset> untangleTargets(UntangleRouteRunner run) => withReference(
  run,
  (engine) =>
      UntangleRouteRunner.drawnVertices(PuzzleFrame.parse(engine.draw())),
);

List<Offset> blackBoxTargets(BlackBoxRouteRunner run) {
  final engine = freshEngine();
  return engine.withBoardPreserved(() {
    expect(engine.restoreGame(run.game, run.snapshot), isTrue);
    expect(engine.solve(), isTrue);
    final drawing = PuzzleFrame.parse(engine.draw());
    return {
      for (final op in drawing.ops.whereType<OpCircle>())
        if (op.fill == 9) Offset(op.cx.toDouble(), op.cy.toDouble()),
    }.toList();
  });
}

/// A test-only independent search. The state stores position, floor colour
/// bits, then face colours in world order: bottom, top, west, east, north, south.
/// The witness still has to pass the source engine when replayed through gates.
List<int> cubeWitness(CubeRouteRunner run) {
  final match = RegExp(
    r'^DESC\s*:\d+:([a-fA-F0-9]{4}),(\d+)$',
    multiLine: true,
  ).firstMatch(run.snapshot)!;
  var floor = 0;
  final hex = int.parse(match[1]!, radix: 16);
  for (var i = 0; i < 16; i++) {
    if (hex & (1 << (15 - i)) != 0) floor |= 1 << i;
  }
  final start = int.parse(match[2]!) | (floor << 4);
  const permutations = [
    [2, 3, 1, 0, 4, 5], // west
    [4, 5, 2, 3, 1, 0], // north
    [5, 4, 2, 3, 0, 1], // south
    [3, 2, 0, 1, 4, 5], // east
  ];
  final queue = [start];
  final parents = <int, (int, int)>{start: (-1, -1)};
  for (var i = 0; i < queue.length; i++) {
    final state = queue[i];
    final position = state & 15;
    final oldFloor = (state >> 4) & 65535;
    final oldFaces = state >> 20;
    if (oldFaces == 63) {
      final reversed = <int>[];
      for (var node = state; node != start;) {
        final (parent, lane) = parents[node]!;
        reversed.add(lane);
        node = parent;
      }
      return reversed.reversed.toList();
    }
    final x = position % 4, y = position ~/ 4;
    final steps = [
      x > 0 ? position - 1 : -1,
      y > 0 ? position - 4 : -1,
      y < 3 ? position + 4 : -1,
      x < 3 ? position + 1 : -1,
    ];
    for (final (lane, to) in steps.indexed) {
      if (to < 0) continue;
      final order = permutations[lane];
      var newFaces = (oldFloor >> to) & 1;
      for (var f = 1; f < 6; f++) {
        newFaces |= ((oldFaces >> order[f]) & 1) << f;
      }
      final newFloor =
          (oldFloor & ~(1 << to)) | (((oldFaces >> order[0]) & 1) << to);
      final key = to | (newFloor << 4) | (newFaces << 20);
      if (!parents.containsKey(key)) {
        parents[key] = (state, lane);
        queue.add(key);
      }
    }
  }
  throw StateError('No roll witness for ${run.task.id}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureTestEngine);

  test(
    'Untangle: undo, free placement and planar completion via drag gate',
    () async {
      final task = await NativeRouteBoardRunner.loadTask(
        NativeRouteBoardKind.untangle,
      );
      final run = UntangleRouteRunner(task, freshEngine())..resume();
      expect(task.seed, 1030495156);
      expect(run.vertices, hasLength(6));
      final targets = untangleTargets(run);
      expect(targets, hasLength(run.vertices.length));
      final before = run.vertices.toList();
      run.selectBoardPoint(before.first);
      run.selectBoardPoint(targets.first);
      expect(run.vertices, before);
      cross(run, 1);
      expect(run.moves, 1);
      run.undoNative();
      expect(run.vertices, before);
      for (final (index, target) in targets.indexed) {
        if (run.vertices[index] == target) continue;
        run.selectBoardPoint(run.vertices[index]);
        run.selectBoardPoint(target);
        cross(run, 1);
        if (run.status > 0) break;
      }
      expect(run.status, 1);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test(
    'Cube: four real roll directions transfer colour, with undo and win',
    () async {
      final task = await NativeRouteBoardRunner.loadTask(
        NativeRouteBoardKind.cube,
      );
      final run = CubeRouteRunner(task, freshEngine())..resume();
      expect(task.seed, 2030873060);
      final witness = cubeWitness(run);
      expect(witness.toSet(), {0, 1, 2, 3});
      cross(run, witness.first);
      expect(run.moves, 1);
      expect(run.status, 0);
      run.undoNative();
      expect(run.moves, 0);
      for (final (i, lane) in witness.indexed) {
        cross(run, lane);
        expect(run.moves, i + 1);
      }
      expect(run.status, 1);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test('Black Box: ray evidence, early check blocked, wrong check gets a clue, then win', () async {
    final task = await NativeRouteBoardRunner.loadTask(
      NativeRouteBoardKind.blackBox,
    );
    final run = BlackBoxRouteRunner(task, freshEngine())..resume();
    expect(task.seed, 189054795);
    final targets = blackBoxTargets(run);
    expect(targets, hasLength(3));
    expect(run.canAim(2), isFalse);
    run.selectBoardPoint(run.center(0, 1));
    expect(run.moves, 0);
    cross(run, 1);
    expect(run.moves, 1);
    expect(run.guesses, 0);
    final wrong = [
      for (var y = 1; y <= run.rows; y++)
        for (var x = 1; x <= run.columns; x++) run.center(x, y),
    ].firstWhere((pos) => !targets.contains(pos));
    for (final point in [...targets.take(2), wrong]) {
      run.selectBoardPoint(point);
      cross(run, 0);
    }
    expect(run.guesses, 3);
    cross(run, 2);
    expect(run.status, 0);
    expect(run.phase, RunnerPhase.running);
    for (final point in [wrong, targets.last]) {
      run.selectBoardPoint(point);
      cross(run, 0);
    }
    cross(run, 2);
    expect(run.status, 1);
    expect(run.phase, RunnerPhase.passed);
  });
}
