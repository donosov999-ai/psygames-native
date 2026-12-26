import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_native_route_board_test.dart' show freshEngine, withReference;
import 'runner_reading_test.dart' show cross;

typedef GridMove = ({int cell, GridRoadDirection? side});

Future<GridPortsRouteRunner> openGrid(NativeRouteBoardKind kind) async {
  final task = await NativeRouteBoardRunner.loadTask(kind);
  final engine = freshEngine();
  return switch (kind) {
    NativeRouteBoardKind.galaxies => GalaxiesRouteRunner(task, engine),
    NativeRouteBoardKind.pearl => PearlRouteRunner(task, engine),
    NativeRouteBoardKind.bridges => BridgesRouteRunner(task, engine),
    NativeRouteBoardKind.tracks => TracksRouteRunner(task, engine),
    _ => throw ArgumentError.value(kind),
  };
}

GridRoadDirection directionFor(int x, int y) =>
    GridRoadDirection.values.singleWhere(
      (direction) => direction.dx == x.sign && direction.dy == y.sign,
    );

List<GridMove> winningGates(GridPortsRouteRunner run) {
  final solved = withReference(run, (engine) => engine.saveGame()!);
  final solution = solved
      .split('\n')
      .lastWhere((row) => row.startsWith('SOLVE   :'));
  final moves = <GridMove>[];
  final usedEdges = <(int, int)>{};
  void addEdge(
    int x,
    int y,
    GridRoadDirection side, {
    bool deduplicate = false,
  }) {
    final cell = y * run.columns + x;
    if (deduplicate) {
      final next = run.neighbour(cell, side);
      if (next == null) return; // fixed terminal outside the board
      final edge = cell < next ? (cell, next) : (next, cell);
      if (!usedEdges.add(edge)) return;
    }
    moves.add((cell: cell, side: side));
  }

  switch (run.kind) {
    case NativeRouteBoardKind.galaxies:
      for (final match in RegExp(r'E(\d+),(\d+)').allMatches(solution)) {
        final x = int.parse(match[1]!);
        final y = int.parse(match[2]!);
        if (x.isEven && x > 0 && x < run.columns * 2 && y.isOdd) {
          addEdge(x ~/ 2 - 1, y ~/ 2, GridRoadDirection.east);
        } else if (y.isEven && y > 0 && y < run.rows * 2 && x.isOdd) {
          addEdge(x ~/ 2, y ~/ 2 - 1, GridRoadDirection.south);
        }
      }
    case NativeRouteBoardKind.pearl:
      const sides = {
        1: GridRoadDirection.east,
        2: GridRoadDirection.north,
        4: GridRoadDirection.west,
        8: GridRoadDirection.south,
      };
      for (final match in RegExp(r'R(\d+),(\d+),(\d+)').allMatches(solution)) {
        final mask = int.parse(match[1]!);
        for (final entry in sides.entries) {
          if ((mask & entry.key) == 0) continue;
          addEdge(
            int.parse(match[2]!),
            int.parse(match[3]!),
            entry.value,
            deduplicate: true,
          );
        }
      }
    case NativeRouteBoardKind.bridges:
      for (final match in RegExp(
        r'L(\d+),(\d+),(\d+),(\d+),([12])',
      ).allMatches(solution)) {
        final x = int.parse(match[1]!);
        final y = int.parse(match[2]!);
        final side = directionFor(
          int.parse(match[3]!) - x,
          int.parse(match[4]!) - y,
        );
        for (var bridge = 0; bridge < int.parse(match[5]!); bridge++) {
          addEdge(x, y, side);
        }
      }
    case NativeRouteBoardKind.tracks:
      const sides = {
        'R': GridRoadDirection.east,
        'U': GridRoadDirection.north,
        'L': GridRoadDirection.west,
        'D': GridRoadDirection.south,
      };
      for (final match in RegExp(
        r'T([RULD]),?(\d+),(\d+)',
      ).allMatches(solution)) {
        addEdge(
          int.parse(match[2]!),
          int.parse(match[3]!),
          sides[match[1]!]!,
          deduplicate: true,
        );
      }
    default:
      throw StateError('No reference decoder for ${run.kind}');
  }
  return moves;
}

