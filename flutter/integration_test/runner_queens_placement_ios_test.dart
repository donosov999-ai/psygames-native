import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/knights_queens/game.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/queens_placement_road_hud.dart';

import '../test/runner_queens_placement_test.dart' show badQueenSquare;
import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Queens: authentic boards, real row-gate placement, recovery and full win',
    (tester) async {
      await openPilot(tester, 'knights-queens', waitForSteering: false);
      final hud = find.byType(QueensPlacementRoadHud);
      await until(tester, hud);
      final run = tester.widget<QueensPlacementRoadHud>(hud).run;
      expect(find.byType(Road3d), findsOneWidget);
      Future<void> toggle(int cell, {bool realtime = false}) async {
        await tap(tester, 'runner-queens-cell-$cell');
        await drive(tester, run, cell % run.columnCount, realtime: realtime);
      }

      final bad = badQueenSquare(run);
      await toggle(bad, realtime: true);
      expect(run.source.board.placed, [bad]);
      await tap(tester, 'runner-queens-mistake');
      expect(run.source.mistakeCell, bad);
      await toggle(bad);
      expect(run.source.board.placed, isEmpty);
      for (var i = 0; i < 5; i++) {
        final board = run.source.board;
        for (final cell in board.solutions.first.difference(board.givens)) {
          await toggle(cell);
        }
        expect(run.source.verdict, KqVerdict.solved);
        await seek(
          tester,
          run,
          () => run.source.step == i + 1 || run.phase == RunnerPhase.passed,
        );
      }
      await result(tester);
      expect(key('runner-queens-result'), findsOneWidget);
      expect(run.source.result!.solved, 5);
      expect(run.score, 4);
    },
  );
}
