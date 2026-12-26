import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import '../test/runner_native_chess_puzzles_test.dart'
    show inertiaPath, isAngled, minePath, pegPath, signpostPath;
import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_native_route_board_ios_test.dart' show pick;
import 'runner_native_search_puzzles_ios_test.dart' show openPuzzle;
import 'runner_pilot_native_test.dart' show key;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Pegs: board tap stages a native jump and the last peg wins', (
    tester,
  ) async {
    final run = await openPuzzle<PegJumpRoad>(tester, 'pegs');
    expect(find.byType(Road3d), findsOneWidget);
    final solution = pegPath(run);
    final (first, lane) = solution.first;
    final count = run.pegs.length;
    await pick(tester, run, run.cellRect(first).center);
    expect(run.pegs, hasLength(count));
    await drive(tester, run, lane, realtime: true);
    expect(run.pegs, hasLength(count - 1));
    await tap(tester, 'runner-native-route-undo');
    expect(run.pegs, hasLength(count));

    for (final (cell, lane) in solution) {
      await pick(tester, run, run.cellRect(cell).center);
      await drive(tester, run, lane);
    }
    await result(tester);
    expect(run.pegs, hasLength(1));
  });

  testWidgets('Signpost: real board links and removal until native victory', (
    tester,
  ) async {
    final run = await openPuzzle<SignpostLinkRoad>(tester, 'signpost');
    expect(find.byType(Road3d), findsOneWidget);
    final sequence = signpostPath(run);

    Future<void> link(int a, int b, {bool realtime = false}) async {
      await pick(tester, run, run.cellRect(a).center);
      await pick(tester, run, run.cellRect(b).center);
      expect(run.to, b);
      await drive(tester, run, 1, realtime: realtime);
    }

    await link(sequence[0], sequence[1], realtime: true);
    expect(run.moves, 1);
    await pick(tester, run, run.cellRect(sequence[0]).center);
    await drive(tester, run, 0);
    expect(run.moves, 2);
    for (
      var i = 1;
      i < sequence.length && run.phase == RunnerPhase.running;
      i++
    ) {
      await link(sequence[i - 1], sequence[i]);
    }
    await result(tester);
    expect(run.status, 1);
  });

  testWidgets(
    'Inertia: real diagonal motion, recover from a mine, collect every gem',
    (tester) async {
      final run = await openPuzzle<InertiaSlideRoad>(tester, 'inertia');
      final gems = run.gems;
      expect(find.byType(Road3d), findsOneWidget);
      final failure = minePath(run);
      final victory = inertiaPath(run);
      Future<void> move(int direction, {bool realtime = false}) async {
        if (isAngled(direction) != run.angled) {
          await tap(tester, 'runner-inertia-bank');
        }
        await drive(
          tester,
          run,
          run.directions.indexOf(direction),
          realtime: realtime,
        );
      }

      for (final (i, d) in failure.indexed) {
        await move(d, realtime: i == 0);
      }
      expect(run.dead, isTrue);
      expect(key('runner-inertia-status'), findsOneWidget);
      expect(List.generate(4, run.canAim), everyElement(false));
      for (var i = 0; i < failure.length; i++) {
        await tap(tester, 'runner-native-route-undo');
      }
      expect(run.dead, isFalse);
      expect(run.gems, gems);
      for (final d in victory) {
        if (run.phase == RunnerPhase.passed) break;
        await move(d);
      }
      await result(tester);
      expect(run.gems, 0);
    },
  );
}
