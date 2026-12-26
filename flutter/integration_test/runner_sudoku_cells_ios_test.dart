import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/board_path_runner_hud.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';

import '../test/runner_sudoku_cells_test.dart'
    show sourceCellMoves, sudokuCellFirst;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_geometry_actions_ios_test.dart' show pick;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final kind in sudokuCellFirst.keys) {
    testWidgets(
      '${kind.mode}: touch a square, commit through 3D gates, undo and win',
      (tester) async {
        await openPilot(tester, kind.mode.toLowerCase());
        final hud = find.byType(BoardPathRunnerHud);
        await until(tester, hud);
        final run =
            tester.widget<BoardPathRunnerHud>(hud).run as SudokuCellRoad;
        expect(run.task.params, sudokuCellFirst[kind]);
        final winning = sourceCellMoves(run);
        Future<void> select(int cell) async {
          await pick(tester, run, run.cellRect(cell).center);
          expect(run.selection, cell);
        }

        final first = winning.entries.first;
        await select(first.key);
        expect(run.moves, 0);
        if (run is KeyedSudokuCellRoad) {
          await tester.tap(key('runner-native-route-tool').hitTestable());
          await tester.pump();
          expect(run.pencil, isTrue);
        }
        await drive(
          tester,
          run,
          run is SinglesCellRoad ? 1 : first.value,
          realtime: true,
        );
        expect(run.moves, 1);
        if (run is KeyedSudokuCellRoad) {
          expect(run.marks.containsKey(first.key), isFalse);
          await tester.tap(key('runner-native-route-tool').hitTestable());
          await tester.pump();
          expect(run.pencil, isFalse);
        }
        if (run is SinglesCellRoad) expect(run.marks[first.key], 2);
        await tester.tap(key('runner-native-route-undo').hitTestable());
        await tester.pump();
        expect(run.moves, 0);
        for (final e in winning.entries) {
          await select(e.key);
          await drive(tester, run, e.value);
          if (run.status > 0) break;
        }
        expect(run.status, 1);
        await result(tester);
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }
}
