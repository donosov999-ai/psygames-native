import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/board_path_runner_hud.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import '../test/runner_native_search_puzzles_test.dart'
    show dominoLane, dominoPairs, solvedMap, uncoloured;
import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_native_route_board_ios_test.dart' show pick;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<T> openPuzzle<T extends NativeRouteBoardRunner>(
  WidgetTester tester,
  String slug,
) async {
  await openPilot(tester, slug, waitForSteering: false);
  final hud = find.byType(BoardPathRunnerHud);
  await until(tester, hud);
  return tester.widget<BoardPathRunnerHud>(hud).run as T;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Map: pick a real region, ride with pigment, finish the original map',
    (tester) async {
      final run = await openPuzzle<MapColourRoad>(tester, 'map');
      final view = find.byType(Road3d);
      expect(view, findsOneWidget);
      expect(tester.widget<Road3d>(view).gateColors, run.roadColors);
      expect(key('runner-map-swatch-3'), findsOneWidget);
      final solved = solvedMap(run);
      final unknown = uncoloured(run);
      final position = run.road.nextRow;
      final moves = run.moves;
      await pick(tester, run, unknown);
      await tap(tester, 'runner-native-route-tool');
      await tap(tester, 'runner-pilot-lane-1');
      expect(tester.widget<Road3d>(view).avatarTint, run.roadColors[1]);
      expect(run.moves, moves);
      await seek(tester, run, () => run.road.nextRow == position + 1);
      expect(run.moves, moves + 1);
      expect(run.colourAt(unknown), 0);
      await tap(tester, 'runner-native-route-tool');
      await drive(tester, run, solved.colourAt(unknown)! - 2, realtime: true);

      for (final point in run.samples) {
        if (run.phase != RunnerPhase.running) break;
        final pigment = solved.colourAt(point)!;
        if (run.colourAt(point) == pigment) continue;
        await pick(tester, run, point);
        await drive(tester, run, pigment - 2);
      }
      await result(tester);
      expect(run.status, 1);
    },
  );

  testWidgets(
    'Dominosa: mark an edge, undo, then make the full set of source pairs',
    (tester) async {
      final run = await openPuzzle<DominoPairRoad>(tester, 'dominosa');
      final pairs = dominoPairs(run);
      expect(find.byType(Road3d), findsOneWidget);
      final (start, end) = pairs.first;
      final lane = dominoLane(run, start, end);
      await pick(tester, run, run.cellRect(start).center);
      await tap(tester, 'runner-native-route-tool');
      await drive(tester, run, lane, realtime: true);
      expect(run.moves, 1);
      await tap(tester, 'runner-native-route-undo');
      expect(run.moves, 0);
      await tap(tester, 'runner-native-route-tool');
      for (final (a, b) in pairs) {
        await pick(tester, run, run.cellRect(a).center);
        await drive(tester, run, dominoLane(run, a, b));
      }
      await result(tester);
      expect(run.moves, pairs.length);
      expect(run.status, 1);
    },
  );
}
