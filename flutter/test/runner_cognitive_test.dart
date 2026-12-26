import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/posner/model.dart';
import 'package:psygames_flutter/games/runner/cloze_runner.dart';
import 'package:psygames_flutter/games/runner/cognitive_runner_hud.dart';
import 'package:psygames_flutter/games/runner/cognitive_runner_kind.dart';
import 'package:psygames_flutter/games/runner/matrix_runner.dart';
import 'package:psygames_flutter/games/runner/nback_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/posner_runner.dart';
import 'package:psygames_flutter/games/runner/sdmt_runner.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_counting_new_test.dart' show tickCounting;

void cross(LanePilotRun run, int lane) {
  final before = run.road.nextRow;
  run.choose(lane);
  expect(run.road.nextRow, before, reason: 'aiming must not submit');
  tickCounting(run, .74);
  expect(run.road.nextRow, before + 1);
}

void until(LanePilotRun run, bool Function() reached, {int maxTicks = 400}) {
  for (var i = 0; i < maxTicks && !reached(); i++) {
    run.advance(.01);
  }
  expect(reached(), isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'native decks include every dynamic instruction and Matrix stage in RU/EN',
    () async {
      for (final locale in ['ru', 'en']) {
        await L.load(locale);
        for (final key in cognitiveRunnerKeys) {
          expect(L.t(key), isNot(key), reason: '$locale: $key');
        }
      }
    },
  );

  testWidgets('Matrix renders real phase labels and column addresses', (
    tester,
  ) async {
    await tester.runAsync(() => L.load('ru'));
    final run = MatrixRunner(174)..resume();
    Widget frame() => MaterialApp(
      home: Scaffold(
        body: CognitiveRunnerHud(
          run: run,
          ink: Colors.black,
          selectRow: run.selectRow,
        ),
      ),
    );
    until(run, () => run.stage == MatrixRunStage.showing);
    await tester.pumpWidget(frame());
    expect(find.textContaining('Запомни клетки'), findsOneWidget);
    for (final column in ['A', 'B', 'C']) {
      expect(find.text(column), findsOneWidget);
    }
    expect(find.byKey(const Key('runner-cognitive-lit')), findsNWidgets(3));
    until(run, () => run.stage == MatrixRunStage.recalling);
    await tester.pumpWidget(frame());
    expect(find.byKey(const Key('runner-cognitive-lit')), findsNothing);
    for (final cell in run.current.set1) {
      run.selectRow(cell ~/ 3);
      cross(run, cell % 3);
    }
    await tester.pumpWidget(frame());
    expect(find.textContaining('Все клетки найдены'), findsOneWidget);
    expect(find.textContaining('runnerMatrix'), findsNothing);
  });

  test(
    'Cloze uses authentic six phrases and recycles a timed-out physical row',
    () async {
      final deck = await ClozeRunner.loadRounds('174');
      expect(deck.map((e) => e.text).toSet(), hasLength(6));
      expect(
        deck.every((e) => e.text.contains('___') && e.lang == 'en'),
        isTrue,
      );
      final run = ClozeRunner(deck)..resume();
      run.pause();
      tickCounting(run, 20);
      expect(run.secondsLeft, 14);
      run.resume();
      tickCounting(run, 13.91);
      run.choose(run.question!.correctLane);
      tickCounting(run, .13);
      expect(run.score, 0);
      expect(run.missed, 1);
      expect(
        run.road.nextRow,
        0,
        reason: 'no fake event when the gate was not crossed',
      );
      expect(run.question!.prompt, deck[1].text);
      for (var i = 0; i < 5; i++) {
        cross(run, run.question!.correctLane);
      }
      expect(run.score, 5);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test('SDMT requires both 14 hits and 80% at the 60-second cutoff', () {
    for (final wrong in [3, 4]) {
      final run = SdmtRunner(174)..resume();
      final legend = run.legend.map((e) => '${e.sym}:${e.digit}').toSet();
      expect(legend, hasLength(5));
      final stimulus = run.stimulus;
      tickCounting(run, 3);
      expect(run.stimulus, same(stimulus));
      expect(run.secondsLeft, 57);
      for (var i = 0; i < 14; i++) {
        cross(run, run.question!.correctLane);
      }
      for (var i = 0; i < wrong; i++) {
        cross(run, (run.question!.correctLane + 1) % 5);
      }
      expect(run.phase, RunnerPhase.running);
      expect(run.score, 14);
      expect(run.errors, wrong);
      tickCounting(run, 60);
      expect(run.secondsLeft, 0);
      expect(run.phase, wrong == 3 ? RunnerPhase.passed : RunnerPhase.missed);
      run.restart();
      expect(
        run.legend.map((e) => '${e.sym}:${e.digit}').toSet(),
        isNot(legend),
      );
    }
  });

  test('Posner requires a target, keeps misleading cue, timeout and feedback distinct', () {
    final run = PosnerRunner(174)..resume();
    run.choose(2);
    expect(run.aimedGate, isNull);
    until(run, () => run.cueShown);
    run.choose(0);
    expect(run.aimedGate, isNull);
    expect(run.targetShown, isFalse);
    until(run, () => run.targetShown);
    until(run, () => run.feedback == PosnerOutcome.miss);
    expect(run.road.nextRow, 0);
    var followedFoil = false;
    for (var i = 1; i < run.possible; i++) {
      until(run, () => run.targetShown);
      final trial = run.stimulus!;
      final target = trial.targetSide == PosnerSide.left ? 0 : 2;
      final foil = !followedFoil && trial.validity == CueValidity.invalid;
      if (foil) followedFoil = true;
      cross(run, foil ? 2 - target : target);
      expect(run.feedback, foil ? PosnerOutcome.wrong : PosnerOutcome.hit);
    }
    expect(followedFoil, isTrue);
    until(run, () => run.phase == RunnerPhase.passed);
    expect(run.score, 22);
  });

  test(
    'N-back shows then hides each cell; reference and ignored matches differ',
    () {
      final run = NbackRunner(174)..resume();
      expect(run.visibleCell, isNotNull);
      expect(run.hasReference, isFalse);
      run.choose(0);
      expect(run.aimedMatch, isFalse);
      tickCounting(run, .8);
      expect(run.visibleCell, isNull);
      until(run, () => run.index == 1);
      expect(run.counts.answered, 0);
      var missedOne = false;
      var falseOne = false;
      for (var ord = 1; ord < run.trials; ord++) {
        final expected = run.match;
        if (expected && !missedOne) {
          missedOne = true;
        } else if (!expected && !falseOne) {
          falseOne = true;
          run.choose(0);
        } else if (expected) {
          run.choose(0);
        }
        until(run, () => run.index != ord || run.phase != RunnerPhase.running);
      }
      expect(run.counts.answered, 19);
      expect(run.counts.misses, 1);
      expect(run.counts.falseAlarms, 1);
      expect(run.score, 17);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test('Matrix changes the memory load and accepts unordered whole rounds', () {
    final run = MatrixRunner(174)..resume();
    run.selectRow(1);
    expect(run.row, isNull);
    final counts = <int>[];
    for (var i = 0; i < 10; i++) {
      until(run, () => run.stage == MatrixRunStage.showing);
      counts.add(run.current.set1.length);
      run.selectRow(0);
      expect(run.row, isNull);
      until(run, () => run.stage == MatrixRunStage.recalling);
      expect(run.revealsPattern, isFalse);
      if (i == 0) {
        final foil = List.generate(
          9,
          (n) => n,
        ).firstWhere((n) => !run.current.set1.contains(n));
        run.selectRow(foil ~/ 3);
        cross(run, foil % 3);
        expect(run.current.lostOn, foil);
      } else {
        for (final cell in run.current.set1.reversed) {
          run.selectRow(cell ~/ 3);
          cross(run, cell % 3);
        }
      }
      expect(run.stage, MatrixRunStage.reviewing);
    }
    until(run, () => run.phase == RunnerPhase.passed);
    expect(counts, [3, 3, 3, 4, 4, 4, 5, 5, 5, 6]);
    expect(run.score, 9);
  });
}
