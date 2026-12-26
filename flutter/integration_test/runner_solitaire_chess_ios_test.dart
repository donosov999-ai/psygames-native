import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/solitaire_chess_road_hud.dart';
import 'package:psygames_flutter/games/solitaire_chess/game.dart';
import 'package:psygames_flutter/games/solitaire_chess/puzzle.dart';

import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Solitaire Chess: native capture, retry and solve all five boards',
    (tester) async {
      await openPilot(tester, 'solitaire-chess', waitForSteering: false);
      final hud = find.byType(SolitaireChessRoadHud);
      await until(tester, hud);
      expect(find.byType(Road3d), findsOneWidget);
      final run = tester.widget<SolitaireChessRoadHud>(hud).run;
      final original = run.source.board;

      Future<void> capture({bool realtime = false}) async {
        final (from, to) = solitaireSolution(run.source.board).first;
        await tap(tester, 'runner-solitaire-cell-$from');
        await drive(
          tester,
          run,
          run.source.targets.indexOf(to),
          realtime: realtime,
        );
      }

      await capture(realtime: true);
      expect(run.source.board.count, 2);
      await tap(tester, 'runner-solitaire-retry');
      expect(run.source.board.code, original.code);
      expect(run.source.restarts, 1);
      for (var i = 0; i < 5; i++) {
        while (run.source.verdict == null) {
          await capture();
        }
        expect(run.source.verdict, SolitaireVerdict.solved);
        await seek(
          tester,
          run,
          () => run.source.step == i + 1 || run.phase == RunnerPhase.passed,
        );
      }
      await result(tester);
      expect(run.source.result!.solved, 5);
      expect(run.score, 4);
      expect(key('runner-solitaire-result'), findsOneWidget);
    },
  );
}
