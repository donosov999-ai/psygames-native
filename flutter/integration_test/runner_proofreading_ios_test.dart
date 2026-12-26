import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/proofreading_road_hud.dart';

import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Proofreading: native road hits both banks, wrong and hint', (
    tester,
  ) async {
    await openPilot(tester, 'proofreading', waitForSteering: false);
    final hud = find.byType(ProofreadingRoadHud);
    await until(tester, hud);
    final run = tester.widget<ProofreadingRoadHud>(hud).run;
    expect(find.byType(Road3d), findsOneWidget);
    for (var i = 0; i < 64; i++) {
      expect(key('runner-proofreading-cell-$i'), findsOneWidget);
    }
    await tap(tester, 'runner-proofreading-hint');
    expect(run.source.hints, 1);
    expect(run.source.hintCell, isNotNull);

    Future<void> cross(int id, {bool realtime = false}) async {
      await tap(tester, 'runner-proofreading-bank-${id ~/ 8}-${(id % 8) ~/ 4}');
      await drive(tester, run, id % 4, realtime: realtime);
    }

    for (var half = 0; half < 2; half++) {
      final wrong = List<int>.generate(64, (i) => i).firstWhere(
        (id) =>
            (id % 8) ~/ 4 == half &&
            !run.source.grid.targetIndices.contains(id),
      );
      await cross(wrong, realtime: true);
    }
    expect(run.source.errors, 2);
    for (final target in run.source.grid.targetIndices) {
      await cross(target);
    }
    await result(tester);
    expect(run.phase, RunnerPhase.passed);
    expect(run.source.missed, 0);
    expect(key('runner-proofreading-result'), findsOneWidget);
  });
}
