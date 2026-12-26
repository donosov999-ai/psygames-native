import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/faces_names/model.dart';
import 'package:psygames_flutter/games/memory_palace/model.dart';
import 'package:psygames_flutter/games/runner/mnemonic_route_hud.dart';
import 'package:psygames_flutter/games/runner/mnemonic_route_runner.dart';

import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<T> open<T extends MnemonicRouteRunner>(
  WidgetTester tester,
  String slug,
) async {
  await openPilot(tester, slug);
  final hud = find.byType(MnemonicRouteHud);
  await until(tester, hud);
  return tester.widget<MnemonicRouteHud>(hud).run as T;
}

Future<void> takeObject(
  WidgetTester tester,
  MemoryPalaceRunner run,
  String id,
) async {
  var lane = run.laneItems.indexWhere((item) => item.id == id);
  if (lane < 0) {
    final row = run.road.nextRow;
    await tester.tap(key('runner-palace-page').hitTestable());
    await tester.pump();
    expect(run.road.nextRow, row);
    lane = run.laneItems.indexWhere((item) => item.id == id);
  }
  expect(key('runner-palace-object-$id'), findsOneWidget);
  await drive(tester, run, lane);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Memory Palace: real study and object gates, full forward and reverse recall',
    (tester) async {
      final run = await open<MemoryPalaceRunner>(tester, 'memory-palace');
      for (var i = 0; i < 5; i++) {
        expect(key('runner-palace-landmark'), findsOneWidget);
        await drive(tester, run, 1, realtime: i == 0);
      }
      expect(run.session.phase, MemoryPalacePhase.place);
      // Use one object that initially appears on the second recall page.
      final pageTwo = run.session.round.recallCandidates
          .skip(4)
          .firstWhere(
            (item) => run.session.round.targetItems.any(
              (target) => target.id == item.id,
            ),
          );
      final placement = [
        pageTwo.id,
        for (final item in run.session.round.targetItems)
          if (item.id != pageTwo.id) item.id,
      ];
      for (final id in placement) {
        await takeObject(tester, run, id);
      }
      expect(run.session.phase, MemoryPalacePhase.study);
      await drive(tester, run, 1);
      for (final id in placement) {
        await takeObject(tester, run, id);
      }
      expect(run.session.phase, MemoryPalacePhase.transition);
      expect(
        key('runner-pilot-score'),
        findsNothing,
        reason: 'no score hint during recall',
      );
      await drive(tester, run, 1);
      for (final id in placement.reversed) {
        await takeObject(tester, run, id);
      }
      expect(run.score, 10);
      await result(tester);
    },
  );

  testWidgets(
    'Faces: native portraits, arithmetic gate and two separate name choices',
    (tester) async {
      final run = await open<FacesNamesRunner>(tester, 'faces-names');
      for (var i = 0; i < 2; i++) {
        expect(key('runner-faces-study-name'), findsOneWidget);
        expect(key('runner-faces-portrait-${run.profile!.id}'), findsOneWidget);
        await drive(tester, run, 1, realtime: i == 0);
      }
      expect(run.session.phase, FacesNamesPhase.interference);
      expect(key('runner-faces-sum'), findsOneWidget);
      final prompt = run.session.currentPrompt!;
      await drive(tester, run, prompt.options.indexOf(prompt.answer));
      for (var i = 0; i < 2; i++) {
        final trial = run.session.currentTrial!;
        expect(key('runner-faces-study-name'), findsNothing);
        for (final id in trial.recognitionPersonIds) {
          expect(key('runner-faces-portrait-$id'), findsOneWidget);
        }
        await drive(
          tester,
          run,
          trial.recognitionPersonIds.indexOf(trial.targetPersonId),
        );
        expect(run.session.phase, FacesNamesPhase.nameRecall);
        expect(
          key('runner-faces-portrait-${trial.targetPersonId}'),
          findsOneWidget,
        );
        await drive(
          tester,
          run,
          trial.namePersonIds.indexOf(trial.targetPersonId),
        );
      }
      expect(run.score, 4);
      expect(run.session.interferenceCorrect, 1);
      await result(tester);
    },
  );
}
