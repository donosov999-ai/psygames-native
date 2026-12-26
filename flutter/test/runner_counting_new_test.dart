import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/math_slider/model.dart' as slider;
import 'package:psygames_flutter/games/pattern/model.dart' as pattern;
import 'package:psygames_flutter/games/runner/pattern_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/scale_runner.dart';

void tickCounting(LanePilotRun run, double seconds) {
  for (var i = 0; i < (seconds * 40).ceil(); i++) {
    run.advance(.025);
  }
}

void main() {
  for (final errors in [3, 4]) {
    test(
      'pattern uses source sequences, waits and scores ten attempts ($errors errors)',
      () {
        final run = PatternRunner('174')..resume();
        expect(run.goal, 7);
        final used = <String>{};
        for (var i = 0; i < 10; i++) {
          final current = run.current!;
          final q = run.question!;
          expect(pattern.fair(current.items, current.answer), isTrue);
          expect(used.add(q.prompt), isTrue);
          expect(q.choices, hasLength(3));
          expect(q.choices.toSet(), hasLength(3));
          expect(q.choices[q.correctLane], pattern.showNumber(current.answer));
          final distance = run.road.z;
          tickCounting(run, 5);
          expect(run.road.z, distance);
          run.choose(i < errors ? (q.correctLane + 1) % 3 : q.correctLane);
          if (i == 0) {
            tickCounting(run, .3);
            final position = run.road.z;
            run.pause();
            tickCounting(run, 5);
            expect(run.road.z, position);
            run.resume();
          }
          tickCounting(run, 2.4);
          expect(run.road.nextRow, i + 1);
        }
        expect(
          run.phase,
          errors == 3 ? RunnerPhase.passed : RunnerPhase.missed,
        );
        expect(run.score, 10 - errors);
        expect(
          run.takeCues().where((c) => c.kind == RunnerCueKind.gateWrong),
          hasLength(errors),
        );
      },
    );
  }

  test('scale crossing uses the original continuous estimate and ignores practice in progress', () {
    final run = ScaleRunner('math-slider-1')..resume();
    expect(run.current.id, slider.generateTrainingQuestion('math-slider-1').id);
    expect(run.goal, 90);
    run.depart();
    tickCounting(run, 10);
    expect(run.road.z, 0);
    expect(run.feedback, isNull);
    run.aim(.21);
    run.depart();
    tickCounting(run, 1);
    expect(run.feedback, isNull);
    expect(run.road.z, greaterThan(0));
    run.aim(.73);
    tickCounting(run, 1.3);
    expect(
      run.feedback!.estimate,
      slider.snapValue(
        run.current.scale.min + run.current.scale.width * .73,
        run.current.scale,
      ),
    );
    expect(run.scored, isEmpty);
    run.pause();
    tickCounting(run, 4);
    expect(run.isTraining, isTrue);
    expect(run.feedback, isNotNull);
    run.resume();
    tickCounting(run, 1.85);
    final questions = slider.generateMathSliderQuestions('math-slider-1', 1);
    for (final q in questions) {
      expect(run.current.id, q.id);
      run.aim((q.answer - q.scale.min) / q.scale.width);
      run.depart();
      tickCounting(run, 4.1);
    }
    expect(run.scored, hasLength(slider.trialsPerRound));
    expect(run.phase, RunnerPhase.passed);
    final expected =
        questions.fold(0.0, (sum, q) {
          final bestReachable = slider.snapValue(q.answer, q.scale);
          return sum + slider.scoreEstimate(q, bestReachable, 0).accuracy;
        }) /
        questions.length;
    expect(run.accuracy, closeTo(expected, 1e-8));
    expect(run.score, (expected * 100).floor());
  });

  test('a set of genuinely inaccurate estimates fails at the source average threshold', () {
    final run = ScaleRunner('math-slider-1')..resume();
    for (var i = 0; i < 9; i++) {
      final q = run.current;
      final correct = (q.answer - q.scale.min) / q.scale.width;
      run.aim(correct < .5 ? 1 : 0);
      run.depart();
      tickCounting(run, 4.1);
    }
    expect(run.scored.every((q) => q.outsideTarget), isTrue);
    expect(run.accuracy, lessThan(slider.passAccuracy));
    expect(run.phase, RunnerPhase.missed);
  });
}
