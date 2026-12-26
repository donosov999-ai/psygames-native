import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/road.dart';
import 'package:psygames_flutter/games/runner/schulte_runner.dart';
import 'package:psygames_flutter/games/runner/stroop_runner.dart';
import 'package:psygames_flutter/games/schulte/model.dart';
import 'package:psygames_flutter/games/stroop/model.dart';

import 'runner_counting_new_test.dart' show tickCounting;

void main() {
  test('four/five physical gate centres and independent routes round-trip', () {
    for (final count in [4, 5]) {
      final options = List.generate(count, (i) => 'G$i');
      for (var index = 0; index < count; index++) {
        final spot = roadGateX(index, count);
        expect(roadGateIndex(spot, count), index);
        final course = RoadCourse(
          levelId: 111,
          seed: 1,
          rows: [RoadRow(id: 0, z: 20, correct: index, options: options)],
        );
        var road = roadResume(roadInitial(course));
        road = roadSetTarget(road, spot);
        for (var frame = 0; frame < 40 && road.nextRow == 0; frame++) {
          road = roadAdvanceFrame(road, .1, course);
        }
        expect(road.events.last.gateIndex, index);
        expect(road.events.last.ok, isTrue);
        expect(road.events.last.value, 'G$index');
      }
    }
  });

  for (final misses in [2, 3]) {
    test(
      'Schulte preserves the full grid and error budget ($misses misses)',
      () {
        final source = SchulteGame(level: 1, alphabet: '', rnd: Random(174));
        final run = SchulteRunner(174)..resume();
        expect(run.cells, source.items);
        expect(run.target, 1);
        run.choose(4);
        tickCounting(run, 5);
        expect(run.road.z, 0);
        final first = run.cells.indexOf(1);
        for (var i = 0; i < misses; i++) {
          run.selectRow(first ~/ 5);
          run.choose((first % 5 + 1) % 5);
          tickCounting(run, 1.25);
          expect(run.target, 1);
          expect(run.row, isNull);
          expect(run.cells, source.items);
        }
        for (var n = 1; n <= 25; n++) {
          expect(run.target, n);
          final index = run.cells.indexOf(n);
          run.selectRow(index ~/ 5);
          run.choose(index % 5);
          if (n == 1) {
            tickCounting(run, .25);
            final distance = run.road.z;
            run.pause();
            tickCounting(run, 2);
            expect(run.road.z, distance);
            run.resume();
          }
          tickCounting(run, 1.25);
          expect(run.score, n);
        }
        expect(run.errors, misses);
        expect(
          run.phase,
          misses <= schulteLevelErrorsAllowed
              ? RunnerPhase.passed
              : RunnerPhase.missed,
        );
      },
    );
  }

  test('Stroop retains the original 4-colour stimuli; neutral is a miss, 17/20 clears', () {
    final source = StroopGame(level: 1, mode: 'ink', rnd: Random(174));
    final run = StroopRunner(174, label: (c) => c.name)..resume();
    final colours = <String>{};
    for (var i = 0; i < 20; i++) {
      source.nextTrial();
      expect(run.stimulus!.ink.name, source.trial!.ink.name);
      expect(run.stimulus!.word.name, source.trial!.word.name);
      expect(run.question!.choices.toSet(), hasLength(4));
      final correct = run.question!.correctLane;
      colours.add(run.palette[correct].name);
      if (i != 1) run.choose(i < 3 ? (correct + 1) % 4 : correct);
      tickCounting(run, 3.4);
      expect(run.road.nextRow, i);
      tickCounting(run, .1);
      expect(run.road.nextRow, i + 1);
    }
    expect(colours, hasLength(4));
    expect(run.misses, 1);
    expect(run.score, 17);
    expect(run.phase, RunnerPhase.passed);
  });
}