void chooseGridMove(GridPortsRouteRunner run, GridMove move) {
  run.selectBoardPoint(run.cellRect(move.cell).center);
  expect(run.selection, move.cell);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (Platform.isIOS ||
        File('build/tatham/${TathamEngine.libraryName}').existsSync()) {
      return;
    }
    final build = await Process.run('bash', ['tool/build_tatham.sh']);
    expect(build.exitCode, 0, reason: '${build.stdout}\n${build.stderr}');
  });

  for (final kind in [
    NativeRouteBoardKind.galaxies,
    NativeRouteBoardKind.pearl,
    NativeRouteBoardKind.bridges,
    NativeRouteBoardKind.tracks,
  ]) {
    test(
      '${kind.mode}: first native board, actual directional gates and victory',
      () async {
        final run = await openGrid(kind)
          ..resume();
        expect(run.task.level, 1);
        expect(run.status, 0);
        expect(run.gates, everyElement('—'));
        final solution = winningGates(run);
        expect(solution, isNotEmpty);
        final first = solution.first;
        chooseGridMove(run, first);
        final targetLane = run.slots.indexOf(first.side);
        expect(run.canAim(targetLane), isTrue);
        cross(run, targetLane);
        expect(run.moves, 1);
        expect(run.takeCues().single.kind, RunnerCueKind.boardMove);
        final road = run.road.z;
        run.undoNative();
        expect(run.moves, 0);
        expect(run.road.z, road);
        for (final action in solution) {
          chooseGridMove(run, action);
          final lane = run.slots.indexOf(action.side);
          expect(run.canAim(lane), isTrue, reason: '$action on ${run.task.id}');
          cross(run, lane);
          if (run.status > 0) break;
        }
        expect(run.status, 1, reason: '${run.moves}/${solution.length} moves');
        expect(run.phase, RunnerPhase.passed);
      },
    );
  }

  test(
    'Pearl exclusion rejects overlapping line until cleared by the same tool',
    () async {
      final run =
          (await openGrid(NativeRouteBoardKind.pearl) as PearlRouteRunner)
            ..resume();
      final move = winningGates(run).first;
      chooseGridMove(run, move);
      final lane = run.slots.indexOf(move.side);
      run.changeTool();
      cross(run, lane);
      expect(run.moves, 1);
      run.takeCues();
      run.changeTool();
      cross(run, lane);
      expect(run.moves, 1);
      expect(run.takeCues().single.kind, RunnerCueKind.gateWrong);
      run.changeTool();
      cross(run, lane);
      expect(run.moves, 2);
      run.changeTool();
      cross(run, lane);
      expect(run.moves, 3);
    },
  );

  test(
    'Bridge repeated passage creates a double bridge in the native board',
    () async {
      final run =
          (await openGrid(NativeRouteBoardKind.bridges) as BridgesRouteRunner)
            ..resume();
      final solution = winningGates(run);
      final double = solution.firstWhere(
        (action) => solution.where((x) => x == action).length == 2,
      );
      chooseGridMove(run, double);
      cross(run, run.slots.indexOf(double.side));
      cross(run, run.slots.indexOf(double.side));
      expect(
        run.snapshot
            .split('\n')
            .lastWhere((line) => line.startsWith('MOVE    :')),
        endsWith(',2'),
      );
      cross(run, run.slots.indexOf(double.side));
      expect(
        run.snapshot
            .split('\n')
            .lastWhere((line) => line.startsWith('MOVE    :')),
        endsWith(',0'),
      );
    },
  );

  test('new launch cards are bundled in both languages', () async {
    for (final locale in ['ru', 'en']) {
      await L.load(locale);
      for (final key in [
        'runnerGalaxiesPath',
        'runnerPearlPath',
        'runnerBridgesPath',
        'runnerTracksPath',
      ]) {
        expect(L.t(key), isNot(key));
        expect(L.t('${key}Desc'), isNot('${key}Desc'));
      }
    }
  });
}
