import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/navigator/board.dart' show NavigatorMap;
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/runner/board_path_runner.dart';
import 'package:psygames_flutter/games/runner/board_path_runner_hud.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/navigator_route_runner.dart';

import '../test/runner_native_route_board_test.dart'
    show loopMoves, navLanes, slantMoves, slideMoves;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<T> open<T extends BoardPathRunner>(
  WidgetTester tester,
  String slug,
) async {
  await openPilot(tester, slug);
  final hud = find.byType(BoardPathRunnerHud);
  await until(tester, hud);
  return tester.widget<BoardPathRunnerHud>(hud).run as T;
}

Future<void> pick(
  WidgetTester tester,
  NativeRouteBoardRunner run,
  Offset point,
) async {
  final board = key('runner-native-route-board').hitTestable();
  final bounds = tester.getRect(board);
  final view = PuzzleViewport.fit(bounds.size, run.size, run.viewport);
  final screen = bounds.topLeft + view.origin + point * view.scale;
  expect(bounds.contains(screen), isTrue, reason: '$point -> $screen');
  await tester.tapAt(screen);
  await tester.pump();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Navigator hides the source route after the departure gate', (
    tester,
  ) async {
    final run = await open<NavigatorRouteRunner>(tester, 'navigator');
    final map = key('runner-navigation-map');
    expect(tester.widget<NavigatorMap>(map).showRoute, isTrue);
    await drive(tester, run, 1, realtime: true);
    expect(tester.widget<NavigatorMap>(map).showRoute, isFalse);
    for (final lane in navLanes(run)) {
      await drive(tester, run, lane);
    }
    expect(run.score, run.possible);
    expect(run.session.extraSteps, 0);
    await result(tester);
  });

  testWidgets(
    'Slide uses touch-selected warehouse blocks and native 3D destination gates',
    (tester) async {
      final run = await open<SlideRouteRunner>(tester, 'slide');
      final solution = slideMoves(run);
      for (final (i, (from, to)) in solution.indexed) {
        await pick(tester, run, run.art.cells[from].rect.center);
        expect(run.anchor, from);
        expect(run.destinations, contains(to));
        for (
          var n = 0;
          n < run.pageCount && !run.pageTargets.contains(to);
          n++
        ) {
          await tester.tap(key('runner-slide-next-page').hitTestable());
          await tester.pump();
        }
        final lane = run.pageTargets.indexOf(to);
        expect(lane, isNonNegative);
        await drive(tester, run, lane, realtime: i == 0);
        if (run.status > 0) break;
      }
      expect(run.status, 1);
      await result(tester);
    },
  );

  testWidgets(
    'Slant chooses real cells and solves the board through diagonal gates',
    (tester) async {
      final run = await open<SlantRouteRunner>(tester, 'slant');
      final solution = slantMoves(run);
      for (final (i, (cell, lane)) in solution.indexed) {
        await pick(tester, run, run.cellRect(cell).center);
        expect(run.selection, cell);
        await drive(tester, run, lane, realtime: i == 0);
      }
      expect(run.status, 1);
      expect(run.score, 25);
      await result(tester);
    },
  );

  testWidgets(
    'Loopy chooses real edges, marks and clears one, then completes the native loop',
    (tester) async {
      final run = await open<LoopyRouteRunner>(tester, 'loopy');
      final solution = loopMoves(run);
      final first = (run.edges.first.a + run.edges.first.b) / 2;
      await pick(tester, run, first);
      expect(run.selection, 0);
      await drive(tester, run, 1, realtime: true);
      expect(run.edgeStates[0], 1);
      await pick(tester, run, first);
      await drive(tester, run, 2);
      expect(run.edgeStates[0], 2);
      for (final i in solution) {
        final edge = run.edges[i];
        await pick(tester, run, (edge.a + edge.b) / 2);
        expect(run.selection, i);
        await drive(tester, run, 0);
        if (run.status > 0) break;
      }
      expect(run.status, 1);
      await result(tester);
    },
  );
}
