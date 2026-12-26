import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/inhibition/model.dart';
import 'package:psygames_flutter/games/pause/eye_gym.dart';
import 'package:psygames_flutter/games/pause/trail_source.dart';
import 'package:psygames_flutter/games/prl/model.dart';
import 'package:psygames_flutter/games/runner/attention_choice_runner.dart';
import 'package:psygames_flutter/games/runner/attention_stream_runner.dart';
import 'package:psygames_flutter/games/runner/breath_runner.dart';
import 'package:psygames_flutter/games/runner/followup_runner_kind.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/scenic_practice_runner.dart';
import 'package:psygames_flutter/games/wcst/model.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_counting_new_test.dart' show tickCounting;

void waitFor(LanePilotRun run, bool Function() reached, {int ticks = 600}) {
  for (var i = 0; i < ticks && !reached(); i++) {
    run.advance(.008);
  }
  expect(reached(), isTrue);
}

void cross(LanePilotRun run, int lane) {
  final index = run.road.nextRow;
  run.choose(lane);
  expect(run.road.nextRow, index);
  waitFor(run, () => run.road.nextRow > index, ticks: 150);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'both closed hubs have every new label in Russian and English',
    () async {
      for (final locale in ['ru', 'en']) {
        await L.load(locale);
        for (final key in followupRunnerKeys) {
          expect(L.t(key), isNot(key));
        }
      }
    },
  );

  test('eye walk uses all first-level trajectories, pause and palming', () {
    final eye = EyePracticeRunner()..resume();
    final settings = eyeGymLevel(1);
    expect(eye.steps.map((s) => s.pattern), eyeSequence.map((s) => s.pattern));
    expect(
      eye.ends.last,
      eyeSteps('full', settings.scale).fold(0, (sum, s) => sum + s.dur * 1000),
    );
    final opening = eye.marker;
    eye.choose(2);
    expect(eye.road.target, 0);
    tickCounting(eye, 4.1);
    expect(eye.marker, isNot(opening));
    eye.pause();
    final at = eye.elapsedMs;
    tickCounting(eye, 20);
    expect(eye.elapsedMs, at);
    eye.resume();
    final seen = {eye.step.key};
    while (eye.phase == RunnerPhase.running) {
      tickCounting(eye, .15);
      seen.add(eye.step.key);
      if (eye.farFocus || eye.palming) expect(eye.marker, isNull);
    }
    expect(seen, eyeSequence.map((s) => s.key).toSet());
    expect(eye.phase, RunnerPhase.passed);
    expect(eye.score, 11);
  });

  test(
    'pause walk matches the untouched authored two-minute PMR timeline',
    () async {
      final engine = await BreathRunner.load();
      final pause = PausePracticeRunner(engine, locale: 'ru')..resume();
      final source = relaxationTrailSources(engine)
          .singleWhere((s) => s.gameId == 'pause');
      expect(
        practiceTrailSignature(pause.plan, modeId: source.modeId),
        source.signature,
      );
      expect(pause.cue['stepId'], 'hands');
      tickCounting(pause, 10.1);
      expect(pause.cue['stepId'], 'shoulders');
      tickCounting(pause, 109);
      expect(pause.phase, RunnerPhase.running);
      pause.pause();
      tickCounting(pause, 8);
      expect(pause.phase, RunnerPhase.paused);
      pause.resume();
      tickCounting(pause, 2);
      expect(pause.elapsedMs, 120000);
      expect(pause.score, pause.possible);
      expect(pause.phase, RunnerPhase.passed);
    },
  );

  test(
    'CPT: short flash, 90-second source block and no response on bypass',
    () {
      final run = CptRunner(174)..resume();
      expect(run.inputUnlocked, isFalse);
      run.choose(0);
      expect(run.aimedGate, isNull);
      var committedFalseAlarm = false;
      var missedTarget = false;
      var targetCount = 0;
      while (run.phase == RunnerPhase.running) {
        waitFor(run, () => run.visible || run.phase != RunnerPhase.running);
        if (run.phase != RunnerPhase.running) break;
        final shown = run.trial!;
        if (shown.isTarget) targetCount++;
        tickCounting(run, .27);
        expect(run.visible, isFalse);
        expect(run.inputUnlocked, isTrue);
        if (shown.isTarget && !missedTarget) {
          missedTarget = true;
        } else if (!shown.isTarget && !committedFalseAlarm) {
          committedFalseAlarm = true;
          cross(run, 0);
        } else if (shown.isTarget) {
          cross(run, 0);
        }
        waitFor(
          run,
          () => run.trial == null || run.phase != RunnerPhase.running,
        );
      }
      expect(run.completed, greaterThanOrEqualTo(24));
      expect(run.secondsLeft, 0);
      expect(run.possible, targetCount);
      expect(run.commissionCount, 1);
      expect(run.score, targetCount - 1);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test(
    'inhibition: a late stop cancels real approach, unbraked stop is an error',
    () {
      final run = InhibitionRunner(174)..resume();
      var braked = false;
      var falseAlarm = false;
      final kinds = <TrialKind>{};
      while (run.phase == RunnerPhase.running) {
        waitFor(
          run,
          () => run.inputUnlocked || run.phase != RunnerPhase.running,
        );
        if (run.phase != RunnerPhase.running) break;
        kinds.add(run.kind!);
        if (run.kind == TrialKind.ss && run.stopTrial && !braked) {
          final row = run.road.nextRow;
          final at = run.road.z;
          expect(run.signStop, isFalse);
          run.choose(0);
          waitFor(run, () => run.signStop);
          expect(run.road.z, greaterThan(at));
          run.choose(2);
          expect(run.inFlight, isFalse);
          waitFor(run, () => run.stage == InhibitionRunStage.feedback);
          expect(run.road.nextRow, row);
          expect(run.lastOutcome, InhibitionOutcome.correctReject);
          braked = true;
        } else if (run.stopTrial && !falseAlarm) {
          cross(run, 0);
          expect(run.lastOutcome, InhibitionOutcome.falseAlarm);
          falseAlarm = true;
        } else if (!run.stopTrial) {
          cross(run, 0);
        } else {
          waitFor(run, () => run.stage == InhibitionRunStage.feedback);
        }
      }
      expect(kinds, TrialKind.values.toSet());
      expect(braked && falseAlarm, isTrue);
      expect(run.falseAlarms, 1);
      expect(run.score, 19);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test('WCST deals actual cards and changes its hidden rule following source streak', () {
    final run = WcstRunner(174)..resume();
    final firstRule = run.activeRule;
    for (var i = 0; i < run.possible; i++) {
      waitFor(run, () => run.inputUnlocked);
      final card = run.card;
      final rule = run.activeRule;
      final lane = wcstRefCards.indexWhere(
        (ref) => matchByRule(card, ref, rule) == (i != 0),
      );
      cross(run, lane);
      expect(run.outcome, i == 0 ? WcstOutcome.miss : WcstOutcome.hit);
      expect(run.inputUnlocked, isFalse);
    }
    waitFor(run, () => run.phase != RunnerPhase.running);
    expect(run.switches, 2);
    expect(firstRule, isA<SortRule>());
    expect(run.score, 23);
    expect(run.phase, RunnerPhase.passed);
  });

  test(
    'PRL payout is not a correctness oracle, and the real preference reverses',
    () {
      final run = PrlRunner(174)..resume();
      var negativeRightChoice = false;
      for (var i = 0; i < run.possible; i++) {
        waitFor(run, () => run.inputUnlocked);
        final before = run.bank;
        cross(run, run.hiddenBetterGate == Choice.a ? 0 : 2);
        expect(run.bank, before);
        expect(run.payout, isNull);
        waitFor(run, () => run.payout != null);
        negativeRightChoice |= run.payout == false;
        expect(run.bank, before + (run.payout == true ? 10 : -5));
      }
      waitFor(run, () => run.phase != RunnerPhase.running);
      expect(negativeRightChoice, isTrue);
      expect(run.reversals, greaterThanOrEqualTo(2));
      expect(run.adaptation, 1);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test(
    'dice race: bank, opponent moves, bust and both real terminal outcomes',
    () {
      var won = false,
          lost = false,
          banked = false,
          busted = false,
          rivalMoved = false;
      for (final seed in [174, 1, 2, 3, 4, 5, 6, 7]) {
        final run = RollBankRunner(seed)..resume();
        expect(run.canAim(2), isFalse);
        for (var i = 0; i < 80 && run.phase == RunnerPhase.running; i++) {
          waitFor(
            run,
            () => run.inputUnlocked || run.phase != RunnerPhase.running,
            ticks: 1200,
          );
          if (run.phase != RunnerPhase.running) break;
          final hold =
              run.playerPosition - run.playerBank >= 5 &&
              run.playerPosition < 15;
          cross(run, hold ? 2 : 0);
          if (hold) expect(run.playerBank, run.playerPosition);
          if (run.face == 1) expect(run.playerPosition, run.playerBank);
          banked |= run.banks > 0;
          busted |= run.busts > 0;
          rivalMoved |= run.opponentPosition > 0;
        }
        won |= run.phase == RunnerPhase.passed;
        lost |= run.phase == RunnerPhase.missed;
        if (run.phase == RunnerPhase.passed) expect(run.playerPosition, 20);
        if (run.phase == RunnerPhase.missed) expect(run.opponentPosition, 20);
      }
      expect(won && lost && banked && busted && rivalMoved, isTrue);
    },
  );
}
