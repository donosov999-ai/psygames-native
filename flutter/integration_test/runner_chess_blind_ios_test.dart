import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/chess_blind/game.dart';
import 'package:psygames_flutter/games/chess_common/board.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/chess_blind_road_hud.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Blindfold Board: masked move and all native answer crossings', (
    tester,
  ) async {
    await openPilot(tester, 'chess-blind', waitForSteering: false);
    final hud = find.byType(ChessBlindRoadHud);
    await until(tester, hud);
    final run = tester.widget<ChessBlindRoadHud>(hud).run;
    final board = find.byType(ChessBoardView);
    expect(find.byType(Road3d), findsOneWidget);
    expect(tester.widget<ChessBoardView>(board).masked, isFalse);
    expect(key('runner-pilot-lane-1'), findsNothing);
    await seek(tester, run, () => run.highlightedTo != null);
    expect(run.source.phase, ChessBlindPhase.blind);
    expect(tester.widget<ChessBoardView>(board).masked, isTrue);
    expect(tester.widget<ChessBoardView>(board).revealed, isEmpty);
    await seek(tester, run, () => run.source.phase == ChessBlindPhase.quiz);
    expect(run.shownMoves, 1);
    for (var i = 0; i < run.possible; i++) {
      final square = run.source.pendingSquares.last;
      await tap(tester, 'runner-blind-cell-$square');
      final q = run.source.current!;
      expect(q.sq, square);
      final correct = q.options.indexOf('${q.type}${q.white ? 'w' : 'b'}');
      final answer = i == 0 ? (correct + 1) % q.options.length : correct;
      await tap(tester, 'runner-blind-bank-${answer ~/ 3}');
      expect(tester.widget<ChessBoardView>(board).revealed, isEmpty);
      await drive(tester, run, answer % 3, realtime: i == 0);
      expect(key('runner-blind-reveal'), findsOneWidget);
      expect(tester.widget<ChessBoardView>(board).revealed, {square});
      await seek(
        tester,
        run,
        () => run.reveal == null || run.phase == RunnerPhase.passed,
      );
    }
    await result(tester);
    expect(run.source.errors, 1);
    expect(run.source.right, run.possible - 1);
    expect(key('runner-blind-result'), findsOneWidget);
  });
}
