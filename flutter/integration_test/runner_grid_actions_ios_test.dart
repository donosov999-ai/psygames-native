import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/runner/board_path_runner_hud.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';

import '../test/runner_grid_actions_test.dart' show winningGates, GridMove;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<void> pick(
  WidgetTester tester,
  GridPortsRouteRunner run,
  int cell,
) async {
  final board = key('runner-native-route-board').hitTestable();
  final bounds = tester.getRect(board);
  final view = PuzzleViewport.fit(bounds.size, run.size, run.viewport);
  final screen =
      bounds.topLeft + view.origin + run.cellRect(cell).center * view.scale;
  expect(bounds.contains(screen), isTrue);
  await tester.tapAt(screen);
  await tester.pump();
  expect(run.selection, cell);
}

Future<void> commit(
  WidgetTester tester,
  GridPortsRouteRunner run,
  GridMove step, {
  bool realtime = false,
}) async {
  await pick(tester, run, step.cell);
  final lane = run.slots.indexOf(step.side);
  expect(run.canAim(lane), isTrue, reason: '$step');
  await drive(tester, run, lane, realtime: realtime);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const entries = {
    'galaxies': NativeRouteBoardKind.galaxies,
    'pearl': NativeRouteBoardKind.pearl,
    'bridges': NativeRouteBoardKind.bridges,
    'train-tracks': NativeRouteBoardKind.tracks,
  };
  for (final entry in entries.entries) {
    testWidgets(
      '${entry.key}: touch an actual cell and solve its native board through the road',
      (tester) async {
        await openPilot(tester, entry.key);
        final hud = find.byType(BoardPathRunnerHud);
        await until(tester, hud);
        final run =
            tester.widget<BoardPathRunnerHud>(hud).run as GridPortsRouteRunner;
        expect(run.kind, entry.value);
        final reference = winningGates(run);
        expect(reference, isNotEmpty);
        await commit(tester, run, reference.first, realtime: true);
        expect(run.moves, 1);
        await tester.tap(key('runner-native-route-undo').hitTestable());
        await tester.pump();
        expect(run.moves, 0);
        if (run is PearlRouteRunner) {
          final tool = key('runner-native-route-tool').hitTestable();
          await tester.tap(tool);
          await tester.pump();
          expect(run.secondary, isTrue);
          await commit(tester, run, reference.first);
          expect(run.moves, 1);
          await commit(tester, run, reference.first);
          await tester.tap(tool);
          await tester.pump();
          expect(run.secondary, isFalse);
        }
        for (final step in reference) {
          await commit(tester, run, step);
          if (run.status > 0) break;
        }
        expect(run.status, 1);
        await result(tester);
      },
    );
  }
}
