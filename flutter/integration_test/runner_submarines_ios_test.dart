import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/submarines_road_hud.dart';

import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Sea Battle: covered sea, real checks, result reveals fleet', (
    tester,
  ) async {
    await openPilot(tester, 'submarines', waitForSteering: false);
    final hud = find.byType(SubmarinesRoadHud);
    await until(tester, hud);
    final run = tester.widget<SubmarinesRoadHud>(hud).run;
    expect(find.byType(Road3d), findsOneWidget);
    expect(find.byIcon(Icons.directions_boat_filled), findsNothing);
    expect(find.byIcon(Icons.directions_boat_outlined), findsNothing);
    for (var i = 0; i < 36; i++) {
      expect(key('runner-sea-cell-$i'), findsOneWidget);
    }

    Future<void> fire(int row, int col, {bool realtime = false}) async {
      await tap(tester, 'runner-sea-bank-$row-${col ~/ 3}');
      await drive(tester, run, col % 3, realtime: realtime);
    }

    final occupied = run.board.sea.ships.values.expand((hull) => hull).toSet();
    final (r, c) = [
      for (var row = 0; row < 6; row++)
        for (var col = 0; col < 6; col++)
          if (!occupied.contains((row, col))) (row, col),
    ].first;
    await fire(r, c, realtime: true);
    expect(run.board.sea.shots[(r, c)], isFalse);
    expect(run.canAim(c % 3), isFalse);
    for (final (row, col) in occupied) {
      await fire(row, col);
    }
    await result(tester);
    expect(run.board.sea.sunk, hasLength(2));
    expect(run.shots, 6);
    expect(key('runner-sea-result'), findsOneWidget);
    expect(find.byIcon(Icons.directions_boat_filled), findsNWidgets(5));
  });
}
