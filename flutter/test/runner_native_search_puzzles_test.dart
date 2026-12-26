import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;
import 'runner_native_route_board_test.dart'
    show ensureTestEngine, freshEngine, withReference;

/// The native solution is a test oracle only; the runtime never solves the map.
MapColourRoad solvedMap(MapColourRoad run) {
  final solved = MapColourRoad(run.task, freshEngine());
  solved.frame = withReference(run, (e) => PuzzleFrame.parse(e.draw()));
  solved.boardChanged();
  return solved;
}

List<(int, int)> dominoPairs(DominoPairRoad run) => withReference(run, (e) {
  final solution = e
      .saveGame()!
      .split('\n')
      .lastWhere((r) => r.startsWith('SOLVE'));
  return [
    for (final match in RegExp(r';D(\d+),(\d+)').allMatches(solution))
      (int.parse(match[1]!), int.parse(match[2]!)),
  ];
});

int dominoLane(DominoPairRoad run, int from, int to) =>
    GridRoadDirection.values.indexWhere((d) => run.neighbour(from, d) == to);

Offset uncoloured(MapColourRoad run) =>
    run.samples.firstWhere((p) => run.colourAt(p) == 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureTestEngine);

  test(
    'Map: first authored map, same native pigments, pencil, clear and full win',
    () async {
      final engine = freshEngine();
      final task = await NativeRouteBoardRunner.loadTask(
        NativeRouteBoardKind.map,
        engine: engine,
      );
      final steps = resolveSteps(
        PuzzleModes.all['Map']!,
        engine,
        engine.indexOf('Map'),
      );
      expect(task.params, steps.first.params);
      final run = MapColourRoad(task, engine)..resume();
      final solved = solvedMap(run);
      expect(run.donors.keys, unorderedEquals([2, 3, 4, 5]));
      final initial = run.snapshot;
      final target = uncoloured(run);
      run.selectBoardPoint(target);
      expect(run.snapshot, initial);
      run.changeTool();
      crossCounting(run, 0);
      expect(run.moves, 1);
      expect(run.colourAt(target), 0, reason: 'pencil is not ink');
      run.changeTool();
      crossCounting(run, 0);
      expect(run.colourAt(target), 2);
      crossCounting(run, 4);
      expect(run.colourAt(target), 0);
      expect(run.moves, 3);
      run.undoNative();
      expect(run.colourAt(target), 2);

      for (final point in run.samples) {
        if (run.phase != RunnerPhase.running) break;
        final colour = solved.colourAt(point);
        expect(colour, inInclusiveRange(2, 5));
        if (run.colourAt(point) == colour) continue;
        run.selectBoardPoint(point);
        final before = run.moves;
        crossCounting(run, colour! - 2);
        expect(run.moves, before + 1);
        expect(run.colourAt(point), colour);
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.status, 1);
    },
  );

  test('Dominosa: original first field, toggle exclusion, undo, and place all pairs', () async {
    final engine = freshEngine();
    final task = await NativeRouteBoardRunner.loadTask(
      NativeRouteBoardKind.domino,
      engine: engine,
    );
    final steps = resolveSteps(
      PuzzleModes.all['Dominosa']!,
      engine,
      engine.indexOf('Dominosa'),
    );
    expect(task.params, steps.first.params);
    final run = DominoPairRoad(task, engine)..resume();
    final pairs = dominoPairs(run);
    expect(pairs, hasLength(run.rows * run.columns ~/ 2));
    final (start, end) = pairs.first;
    final lane = dominoLane(run, start, end);
    run.selectBoardPoint(run.cellRect(start).center);
    expect(run.moves, 0);
    run.changeTool();
    crossCounting(run, lane);
    expect(
      run.snapshot,
      contains('E${start < end ? start : end},${start < end ? end : start}'),
    );
    run.undoNative();
    expect(run.moves, 0);
    run.changeTool();
    for (final (a, b) in pairs) {
      run.selectBoardPoint(run.cellRect(a).center);
      crossCounting(run, dominoLane(run, a, b));
    }
    expect(run.moves, pairs.length);
    expect(run.status, 1);
    expect(run.phase, RunnerPhase.passed);
  });
}
