import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/posner/model.dart';
import 'package:psygames_flutter/games/runner/cloze_runner.dart';
import 'package:psygames_flutter/games/runner/cognitive_runner_hud.dart';
import 'package:psygames_flutter/games/runner/matrix_runner.dart';
import 'package:psygames_flutter/games/runner/nback_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/posner_runner.dart';
import 'package:psygames_flutter/games/runner/sdmt_runner.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<void> spin(
  WidgetTester tester,
  bool Function() reached, {
  int frames = 200,
  int ms = 100,
}) async {
  for (var i = 0; i < frames && !reached(); i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
  expect(reached(), isTrue);
}

Future<T> open<T extends LanePilotRun>(WidgetTester tester, String slug) async {
  await openPilot(tester, slug, waitForSteering: false);
  await until(tester, find.byType(CognitiveRunnerHud));
  return tester.widget<CognitiveRunnerHud>(find.byType(CognitiveRunnerHud)).run
      as T;
}

Future<void> steer(WidgetTester tester, LanePilotRun run, int lane) async {
  final previous = run.road.nextRow;
  final button = key('runner-pilot-lane-$lane').hitTestable();
  expect(button, findsOneWidget);
  await tester.tap(button);
  expect(run.road.nextRow, previous);
  await spin(tester, () => run.road.nextRow == previous + 1, frames: 30);
}

Future<void> passed(WidgetTester tester) async {
  await until(tester, find.text(L.t('runnerPilotPassed')));
  expect(tester.takeException(), isNull);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Cloze 3D: time out once, then cross five authentic word gates', (
    tester,
  ) async {
    final run = await open<ClozeRunner>(tester, 'cloze');
    expect(key('runner-cloze-phrase'), findsOneWidget);
    expect(key('runner-pilot-lane-3'), findsOneWidget);
    final first = run.current;
    await spin(tester, () => run.missed == 1, frames: 200, ms: 150);
    expect(run.road.nextRow, 0);
    expect(run.current, isNot(first));
    for (var i = 0; i < 5; i++) {
      await steer(tester, run, run.question!.correctLane);
    }
    expect(run.score, 5);
    await passed(tester);
  });

  testWidgets('SDMT 3D: shuffled five symbols, 14 hits, and 60-second finish', (
    tester,
  ) async {
    final run = await open<SdmtRunner>(tester, 'sdmt');
    expect(key('runner-sdmt-time'), findsOneWidget);
    expect(key('runner-pilot-lane-4'), findsOneWidget);
    await steer(tester, run, (run.question!.correctLane + 1) % 5);
    for (var i = 0; i < 14; i++) {
      await steer(tester, run, run.question!.correctLane);
    }
    expect(run.errors, 1);
    expect(run.score, 14);
    expect(run.phase, RunnerPhase.running);
    await spin(
      tester,
      () => run.phase != RunnerPhase.running,
      frames: 300,
      ms: 240,
    );
    await passed(tester);
  });

  testWidgets('Posner 3D: locks before target and rejects a misleading cue', (
    tester,
  ) async {
    final run = await open<PosnerRunner>(tester, 'posner');
    expect(key('runner-pilot-lane-0'), findsNothing);
    await spin(tester, () => run.targetShown, ms: 45);
    var followedFoil = false;
    for (var i = 0; i < run.possible; i++) {
      await spin(tester, () => run.targetShown, ms: 45);
      final trial = run.stimulus!;
      expect(key('posner-target-${trial.targetSide.name}'), findsOneWidget);
      final lane = trial.targetSide == PosnerSide.left ? 0 : 2;
      final foil = !followedFoil && trial.validity == CueValidity.invalid;
      if (foil) followedFoil = true;
      await steer(tester, run, foil ? 2 - lane : lane);
      expect(key('runner-pilot-lane-0'), findsNothing);
    }
    expect(followedFoil, isTrue);
    expect(run.score, 23);
    await spin(tester, () => run.phase != RunnerPhase.running);
    await passed(tester);
  });

  testWidgets('N-back 3D: a reference flash, match gate and silent passes', (
    tester,
  ) async {
    final run = await open<NbackRunner>(tester, 'n-back');
    expect(key('runner-pilot-lane-0'), findsNothing);
    await spin(tester, () => run.index == 1);
    expect(run.counts.answered, 0);
    var missedOne = false;
    for (var index = 1; index < run.trials; index++) {
      if (run.match && !missedOne) {
        missedOne = true;
      } else if (run.match) {
        await tester.tap(key('runner-pilot-lane-0').hitTestable());
      }
      await spin(
        tester,
        () => run.index != index || run.phase != RunnerPhase.running,
      );
    }
    expect(run.counts.misses, 1);
    expect(run.score, 18);
    await passed(tester);
  });

  testWidgets('Matrix 3D: hidden cells, genuine row-and-column input, 9/10', (
    tester,
  ) async {
    final run = await open<MatrixRunner>(tester, 'memory-matrix');
    for (var round = 0; round < run.possible; round++) {
      await spin(tester, () => run.stage == MatrixRunStage.showing);
      expect(
        key('runner-cognitive-lit'),
        findsNWidgets(run.current.set1.length),
      );
      expect(key('runner-pilot-lane-0'), findsNothing);
      await spin(tester, () => run.stage == MatrixRunStage.recalling);
      expect(key('runner-cognitive-lit'), findsNothing);
      final cells = round == 0
          ? [
              List.generate(
                9,
                (i) => i,
              ).firstWhere((i) => !run.current.set1.contains(i)),
            ]
          : run.current.set1.reversed.toList();
      for (final cell in cells) {
        await tester.tap(key('runner-matrix-row-${cell ~/ 3}'));
        await tester.pump();
        await steer(tester, run, cell % 3);
      }
    }
    expect(run.score, 9);
    await spin(tester, () => run.phase != RunnerPhase.running);
    await passed(tester);
  });
}
