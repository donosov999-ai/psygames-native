import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/hub_roster.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'runner_native_route_board_test.dart'
    show ensureTestEngine, freshEngine, withReference;
import 'runner_reading_test.dart' show cross;

const markPilots = {
  'mosaic': NativeRouteBoardKind.mosaic,
  'nonogram': NativeRouteBoardKind.nonogram,
  'range': NativeRouteBoardKind.range,
  'light-up': NativeRouteBoardKind.lightUp,
  'magnets': NativeRouteBoardKind.magnets,
};

Future<SudokuCellRoad> loadMarks(NativeRouteBoardKind kind) async {
  final engine = freshEngine();
  final task = await NativeRouteBoardRunner.loadTask(kind, engine: engine);
  final original = resolveSteps(
    PuzzleModes.all[kind.mode]!,
    engine,
    engine.indexOf(kind.mode),
  ).first;
  expect(task.params, original.params);
  return switch (kind) {
    NativeRouteBoardKind.mosaic => MosaicMarkRoad(task, engine),
    NativeRouteBoardKind.nonogram => NonogramMarkRoad(task, engine),
    NativeRouteBoardKind.range => RangeMarkRoad(task, engine),
    NativeRouteBoardKind.lightUp => LightUpMarkRoad(task, engine),
    NativeRouteBoardKind.magnets => MagnetPairRoad(task, engine),
    _ => throw ArgumentError.value(kind),
  };
}

/// The solver runs on a separate saved board only in QA. A win in the
/// route is produced by ordinary gestures at gates, not by this move.
List<(int, int)> markWitness(SudokuCellRoad run) {
  final move = withReference(run, (ref) {
    expect(ref.status, 1);
    return RegExp(
      r'^SOLVE\s*:\d+:(.*)$',
      multiLine: true,
    ).firstMatch(ref.saveGame()!)![1]!;
  });
  return switch (run) {
    MosaicMarkRoad() => [
      for (var c = 0; c < run.area; c++)
        (
          c,
          int.parse(
                            move.substring(1 + (c ~/ 8) * 2, 3 + (c ~/ 8) * 2),
                            radix: 16,
                          ) >>
                          (7 - c % 8) &
                      1 ==
                  1
              ? 0
              : 1,
        ),
    ],
    NonogramMarkRoad() => [
      for (final c in run.editable) (c, move[c + 1] == '1' ? 0 : 1),
    ],
    RangeMarkRoad() => [
      for (final m in RegExp(r'([BW]),(\d+),(\d+)').allMatches(move))
        (
          int.parse(m[2]!) * run.columns + int.parse(m[3]!),
          m[1] == 'B' ? 0 : 1,
        ),
    ],
    LightUpMarkRoad() => [
      for (final m in RegExp(r'L(\d+),(\d+)').allMatches(move))
        (int.parse(m[2]!) * run.columns + int.parse(m[1]!), 0),
    ],
    MagnetPairRoad() => [
      for (final m in RegExp(r'([+.-])(\d+),(\d+)').allMatches(move))
        if (int.parse(m[3]!) * run.columns + int.parse(m[2]!) case final int c
            when c < run.partner[c]!)
          (c, m[1] == '+' ? 0 : (m[1] == '-' ? 1 : 2)),
    ],
    _ => throw ArgumentError.value(run.kind),
  };
}

int stripStart(NonogramMarkRoad run) => run.editable.firstWhere(
  (c) => c % run.columns < run.columns - 1 && run.editable.contains(c + 1),
);

void mark(SudokuCellRoad run, int cell, int lane) {
  run.selectBoardPoint(run.cellRect(cell).center);
  expect(
    run.canAim(lane),
    isTrue,
    reason: '${run.kind}: $cell via $lane (${run.gates})',
  );
  final before = run.moves;
  cross(run, lane);
  expect(run.moves, before + 1);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureTestEngine);

  test(
    'mark roads are distinct, flag-gated, and stay out of ordinary trails',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      final hub = HybridApp.native['/games/sudoku-hub']!(state) as HubScreen;
      for (final slug in markPilots.keys) {
        final route = '/games/$slug-runner';
        expect(HybridApp.native.containsKey(route), runnerPilotEnabled);
        expect(
          hub.additionalCards.any((card) => card.route == route),
          runnerPilotEnabled,
        );
        expect(HubTrailRoster.runnerPaths, contains(route));
      }
      expect(HybridApp.native, contains('/games/puzzles'));
    },
  );

  test('Nonogram paints and erases a strip with one real move each', () async {
    final run =
        await loadMarks(NativeRouteBoardKind.nonogram) as NonogramMarkRoad
          ..resume();
    final first = stripStart(run);
    run.changeTool();
    for (final cell in [first, first + 1]) {
      run.selectBoardPoint(run.cellRect(cell).center);
    }
    expect(run.staged, [first, first + 1]);
    expect(run.moves, 0);
    cross(run, 0);
    expect([run.marks[first], run.marks[first + 1]], [1, 1]);
    for (final cell in [first, first + 1]) {
      run.selectBoardPoint(run.cellRect(cell).center);
    }
    cross(run, 2);
    expect(run.moves, 2);
    expect([run.marks[first], run.marks[first + 1]], [null, null]);
    run.undoNative();
    expect([run.marks[first], run.marks[first + 1]], [1, 1]);
  });

  test('Magnets can place either polarity, neutral, and an exclusion on a whole pair', () async {
    final run = await loadMarks(NativeRouteBoardKind.magnets) as MagnetPairRoad
      ..resume();
    final a = run.partner.keys.firstWhere((c) => c < run.partner[c]!);
    final b = run.partner[a]!;
    mark(run, b, 1);
    expect([run.marks[a], run.marks[b]], [2, 1]);
    mark(run, a, 0);
    expect([run.marks[a], run.marks[b]], [1, 2]);
    mark(run, a, 4);
    expect([run.marks[a], run.marks[b]], [null, null]);
    mark(run, a, 2);
    expect([run.marks[a], run.marks[b]], [3, 3]);
    mark(run, a, 3);
    expect([run.marks[a], run.marks[b]], [4, 4]);
    mark(run, a, 4);
    expect([run.marks[a], run.marks[b]], [null, null]);
  });

  for (final kind in markPilots.values) {
    test(
      '${kind.mode} completes the whole original first board via crossings',
      () async {
        final run = await loadMarks(kind)
          ..resume();
        final witness = markWitness(run);
        expect(witness, isNotEmpty);
        if (run is RangeMarkRoad || run is LightUpMarkRoad) {
          final fixed = List.generate(
            run.area,
            (i) => i,
          ).firstWhere((c) => !run.editable.contains(c));
          run.selectBoardPoint(run.cellRect(fixed).center);
          expect(run.selection, isNull);
        }
        final (cell, lane) = witness.first;
        mark(run, cell, lane);
        run.undoNative();
        expect(run.moves, 0);
        for (final (c, l) in witness) {
          mark(run, c, l);
          if (run.status > 0) break;
        }
        expect(run.status, 1);
        expect(run.phase, RunnerPhase.passed);
        expect(
          run.snapshot,
          isNot(contains(RegExp(r'^SOLVE\s*:', multiLine: true))),
        );
      },
    );
  }
}
