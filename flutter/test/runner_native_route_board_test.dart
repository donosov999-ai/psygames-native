import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/navigator/geometry.dart';
import 'package:psygames_flutter/games/navigator/strings.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/solution_playback.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/navigator_route_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_reading_test.dart' show cross;

TathamEngine freshEngine() => TathamEngine.openPlatform(
  path: Platform.isIOS ? null : 'build/tatham/${TathamEngine.libraryName}',
);

Future<void> ensureTestEngine() async {
  if (Platform.isIOS ||
      File('build/tatham/${TathamEngine.libraryName}').existsSync()) {
    return;
  }
  final build = await Process.run('bash', ['tool/build_tatham.sh']);
  expect(build.exitCode, 0, reason: '${build.stdout}\n${build.stderr}');
}

List<int> navLanes(NavigatorRouteRunner run) => [
  for (final direction in run.session.round.routeDirections)
    NavigatorRouteRunner.directions.indexOf(
      rotateCardinal(direction, run.session.round.mapRotation),
    ),
];

T withReference<T>(NativeRouteBoardRunner run, T Function(TathamEngine) get) {
  final reference = freshEngine();
  return reference.withBoardPreserved(() {
    expect(reference.restoreGame(run.game, run.snapshot), isTrue);
    expect(reference.solve(), isTrue, reason: 'independent solved control');
    return get(reference);
  });
}

List<(int, int)> slideMoves(SlideRouteRunner run) =>
    withReference(run, (reference) {
      expect(playSolutionPath(reference, 'Slide'), isNotEmpty);
      expect(reference.status, 1);
      return [
        for (final match in RegExp(
          r'^MOVE\s*:\d+:M(\d+)-(\d+)$',
          multiLine: true,
        ).allMatches(reference.saveGame()!))
          (int.parse(match[1]!), int.parse(match[2]!)),
      ];
    });

List<(int, int)> slantMoves(SlantRouteRunner run) =>
    withReference(run, (reference) {
      expect(reference.status, 1);
      final line = reference
          .saveGame()!
          .split('\n')
          .lastWhere((r) => r.startsWith('SOLVE   :'));
      return [
        for (final match in RegExp(r'([/\\])(\d+),(\d+)').allMatches(line))
          (
            int.parse(match[3]!) * run.columns + int.parse(match[2]!),
            match[1] == '/' ? 2 : 0,
          ),
      ];
    });

List<int> loopMoves(LoopyRouteRunner run) => withReference(run, (reference) {
  expect(reference.status, 1);
  final frame = PuzzleFrame.parse(reference.draw());
  final segments = frame.ops.whereType<OpLine>().where(
    (line) => line.colour == 1 || line.colour == 3,
  );
  bool matches(Offset p, Offset q) => (p - q).distance <= 1.2;
  return [
    for (final (index, edge) in run.edges.indexed)
      if (segments.any((segment) {
        final a = Offset(segment.x1.toDouble(), segment.y1.toDouble());
        final b = Offset(segment.x2.toDouble(), segment.y2.toDouble());
        return (matches(a, edge.a) && matches(b, edge.b)) ||
            (matches(b, edge.a) && matches(a, edge.b));
      }))
        index,
  ];
});

