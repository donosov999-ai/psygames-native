import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/board_path_runner.dart';
import 'package:psygames_flutter/games/runner/board_path_runner_hud.dart';
import 'package:psygames_flutter/games/traffic_jam/model.dart';

import '../test/runner_board_path_test.dart' show dotLane, lineLane;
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Traffic: steer a complete car move, undo, and get to the exit', (
    tester,
  ) async {
    final run = await open<TrafficPathRunner>(tester, 'traffic-jam');
    final original = run.board;
    expect(
      tester.widget<OutlinedButton>(key('runner-pilot-lane-4')).onPressed,
      isNull,
    );
    await drive(tester, run, 1, realtime: true);
    expect(run.board.positions[0], 1);
    await tester.tap(key('runner-traffic-undo'));
    await tester.pump();
    expect(run.board.key, original.key);
    for (final move in tjSolve(original)) {
      await tester.tap(key('runner-traffic-car-${move.car}').hitTestable());
      await tester.pump();
      await drive(tester, run, run.laneMoves.indexOf(move));
    }
    expect(run.board.solved, isTrue);
    await result(tester);
  });

  testWidgets('Dots: pick actual endpoints and steer all four lines', (
    tester,
  ) async {
    final run = await open<DotsPathRunner>(tester, 'dots-connect');
    expect(key('runner-dots-grid'), findsOneWidget);
    for (final (i, pair) in run.level.pairs.indexed) {
      final path = run.level.solution[pair.id]!;
      final start = path.first;
      await tester.tap(
        key('runner-dots-cell-${start.row}-${start.col}').hitTestable(),
      );
      await tester.pump();
      for (final (j, cell) in path.skip(1).indexed) {
        await drive(
          tester,
          run,
          dotLane(run, cell),
          realtime: i == 0 && j == 0,
        );
      }
      expect(run.game.paths[pair.id], path);
    }
    expect(run.score, 25);
    await result(tester);
  });

  testWidgets(
    'One Line: select the start with a gate and trace the full graph',
    (tester) async {
      final run = await open<OneLinePathRunner>(tester, 'one-line');
      expect(key('runner-one-line-graph'), findsOneWidget);
      for (final (i, vertex) in run.level.solutionVertexIds.indexed) {
        await drive(tester, run, lineLane(run, vertex), realtime: i == 0);
      }
      expect(run.score, 7);
      expect(run.game.trail, run.level.solutionEdgeIds);
      await result(tester);
    },
  );

  testWidgets(
    'Chain: all six physical gates fit and a wrong gate does not advance the chain',
    (tester) async {
      final run = await open<TrailMakingPathRunner>(tester, 'trail-making');
      expect(key('runner-chain-map'), findsOneWidget);
      for (var i = 0; i < 6; i++) {
        expect(key('runner-pilot-lane-$i').hitTestable(), findsOneWidget);
      }
      await drive(tester, run, run.laneNodes.indexOf(5), realtime: true);
      expect(run.game.errors, 1);
      expect(run.score, 0);
      for (var index = 0; index < 6; index++) {
        await drive(tester, run, run.laneNodes.indexOf(index));
      }
      expect(run.score, 6);
      expect(run.elapsed, lessThanOrEqualTo(16));
      await result(tester);
    },
  );
}
