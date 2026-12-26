import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'runner_native_route_board_test.dart'
    show ensureTestEngine, freshEngine, withReference;
import 'runner_reading_test.dart' show cross;

Future<NativeRouteBoardRunner> loadSudokuArea(NativeRouteBoardKind kind) async {
  final engine = freshEngine();
  final task = await NativeRouteBoardRunner.loadTask(kind, engine: engine);
  return switch (kind) {
    NativeRouteBoardKind.filling => FillingAreaRoad(task, engine),
    NativeRouteBoardKind.tents => TentsAreaRoad(task, engine),
    NativeRouteBoardKind.rectangles => RectangleAreaRoad(task, engine),
    NativeRouteBoardKind.palisade => PalisadeAreaRoad(task, engine),
    _ => throw ArgumentError.value(kind),
  };
}

PuzzleFrame independentAreaFrame(NativeRouteBoardRunner run) =>
    withReference(run, (engine) => PuzzleFrame.parse(engine.draw()));

Map<int, List<int>> fillingWitness(FillingAreaRoad run) {
  final byNumber = <int, List<int>>{};
  for (final op in independentAreaFrame(run).ops.whereType<OpText>()) {
    final position = run.cellAt(Offset(op.x.toDouble(), op.y.toDouble()));
    final n = int.tryParse(op.text);
    if (n != null && position != null && run.editable.contains(position)) {
      byNumber.putIfAbsent(n, () => []).add(position);
    }
  }
  expect(byNumber.values.expand((v) => v), unorderedEquals(run.editable));
  return byNumber;
}

Set<int> tentsWitness(TentsAreaRoad run) => {
  for (final s in puzzleSpriteStamps(
    independentAreaFrame(run),
    run.kind.mode,
  ).values)
    if (s.piece.name == 'tent') ?run.cellAt(s.box.center),
};

Iterable<Rect> _paints(PuzzleFrame source, bool Function(OpRect) filter) sync* {
  for (final r in source.ops.whereType<OpRect>().where(filter)) {
    yield Rect.fromLTWH(
      r.x.toDouble(),
      r.y.toDouble(),
      r.w.toDouble(),
      r.h.toDouble(),
    );
  }
}

List<(int, int)> rectangleWitness(RectangleAreaRoad run) {
  final boundaries = _paints(
    independentAreaFrame(run),
    (r) =>
        r.colour == 2 &&
        ((r.w == 2 && r.h == run.tile + 1) ||
            (r.h == 2 && r.w == run.tile + 1)),
  ).toList();
  final unseen = {for (var cell = 0; cell < run.area; cell++) cell};
  final result = <(int, int)>[];
  while (unseen.isNotEmpty) {
    final region = [unseen.first];
    unseen.remove(region.first);
    for (var i = 0; i < region.length; i++) {
      final cell = region[i];
      for (final d in GridRoadDirection.values) {
        final center = run.cellRect(cell).center;
        final to = run.cellAt(center + d.vector * run.tile.toDouble());
        if (!unseen.contains(to) ||
            boundaries.any(
              (r) => r.contains(center + d.vector * (run.tile / 2)),
            )) {
          continue;
        }
        unseen.remove(to);
        region.add(to!);
      }
    }
    final xs = region.map((i) => i % run.columns).toList()..sort();
    final ys = region.map((i) => i ~/ run.columns).toList()..sort();
    expect(region.length, (xs.last - xs.first + 1) * (ys.last - ys.first + 1));
    result.add((
      ys.first * run.columns + xs.first,
      ys.last * run.columns + xs.last,
    ));
  }
  expect(result.length, greaterThan(1));
  return result;
}

int fenceColour(
  PalisadeAreaRoad run,
  PuzzleFrame frame,
  int cell,
  GridRoadDirection side,
) {
  final width = (3 * run.tile ~/ 32).clamp(1, run.tile);
  final at =
      run.cellRect(cell).center +
      side.vector * (run.tile / 2) +
      Offset(width / 2, width / 2);
  final stroke = frame.ops.whereType<OpRect>().lastWhere(
    (r) =>
        ((r.w == width && r.h == run.tile - width) ||
            (r.h == width && r.w == run.tile - width)) &&
        Rect.fromLTWH(
          r.x.toDouble(),
          r.y.toDouble(),
          r.w.toDouble(),
          r.h.toDouble(),
        ).contains(at),
  );
  return stroke.colour;
}