int slideLane(SlideRouteRunner run, int target) {
  expect(run.destinations, contains(target));
  for (var i = 0; i < run.pageCount; i++) {
    final lane = run.pageTargets.indexOf(target);
    if (lane >= 0) return lane;
    run.nextPage();
  }
  throw StateError('Unreachable gate $target');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureTestEngine);

  for (final mustFail in [false, true]) {
    test(
      'Navigator keeps the source route and its accuracy threshold ($mustFail)',
      () async {
        final run = NavigatorRouteRunner(
          await NavigatorStrings.load(locale: 'ru'),
        )..resume();
        expect(run.showingRoute, isTrue);
        expect(run.session.config.seed, 'navigator-1');
        cross(run, 1);
        expect(run.showingRoute, isFalse);
        final route = navLanes(run);
        final wrong = (route.first + 1) % 4;
        final before = run.session.currentCell;
        for (var i = 0; i < (mustFail ? 1 : 0); i++) {
          cross(run, wrong);
          expect(run.session.currentCell, before);
          expect(run.score, 0);
        }
        for (final lane in route) {
          cross(run, lane);
        }
        expect(run.score, run.possible);
        expect(run.phase, mustFail ? RunnerPhase.missed : RunnerPhase.passed);
      },
    );
  }

  test('Slide follows the native solution only through actual drags and supports undo', () async {
    final run = SlideRouteRunner(
      await NativeRouteBoardRunner.loadTask(NativeRouteBoardKind.slide),
      freshEngine(),
    )..resume();
    expect(run.task.seed, 1109544090);
    final initial = run.snapshot;
    final solution = slideMoves(run);
    expect(solution, isNotEmpty);
    final (from, to) = solution.first;
    run.selectBoardPoint(run.art.cells[from].rect.center);
    expect(run.anchor, from);
    final lane = slideLane(run, to);
    cross(run, lane);
    expect(run.moves, 1);
    final z = run.road.z;
    run.undoNative();
    expect(run.moves, 0);
    expect(run.road.z, z);
    expect(
      run.snapshot.split('\n').where((r) => r.startsWith('DESC')).single,
      initial.split('\n').where((r) => r.startsWith('DESC')).single,
    );
    for (final (a, b) in solution) {
      run.selectBoardPoint(run.art.cells[a].rect.center);
      expect(run.anchor, a);
      cross(run, slideLane(run, b));
      if (run.status > 0) break;
    }
    expect(run.phase, RunnerPhase.passed);
    expect(run.status, 1);
  });

  test('Slant sets or clears the selected cell with native input and completes all clues', () async {
    final run = SlantRouteRunner(
      await NativeRouteBoardRunner.loadTask(NativeRouteBoardKind.slant),
      freshEngine(),
    )..resume();
    final solution = slantMoves(run);
    expect(solution, hasLength(25));
    run.selectBoardPoint(run.cellRect(0).center);
    cross(run, 0);
    expect(run.diagonals[0], 0);
    run.selectBoardPoint(run.cellRect(0).center);
    cross(run, 1);
    expect(run.diagonals[0], 1);
    for (final (cell, lane) in solution) {
      run.selectBoardPoint(run.cellRect(cell).center);
      cross(run, lane);
    }
    expect(run.status, 1);
    expect(run.phase, RunnerPhase.passed);
  });

  test(
    'Loopy native include, exclude, erase and an entire closed loop',
    () async {
      final run = LoopyRouteRunner(
        await NativeRouteBoardRunner.loadTask(NativeRouteBoardKind.loopy),
        freshEngine(),
      )..resume();
      expect(run.edges, hasLength(112));
      final solution = loopMoves(run);
      expect(solution.length, greaterThan(12));
      final fixtureEdge = run.edges.first;
      final first = (fixtureEdge.a + fixtureEdge.b) / 2;
      run.selectBoardPoint(first);
      cross(run, 1);
      expect(run.edgeStates[0], 1);
      run.selectBoardPoint(first);
      cross(run, 2);
      expect(run.edgeStates[0], 2);
      for (final i in solution) {
        final edge = run.edges[i];
        run.selectBoardPoint((edge.a + edge.b) / 2);
        cross(run, 0);
        expect(run.edgeStates[i], 0);
        if (run.status > 0) break;
      }
      expect(run.status, 1);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test(
    'route board and navigator copy exists in the bundled languages',
    () async {
      for (final locale in ['ru', 'en']) {
        await L.load(locale);
        for (final key in [
          'runnerRouteNavigator',
          'runnerSlidePath',
          'runnerSlantPath',
          'runnerLoopyPath',
        ]) {
          expect(L.t(key), isNot(key));
          expect(L.t('${key}Desc'), isNot('${key}Desc'));
        }
      }
    },
  );
}
