import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/card_solitaire/klondike.dart';
import 'package:psygames_flutter/games/runner/klondike_road.dart';
import 'package:psygames_flutter/games/runner/klondike_road_hud.dart';

import '../test/runner_klondike_test.dart' show exactKlondike;
import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<int> stage(WidgetTester tester, KlondikeRoad run, KMove move) async {
  if (move.isDraw) return KlondikeRoad.stockLane;
  switch (move.source!) {
    case FromWaste():
      await tap(tester, 'klondike-waste');
    case FromFoundation(:final suit):
      await tap(tester, 'klondike-home-${suit.name}');
    case FromColumn(:final column, :final index):
      await tap(tester, 'runner-klondike-column-picker-$column');
      await tap(tester, 'runner-klondike-pick-$column-$index');
  }
  expect(run.selected, move.source);
  switch (move.target!) {
    case ToFoundation():
      return KlondikeRoad.homeLane;
    case ToColumn(:final column):
      final page = column ~/ KlondikeRoad.columnsPerPage;
      if (run.page != page) await tap(tester, 'runner-klondike-page-$page');
      return 1 + column % KlondikeRoad.columnsPerPage;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Klondike: deal, stock, undo and all 52 cards by physical gates',
    (tester) async {
      await openPilot(tester, 'card-solitaire', waitForSteering: false);
      final hud = find.byType(KlondikeRoadHud);
      await until(tester, hud);
      final run = tester.widget<KlondikeRoadHud>(hud).run;
      final raw = run.game.copy();
      await tap(tester, 'klondike-stock');
      expect(run.game.stock.length, 24);
      await seek(tester, run, () => run.game.stock.length == 23);
      await tap(tester, 'runner-klondike-undo');
      expect(exactKlondike(run.game), exactKlondike(raw));
      expect(run.undos, 1);
      await tap(tester, 'runner-klondike-hint');
      expect(run.hints, 1);
      expect(exactKlondike(run.game), exactKlondike(raw));
      final solution = solveKlondike(raw);
      expect(solution.result, SolveResult.solved);
      for (final (i, action) in solution.path.indexed) {
        final lane = await stage(tester, run, action);
        expect(exactKlondike(run.game), exactKlondike(raw));
        raw.apply(action);
        await drive(tester, run, lane, realtime: i == 0);
        expect(exactKlondike(run.game), exactKlondike(raw));
      }
      expect(run.score, 52);
      await result(tester);
      expect(key('runner-klondike-result'), findsOneWidget);
    },
  );
}
