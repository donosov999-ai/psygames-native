import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/mnemonics/model.dart' as mnemo;
import 'package:psygames_flutter/games/runner/memory_finishing_roads.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/road.dart';
import 'package:psygames_flutter/games/targets/model.dart' as source;
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_counting_new_test.dart' show tickCounting;
import 'runner_counting_puzzles_test.dart' show crossCounting;

void tapTargetGate(TargetsRoad run, int lane) => crossCounting(run, lane);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Targets reproduces ten source fields, with two genuine matching squares when present', () {
    const seed = 174;
    final run = TargetsRoad(seed)..resume();
    final standard = source.TargetsGame(rnd: Random(seed), singleLevel: true);
    var sameColorDoubles = 0, safeBypasses = 0;
    for (var i = 0; i < run.possible; i++) {
      expect(run.inputUnlocked, isFalse);
      tickCounting(run, i == 0 ? .5 : .51);
      expect(standard.nextRound(), isTrue);
      final base = standard.current!, round = run.stimulus!;
      expect(round.circle, base.circle);
      expect(round.squares, base.squares);
      expect(round.isTarget, base.isTarget);
      final left = round.squares[0] == round.roadMatchColor;
      final right = round.squares[1] == round.roadMatchColor;
      if (left && right) sameColorDoubles++;
      expect(left || right, round.isTarget);
      expect(run.gates[1], roadUnderpassAnswer);
      final leftPaint = decodeRoadColorAnswer(run.gates[0])!;
      expect(leftPaint.rgb, TargetsRoad.rgbOf(round.squares[0]));
      if (!round.isTarget) safeBypasses++;
      tapTargetGate(
        run,
        right
            ? 2
            : left
            ? 0
            : 1,
      );
      expect(
        run.roundsCompleted,
        i + 1,
        reason: 'only the crossing commits the pending result',
      );
      if (round.isTarget) {
        standard.tap(elapsedMs: 500);
      } else {
        standard.timeout();
      }
      standard.advance();
    }
    tickCounting(run, .31);
    expect(sameColorDoubles, isPositive);
    expect(safeBypasses, isPositive);
    expect(run.bypasses, safeBypasses);
    expect(run.balance, run.possible);
    expect(run.remainingLives, 4);
    expect(run.omissions + run.commissions, 0);
    expect(run.phase, RunnerPhase.passed);
  });

  test(
    'Targets penalizes the wrong square even when the other square is right',
    () {
      final run = TargetsRoad(174)..resume();
      var exercised = false;
      for (var i = 0; i < 10 && !exercised; i++) {
        tickCounting(run, i == 0 ? .5 : .51);
        final field = run.stimulus!;
        final wrong = field.squares.indexWhere(
          (color) => color != field.roadMatchColor,
        );
        if (field.isTarget && wrong >= 0) {
        final before = run.remainingLives;
          tapTargetGate(run, wrong * 2);
          expect(run.commissions, 1);
          expect(run.hits, 0);
        expect(run.remainingLives, before - 1);
          exercised = true;
        } else if (field.isTarget) {
          // A shot is not the same as taking the bypass on a target row.
        final before = run.omissions;
          tapTargetGate(run, 1);
        expect(run.omissions, before + 1);
        } else {
          tapTargetGate(run, 1);
        }
      }
      expect(exercised, isTrue);
    },
  );

  test('Targets rejects a pending crossing after the source deadline and cannot score twice', () {
    // Select a seed with a target as the first row without peeking at the road.
    final seed = List.generate(30, (i) => i).firstWhere((candidate) {
      final game = source.TargetsGame(rnd: Random(candidate))..nextRound();
      return game.current!.isTarget;
    });
    final run = TargetsRoad(seed)..resume();
    tickCounting(run, .5);
    expect(run.stimulus!.isTarget, isTrue);
    expect(TargetsRoad.params.delayMs, 1990);
    run.advance(.8);
    run.advance(.8);
    run.advance(.389);
    expect(run.showing, isTrue);
    run.pause();
    tickCounting(run, 5);
    expect(run.showing, isTrue);
    run.resume();
    final before = run.road.nextRow;
    run.choose(2);
    run.advance(.002);
    expect(run.road.nextRow, before);
    expect(run.aimedGate, isNull);
    expect(run.omissions, 1);
    expect(run.remainingLives, 3);
    expect(run.balance, 0);
    run.choose(1);
    run.advance(.25);
    expect(run.roundsCompleted, 1);
  });

  test('four source life losses end Targets before ten rounds', () {
    final run = TargetsRoad(174)..resume();
    for (var i = 0; run.remainingLives > 0; i++) {
      tickCounting(run, i == 0 ? .5 : .51);
      // Bypass precisely when a target exists, pick any square otherwise.
      tapTargetGate(run, run.stimulus!.isTarget ? 1 : 0);
    }
    expect(run.roundsCompleted, 4);
    expect(run.omissions + run.commissions, 4);
    expect(run.phase, RunnerPhase.missed);
  });

  for (final mistakes in [0, 1]) {
    test(
      'Mnemonics uses the source five words, editing no hidden state ($mistakes mistakes)',
      () async {
        final run = await MnemoOrderRoad.load(174, 'ru');
        final sourceRow = mnemo.dealRow(
          'words',
          mnemo.levelParams(1).itemCount,
          run.content.wordsFor('ru'),
          Random(174).nextDouble,
        );
        expect(run.studiedWords, sourceRow);
        run.resume();
        tickCounting(run, 20);
        expect(
          run.studiedWords,
          sourceRow,
          reason: 'the player sets memorization time',
        );
        expect(run.road.nextRow, 0);
        crossCounting(run, 1);
        expect(run.studiedWords, isEmpty);
        expect(run.gates, [...sourceRow]..shuffle(Random(174 ^ 1231)));
        if (mistakes > 0) {
          crossCounting(run, run.gates.indexOf(sourceRow.last));
          expect(run.score, 0);
          expect(run.errors, 1);
          expect(run.penaltySeconds, mnemo.mnemoPenaltySeconds);
        }
        for (final word in sourceRow) {
          final lane = run.gates.indexOf(word);
          expect(lane, isNonNegative);
          crossCounting(run, lane);
          expect(run.accepted.last, word);
          expect(run.gates[lane], '—');
        }
        expect(run.score, 5);
        expect(run.sourceScore, 5 - mistakes);
        expect(
          run.phase,
          mistakes == 0 ? RunnerPhase.passed : RunnerPhase.missed,
        );
      },
    );
  }

  test(
    'memory finale has all RU and EN movement instructions and results',
    () async {
      for (final lang in ['ru', 'en']) {
        await L.load(lang);
        for (final key in [
          'runnerTargetsRoad',
          'runnerTargetsStatus',
          'runnerTargetsResults',
          'runnerTargetsBypass',
          'runnerMnemoOrder',
          'runnerMnemoStudy',
          'runnerMnemoResults',
        ]) {
          expect(L.t(key), isNot(key));
        }
      }
    },
  );
}
