import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/find_move_road_hud.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/scholars_mate/screen.dart'
    show scholarsSquareIndex;

import '../test/runner_find_move_test.dart' show laneFor;
import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Find Move: real tactics and late hint, complete through 3D gates',
    (tester) async {
      await openPilot(tester, 'find-move', waitForSteering: false);
      final hud = find.byType(FindMoveRoadHud);
      await until(tester, hud);
      final run = tester.widget<FindMoveRoadHud>(hud).run;
      expect(find.byType(Road3d), findsOneWidget);
      expect(key('runner-find-move-hint'), findsNothing);
      await seek(tester, run, () => run.canHint, steps: 4200);
      await tap(tester, 'runner-find-move-hint');
      expect(run.source.hintSquare, isNotNull);
      var realtime = true;
      for (var puzzle = 0; puzzle < 5; puzzle++) {
        while (run.source.verdict == null) {
          final move = run.source.puzzle.line[run.source.moveIndex * 2];
          final from = scholarsSquareIndex(
            move.substring(0, 2),
            whiteBottom: run.whiteBottom,
          );
          final dest = move.substring(2, 4);
          await tap(tester, 'runner-find-move-cell-$from');
          for (var i = 0; i < run.pages && laneFor(run, dest) < 0; i++) {
            await tap(tester, 'runner-find-move-page');
          }
          await drive(tester, run, laneFor(run, dest), realtime: realtime);
          realtime = false;
          if (move.length > 4) {
            await drive(tester, run, run.source.promotion.indexOf(move));
          }
        }
        expect(run.source.verdict!.ok, isTrue);
        expect(key('runner-find-move-verdict'), findsOneWidget);
        await seek(
          tester,
          run,
          () =>
              run.source.step == puzzle + 1 || run.phase == RunnerPhase.passed,
        );
      }
      await result(tester);
      expect(run.source.result!.solved, 5);
      expect(run.source.result!.clean, 4);
      expect(key('runner-find-move-result'), findsOneWidget);
    },
  );
}
