import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/hidden_character/model.dart';
import 'package:psygames_flutter/games/runner/hidden_character_road.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;

void main() {
  test(
    'crossings ask the same questions as the complete first source deal',
    () {
      for (var seed = 0; seed < 24; seed++) {
        final source = HiddenRound.deal(1, Random(seed));
        final run = HiddenCharacterRoad(seed)..resume();
        expect(run.deal.suspects, source.suspects);
        expect(run.deal.target, source.target);
        expect(run.gates, ['?1', '?2', '?3']);
        expect(run.possible, 8);

        for (final (lane, q) in source.questions.indexed) {
          crossCounting(run, lane);
          source.askQuestion(q);
          expect(run.deal.asked, source.asked);
          expect(run.deal.remaining, source.remaining);
          expect(run.deal.mistakes, source.mistakes);
          expect(run.phase, RunnerPhase.running);
          if (lane < 2) expect(run.canAim(lane), isFalse);
        }

        final target = source.remaining.single;
        // All asked: the only live suspect's row is staged, not submitted.
        expect(run.pickRow, target ~/ 4);
        expect(run.picked, isNull);
        for (var lane = 0; lane < 4; lane++) {
          expect(run.canAim(lane), lane == target % 4);
        }
        crossCounting(run, target % 4);
        expect(run.phase, RunnerPhase.passed);
        expect(run.stars, max(1, 3 - source.mistakes));
      }
    },
  );

  test('a wrong early guess ends the first deal; pause never submits it', () {
    final run = HiddenCharacterRoad(192)..resume();
    final wrong = (run.deal.target + 1) % run.possible;
    run.selectSuspects(wrong ~/ 4);
    run.choose(wrong % 4);
    run.selectQuestions();
    expect(run.pickRow, wrong ~/ 4);
    run.pause();
    final distance = run.road.z;
    run.advance(.8);
    expect(run.road.z, distance);
    expect(run.picked, isNull);
    run.resume();
    crossCounting(run, wrong % 4);
    expect(run.picked, wrong);
    expect(run.phase, RunnerPhase.missed);
    expect(run.stars, 0);
    expect(run.deal.asked, isEmpty);
    run.restart();
    expect(run.picked, isNull);
    expect(run.deal.remaining, hasLength(8));
  });
}
