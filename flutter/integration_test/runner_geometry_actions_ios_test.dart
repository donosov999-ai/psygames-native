import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/runner/board_path_runner_hud.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';

import '../test/runner_geometry_actions_test.dart'
    show blackBoxTargets, cubeWitness, untangleTargets;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<T> open<T extends NativeRouteBoardRunner>(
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
  final bounds = tester.getRect(key('runner-native-route-board').hitTestable());
  final view = PuzzleViewport.fit(bounds.size, run.size, run.viewport);
  final screen = bounds.topLeft + view.origin + point * view.scale;
  expect(bounds.contains(screen), isTrue);
  await tester.tapAt(screen);
  await tester.pump();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Untangle: cancel a staged drag, then follow gates to victory', (
    tester,
  ) async {
    final run = await open<UntangleRouteRunner>(tester, 'untangle');
    final targets = untangleTargets(run);
    await pick(tester, run, run.vertices.first);
    await pick(tester, run, targets.first);
    await tester.tap(key('runner-untangle-clear').hitTestable());
    await tester.pump();
    expect(run.destination, isNull);
    expect(run.moves, 0);
    for (final (i, target) in targets.indexed) {
      if (run.vertices[i] == target) continue;
      await pick(tester, run, run.vertices[i]);
      await pick(tester, run, target);
      await drive(tester, run, 1, realtime: run.moves == 0);
      if (run.status > 0) break;
    }
    expect(run.status, 1);
    await result(tester);
  });

  testWidgets('Cube: real arrow gates roll and finish the source board', (
    tester,
  ) async {
    final run = await open<CubeRouteRunner>(tester, 'cube');
    for (final (i, lane) in cubeWitness(run).indexed) {
      await drive(tester, run, lane, realtime: i == 0);
      expect(run.moves, i + 1);
    }
    expect(run.status, 1);
    await result(tester);
  });

  testWidgets('Black Box: touch an edge, cross a ray, mark and check balls', (
    tester,
  ) async {
    final run = await open<BlackBoxRouteRunner>(tester, 'black-box');
    final balls = blackBoxTargets(run);
    expect(balls, hasLength(3));
    await pick(tester, run, run.center(0, 1));
    expect(run.moves, 0);
    await drive(tester, run, 1, realtime: true);
    expect(run.moves, 1);
    for (final ball in balls) {
      await pick(tester, run, ball);
      await drive(tester, run, 0);
    }
    expect(find.text('● 3/3'), findsOneWidget);
    await drive(tester, run, 2);
    expect(run.status, 1);
    await result(tester);
  });
}
