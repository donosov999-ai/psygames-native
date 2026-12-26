import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/inhibition/model.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/prl/model.dart';
import 'package:psygames_flutter/games/runner/attention_choice_runner.dart';
import 'package:psygames_flutter/games/runner/attention_stream_runner.dart';
import 'package:psygames_flutter/games/runner/followup_runner_hud.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/scenic_practice_runner.dart';
import 'package:psygames_flutter/games/wcst/model.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import '../test/runner_counting_new_test.dart' show tickCounting;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<T> open<T extends LanePilotRun>(WidgetTester tester, String slug) async {
  await openPilot(tester, slug, waitForSteering: false);
  final hud = find.byType(FollowupRunnerHud);
  await until(tester, hud);
  return tester.widget<FollowupRunnerHud>(hud).run as T;
}

/// Run the production fixed-step clock without one wall-clock wait per frame.
/// Route, rendered board, input hit testing and 3D crossing stay live.
Future<void> seek(
  WidgetTester tester,
  LanePilotRun run,
  bool Function() reached, {
  int steps = 1800,
}) async {
  for (var i = 0; i < steps && !reached(); i++) {
    run.advance(.008);
  }
  expect(reached(), isTrue);
  await tester.pump();
}

Future<void> drive(
  WidgetTester tester,
  LanePilotRun run,
  int lane, {
  bool realtime = false,
}) async {
  final previous = run.road.nextRow;
  final target = key('runner-pilot-lane-$lane').hitTestable();
  expect(target, findsOneWidget);
  await tester.tap(target);
  expect(run.road.nextRow, previous);
  if (realtime) {
    for (var frame = 0; frame < 20 && run.road.nextRow == previous; frame++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(run.road.nextRow, previous + 1);
  } else {
    await seek(tester, run, () => run.road.nextRow == previous + 1);
  }
}

Future<void> result(WidgetTester tester, {bool win = true}) async {
  await until(
    tester,
    find.text(L.t(win ? 'runnerPilotPassed' : 'runnerPilotMissed')),
  );
  expect(tester.takeException(), isNull);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Eye gym: real 3D guide, far focus, palming and full quiet completion',
    (tester) async {
      final run = await open<EyePracticeRunner>(tester, 'eye-gym');
      expect(key('runner-eye-step'), findsOneWidget);
      expect(key('runner-pilot-steering'), findsNothing);
      final road = find.byType(Road3d);
      expect(tester.widget<Road3d>(road).guided, isTrue);
      final first = tester.widget<Road3d>(road).guide;
      expect(first, isNotNull);
      // Observe a few seconds of the original warm-up path on the real display.
      for (var i = 0; i < 26; i++) {
        await tester.pump(const Duration(milliseconds: 155));
      }
      expect(tester.widget<Road3d>(road).guide, isNot(first));
      tickCounting(run, (run.ends[7] - run.elapsedMs) / 1000 + .2);
      await tester.pump();
      expect(run.farFocus, isTrue);
      expect(tester.widget<Road3d>(road).guide, isNull);
      tickCounting(run, (run.ends[9] - run.elapsedMs) / 1000 + .2);
      await tester.pump();
      expect(run.palming, isTrue);
      expect(find.text(L.t('eyePalmBlink')), findsOneWidget);
      tickCounting(run, 15);
      await tester.pump();
      expect(run.score, 11);
      await result(tester);
    },
  );

  testWidgets('Pause: packaged cues and 120-second practice in native 3D', (
    tester,
  ) async {
    final run = await open<PausePracticeRunner>(tester, 'pause');
    expect(find.text('Кисти'), findsOneWidget);
    expect(tester.widget<Road3d>(find.byType(Road3d)).guide, isNotNull);
    expect(key('runner-pilot-steering'), findsNothing);
    tickCounting(run, 10.1);
    await tester.pump();
    expect(find.text('Плечи'), findsOneWidget);
    tickCounting(run, 109);
    await tester.pump();
    expect(run.phase, RunnerPhase.running);
    tickCounting(run, 2);
    await tester.pump();
    expect(run.elapsedMs, 120000);
    await result(tester);
  });

  testWidgets('CPT: cross on target, bypass distractors, finish full stream', (
    tester,
  ) async {
    final run = await open<CptRunner>(tester, 'cpt');
    expect(key('runner-cpt-blank'), findsOneWidget);
    expect(key('runner-pilot-lane-0'), findsNothing);
    var sawTarget = false;
    while (run.phase == RunnerPhase.running) {
      await seek(
        tester,
        run,
        () => run.visible || run.phase != RunnerPhase.running,
      );
      if (run.phase != RunnerPhase.running) break;
      expect(key('runner-cpt-visible'), findsOneWidget);
      if (run.trial!.isTarget) {
        await drive(tester, run, 0, realtime: !sawTarget);
        sawTarget = true;
      }
      await seek(
        tester,
        run,
        () => run.trial == null || run.phase != RunnerPhase.running,
      );
    }
    expect(sawTarget, isTrue);
    expect(run.completed, greaterThanOrEqualTo(24));
    expect(run.score, run.possible);
    expect(run.secondsLeft, 0);
    await result(tester);
  });

  testWidgets(
    'Inhibition: brake while moving on a late stop, then finish 20 trials',
    (tester) async {
      final run = await open<InhibitionRunner>(tester, 'inhibition');
      var braked = false;
      while (run.phase == RunnerPhase.running) {
        await seek(
          tester,
          run,
          () => run.inputUnlocked || run.phase != RunnerPhase.running,
        );
        if (run.phase != RunnerPhase.running) break;
        if (!braked && run.kind == TrialKind.ss && run.stopTrial) {
          final z = run.road.z;
          final row = run.road.nextRow;
          await tester.tap(key('runner-pilot-lane-0'));
          await seek(tester, run, () => run.signStop);
          expect(run.road.z, greaterThan(z));
          expect(key('runner-inhibition-stop'), findsOneWidget);
          await tester.tap(key('runner-pilot-lane-2'));
          await seek(
            tester,
            run,
            () => run.stage == InhibitionRunStage.feedback,
          );
          expect(run.road.nextRow, row);
          expect(run.lastOutcome, InhibitionOutcome.correctReject);
          braked = true;
        } else if (!run.stopTrial) {
          await drive(tester, run, 0);
        } else {
          await seek(
            tester,
            run,
            () => run.stage == InhibitionRunStage.feedback,
          );
        }
      }
      expect(braked, isTrue);
      expect(run.score, 20);
      await result(tester);
    },
  );

  testWidgets('WCST: four actual cards, 24 gates and both hidden changes', (
    tester,
  ) async {
    final run = await open<WcstRunner>(tester, 'wcst');
    expect(key('runner-wcst-card'), findsOneWidget);
    for (var i = 0; i < run.possible; i++) {
      await seek(tester, run, () => run.inputUnlocked);
      expect(key('runner-wcst-ref-3'), findsOneWidget);
      final lane = wcstRefCards.indexWhere(
        (ref) => matchByRule(run.card, ref, run.activeRule) == (i > 0),
      );
      await drive(tester, run, lane, realtime: i == 0);
    }
    await seek(tester, run, () => run.phase != RunnerPhase.running);
    expect(run.score, 23);
    expect(run.switches, 2);
    await result(tester);
  });

  testWidgets('PRL: thirty native gate choices and real independent rewards', (
    tester,
  ) async {
    final run = await open<PrlRunner>(tester, 'prl');
    var gotPoorReward = false;
    for (var i = 0; i < run.possible; i++) {
      await seek(tester, run, () => run.inputUnlocked);
      await drive(
        tester,
        run,
        run.hiddenBetterGate == Choice.a ? 0 : 2,
        realtime: i == 0,
      );
      await seek(tester, run, () => run.payout != null);
      expect(key('runner-prl-payout'), findsOneWidget);
      gotPoorReward |= run.payout == false;
    }
    await seek(tester, run, () => run.phase != RunnerPhase.running);
    expect(gotPoorReward, isTrue);
    expect(run.reversals, greaterThanOrEqualTo(2));
    await result(tester);
  });

  testWidgets(
    'Roll and Bank: 3D opponent, throws and banking to a real finish',
    (tester) async {
      final run = await open<RollBankRunner>(tester, 'roll-and-bank');
      expect(tester.widget<Road3d>(find.byType(Road3d)).rivalLead, 0);
      for (var i = 0; i < 55 && run.phase == RunnerPhase.running; i++) {
        await seek(
          tester,
          run,
          () => run.inputUnlocked || run.phase != RunnerPhase.running,
        );
        if (run.phase != RunnerPhase.running) break;
        final save =
            run.playerPosition - run.playerBank >= 5 && run.playerPosition < 15;
        await drive(tester, run, save ? 2 : 0, realtime: i == 0);
        if (save) expect(run.playerBank, run.playerPosition);
      }
      expect(run.phase, isIn([RunnerPhase.passed, RunnerPhase.missed]));
      final win = run.phase == RunnerPhase.passed;
      expect(win ? run.playerPosition : run.opponentPosition, 20);
      await result(tester, win: win);
    },
  );
}
