import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/spatial_lab_runner.dart';
import 'package:psygames_flutter/games/runner/spatial_lab_runner_hud.dart';
import 'package:psygames_flutter/games/spatial_lab/board.dart';
import 'package:psygames_flutter/games/spatial_lab/deal.dart';
import 'package:psygames_flutter/games/spatial_lab/screen.dart'
    show PipePainter;

import '../test/runner_spatial_lab_test.dart' show cellFor, detour, laneFor;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final mode in LabMode.values) {
    testWidgets('${mode.name}: visible native board and full 3D solve', (
      tester,
    ) async {
      await openPilot(tester, mode.name);
      final hud = find.byType(SpatialLabRunnerHud);
      await until(tester, hud);
      final SpatialLabRunner run = tester.widget<SpatialLabRunnerHud>(hud).run;
      final original = run.board;
      expect(key('runner-lab-board'), findsOneWidget);
      final painter = find.descendant(
        of: key('runner-lab-board'),
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is PipePainter,
        ),
      );
      expect(painter, findsNWidgets(run.pipes ? 9 : 0));
      if (run.task.locked.isNotEmpty) {
        final locked = key('runner-lab-cell-${run.task.locked.first}');
        expect(tester.widget<InkWell>(locked).onTap, isNull);
      }
      final wrong = detour(run);
      await tester.tap(key('runner-lab-cell-${wrong.cell}').hitTestable());
      await tester.pump();
      expect(run.moves, 0);
      await drive(tester, run, wrong.lane, realtime: true);
      expect(run.board.cells, apply(original, wrong.command).cells);
      final z = run.road.z;
      await tester.tap(key('runner-lab-undo').hitTestable());
      await tester.pump();
      expect(run.board.cells, original.cells);
      expect(run.road.z, z);
      for (final move in run.task.solution) {
        final target = key('runner-lab-cell-${cellFor(run, move)}');
        await tester.tap(target.hitTestable());
        await tester.pump();
        await drive(tester, run, laneFor(run, move));
      }
      expect(run.score, 9);
      if (run.pipes) expect(run.leaks, 0);
      await result(tester);
    });
  }
}
