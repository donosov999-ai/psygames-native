import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import '../test/runner_sudoku_marks_test.dart'
    show markPilots, markWitness, stripStart;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_geometry_actions_ios_test.dart' show pick;
import 'runner_sudoku_areas_ios_test.dart' show open, press;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final entry in markPilots.entries) {
    testWidgets(
      '${entry.value.mode}: gates play the native board through to a win',
      (tester) async {
        final run = await open<SudokuCellRoad>(tester, entry.key);
        expect(run.kind, entry.value);
        final witness = markWitness(run);
        expect(witness, isNotEmpty);

        Future<void> choose(int c) => pick(tester, run, run.cellRect(c).center);
        Future<void> undo() async {
          await press(tester, 'runner-native-route-undo');
          expect(run.phase, RunnerPhase.running);
        }

        if (run is RangeMarkRoad || run is LightUpMarkRoad) {
          final c = List.generate(
            run.area,
            (i) => i,
          ).firstWhere((c) => !run.editable.contains(c));
          await choose(c);
          expect(run.selection, isNull);
        }
        if (run is NonogramMarkRoad) {
          final c = stripStart(run);
          await press(tester, 'runner-native-route-tool');
          expect(find.text(L.t('runnerNonogramStrip')), findsOneWidget);
          await choose(c);
          await choose(c + 1);
          expect(run.staged, [c, c + 1]);
          expect(run.moves, 0);
          await drive(tester, run, 0, realtime: true);
          expect([run.marks[c], run.marks[c + 1]], [1, 1]);
          await choose(c);
          await choose(c + 1);
          await drive(tester, run, 2);
          expect([run.marks[c], run.marks[c + 1]], [null, null]);
          await undo();
          await undo();
          await press(tester, 'runner-native-route-tool');
        } else if (run is MagnetPairRoad) {
          final a = run.partner.keys.firstWhere((c) => c < run.partner[c]!);
          final b = run.partner[a]!;
          await choose(b);
          expect(run.selection, a);
          await drive(tester, run, 1, realtime: true);
          expect([run.marks[a], run.marks[b]], [2, 1]);
          await undo();
        } else {
          final (c, lane) = witness.first;
          await choose(c);
          expect(run.moves, 0);
          await drive(
            tester,
            run,
            run is LightUpMarkRoad ? 1 : lane,
            realtime: true,
          );
          if (run is LightUpMarkRoad) expect(run.marks[c], 2);
          await undo();
        }
        expect(run.moves, 0);
        for (final (c, lane) in witness) {
          await choose(c);
          await drive(tester, run, lane);
          if (run.status > 0) break;
        }
        expect(run.status, 1);
        expect(
          run.snapshot,
          isNot(contains(RegExp(r'^SOLVE\s*:', multiLine: true))),
        );
        await result(tester);
      },
    );
  }
}