List<(int, GridRoadDirection)> fenceWitness(PalisadeAreaRoad run) {
  final solved = independentAreaFrame(run);
  return [
    for (var cell = 0; cell < run.columns * run.rows; cell++)
      for (final d in [GridRoadDirection.east, GridRoadDirection.south])
        if (run.neighbour(cell, d) != null &&
            fenceColour(run, solved, cell, d) == 2)
          (cell, d),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureTestEngine);

  test('Four Sudoku additions are separate flag-gated cards', () async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    final hub = HybridApp.native['/games/sudoku-hub']!(state) as HubScreen;
    for (final slug in ['filling', 'tents', 'rectangles', 'palisade']) {
      final path = '/games/$slug-runner';
      expect(
        hub.additionalCards.any((card) => card.route == path),
        runnerPilotEnabled,
      );
      expect(HybridApp.native.containsKey(path), runnerPilotEnabled);
    }
  });

  test(
    'Filling checks a multi-cell native assignment and both digit pages',
    () async {
      final run =
          await loadSudokuArea(NativeRouteBoardKind.filling) as FillingAreaRoad
            ..resume();
      expect(run.task.params, '9x7');
      final witness = fillingWitness(run);
      final blocked = List.generate(
        run.area,
        (i) => i,
      ).firstWhere((i) => !run.editable.contains(i));
      run.selectBoardPoint(run.cellRect(blocked).center);
      expect(run.selected, isEmpty);
      final two = run.editable.take(2).toList();
      for (final c in two) {
        run.selectBoardPoint(run.cellRect(c).center);
      }
      run.nextPage();
      expect(run.gates, containsAll(['6', '7', '8', '9']));
      expect(run.moves, 0);
      cross(run, run.gates.indexOf('9'));
      expect(run.moves, 1, reason: 'one source multi-cell gesture');
      expect(two.map((c) => run.marks[c]), [9, 9]);
      run.undoNative();
      expect(two.map((c) => run.marks[c]), [null, null]);
      for (final item in witness.entries) {
        for (final c in item.value) {
          run.selectBoardPoint(run.cellRect(c).center);
        }
        final digit = '${item.key}';
        if (!run.gates.contains(digit)) run.nextPage();
        cross(run, run.gates.indexOf(digit));
      }
      expect(run.status, 1);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test('Tents leaves trees fixed and can mark a whole grass strip in one reversible move', () async {
    final run =
        await loadSudokuArea(NativeRouteBoardKind.tents) as TentsAreaRoad
          ..resume();
    expect(run.columns, 8);
    expect(run.rows, 8);
    final pitches = tentsWitness(run);
    expect(pitches, hasLength(run.trees));
    final first = run.editable.firstWhere(
      (c) => c % run.columns < run.columns - 1 && run.editable.contains(c + 1),
    );
    run.changeTool();
    for (final c in [first, first + 1]) {
      run.selectBoardPoint(run.cellRect(c).center);
    }
    cross(run, 1);
    expect(run.moves, 1);
    expect([run.marks[first], run.marks[first + 1]], [2, 2]);
    run.undoNative();
    expect(run.marks, isEmpty);
    run.changeTool();
    for (final c in pitches) {
      run.selectBoardPoint(run.cellRect(c).center);
      cross(run, 0);
    }
    expect(run.status, 1);
    expect(run.phase, RunnerPhase.passed);
  });

  test(
    'Rectangles commits or erases a real area including a 1×1 rectangle',
    () async {
      final run = await loadSudokuArea(
        NativeRouteBoardKind.rectangles,
      ) as RectangleAreaRoad..resume();
      expect(run.columns, 7);
      expect(run.rows, 7);
      final rectangles = rectangleWitness(run);
      void stage(int start, int end) {
        run.selectBoardPoint(run.cellRect(start).center);
        run.selectBoardPoint(run.cellRect(end).center);
      }

      stage(0, 0);
      expect(run.staged!.size, run.cellRect(0).size);
      expect(run.moves, 0);
      cross(run, 1);
      expect(run.moves, 1);
      stage(0, 0);
      expect(run.canAim(2), isFalse);
      // The original erase drag clears internal edges, never the perimeter.
      run.clearArea();
      stage(0, run.columns + 1);
      cross(run, 2);
      expect(run.moves, 2);
      for (final (from, to) in rectangles) {
        stage(from, to);
        cross(run, 1);
        if (run.status > 0) {
          break; // Adjacent rectangles can supply the last outline.
        }
      }
      expect(run.status, 1);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test('Palisade keeps outer edges fixed and submits each source fence only by crossing', () async {
    final run =
        await loadSudokuArea(NativeRouteBoardKind.palisade) as PalisadeAreaRoad
          ..resume();
    expect(run.task.params, '5x5n5');
    expect(fenceWitness(run), isNotEmpty);
    run.selectBoardPoint(run.cellRect(0).center);
    expect(run.canAim(run.slots.indexOf(GridRoadDirection.west)), isFalse);
    expect(fenceColour(run, run.frame, 0, GridRoadDirection.east), 3);
    run.changeTool();
    cross(run, run.slots.indexOf(GridRoadDirection.east));
    expect(fenceColour(run, run.frame, 0, GridRoadDirection.east), 4);
    run.undoNative();
    expect(fenceColour(run, run.frame, 0, GridRoadDirection.east), 3);
    run.changeTool();
    for (final (cell, d) in fenceWitness(run)) {
      run.selectBoardPoint(run.cellRect(cell).center);
      cross(run, run.slots.indexOf(d));
      if (run.status > 0) break;
    }
    expect(run.status, 1);
    expect(run.phase, RunnerPhase.passed);
  });
}
