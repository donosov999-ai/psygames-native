import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/monster_traits/model.dart';
import 'package:psygames_flutter/games/object_tracker/model.dart' as tracker;
import 'package:psygames_flutter/games/runner/monster_trait_road.dart';
import 'package:psygames_flutter/games/runner/object_tracker_road.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;
import 'runner_search_boards_test.dart' show selectAndCross;

void main() {
  for (final stepwise in [false, true]) {
    test(
      'Tracker: real first trial, no identity cues in motion ($stepwise)',
      () {
        final run = ObjectTrackerRoad()..resume();
        run.setStepwise(stepwise);
        final native = tracker.generateObjectTrackerRound(
          'object-tracker-1',
          1,
        );
        expect(run.trial.targetIds, native.targetIds);
        expect(run.trial.objectCount, 4);
        expect(run.visibleOrbs.where((orb) => orb.marked), hasLength(1));
        expect(run.visibleOrbs.every((orb) => orb.label.isEmpty), isTrue);
        crossCounting(run, ObjectTrackerRoad.startLane);
        expect(run.stage, TrackingStage.moving);
        expect(
          run.visibleOrbs.every((orb) => !orb.marked && orb.label.isEmpty),
          isTrue,
        );
        expect(run.inputUnlocked, isFalse);
        final cursor = run.road.nextRow;
        run.pause();
        final time = run.world.timeMs;
        run.advance(.6);
        run.stepMotion();
        expect(run.world.timeMs, time);
        run.resume();
        if (stepwise) {
          run.advance(.55);
          expect(run.world.timeMs, 0);
          run.stepMotion();
          expect(run.world.timeMs, 250);
        }
        for (
          var step = 0;
          step < 1000 && run.stage == TrackingStage.moving;
          step++
        ) {
          stepwise ? run.stepMotion() : run.advance(.2);
        }
        expect(run.stage, TrackingStage.recall);
        var expected = native.initialWorld.copy();
        while (expected.timeMs < native.durationMs) {
          expected = tracker.advanceTrackerWorld(
            native,
            expected,
            stepwise ? 250 : 16,
          );
        }
        expect(
          run.road.nextRow,
          cursor,
          reason: 'The moving field is not an answer',
        );
        expect(run.world.timeMs, native.durationMs);
        expect(run.world.closeApproaches, expected.closeApproaches);
        for (var i = 0; i < expected.objects.length; i++) {
          expect(run.world.objects[i].x, closeTo(expected.objects[i].x, 1e-8));
          expect(run.world.objects[i].y, closeTo(expected.objects[i].y, 1e-8));
        }
        expect(run.visibleOrbs.map((o) => o.label), ObjectTrackerRoad.labels);
        expect(run.visibleOrbs.any((o) => o.marked), isFalse);
        expect(run.canAim(ObjectTrackerRoad.sendLane), isFalse);

        final target = run.world.objects.indexWhere(
          (o) => native.targetIds.contains(o.id),
        );
        final other = (target + 1) % 4;
        crossCounting(run, other);
        crossCounting(run, target);
        expect(
          run.selectedIndex,
          other,
          reason: 'No replacement when selection is full',
        );
        crossCounting(run, other);
        crossCounting(run, stepwise ? other : target);
        expect(
          run.metrics,
          isNull,
          reason: 'An explicit send gate judges the answer',
        );
        crossCounting(run, ObjectTrackerRoad.sendLane);
        expect(run.stage, TrackingStage.verdict);
        expect(run.metrics!.hits, stepwise ? 0 : 1);
        expect(run.metrics!.falseSelections, stepwise ? 1 : 0);
        expect(run.phase, stepwise ? RunnerPhase.missed : RunnerPhase.passed);
      },
    );
  }

  for (final wrong in [false, true]) {
    test(
      'Find the Trait: original six monsters and automatic verdict ($wrong)',
      () {
        const seed = 1954;
        final native = TraitRound.deal(1, Random(seed));
        final run = MonsterTraitRoad(seed)..resume();
        expect(run.deal.cards, native.cards);
        expect((run.deal.trait, run.deal.value), (native.trait, native.value));
        expect(run.possible, 6);
        expect(run.deal.isPair, isFalse);
        selectAndCross(run, native.target.first);
        expect(run.grade, isNull);
        selectAndCross(run, native.target.first);
        expect(run.selected, isEmpty);
        if (wrong) {
          final foil = List.generate(
            6,
            (i) => i,
          ).firstWhere((i) => !native.target.contains(i));
          selectAndCross(run, foil);
          expect(run.grade!.extras, {foil});
          expect(run.grade!.missed, native.target);
        } else {
          for (final i in native.target) {
            selectAndCross(run, i);
          }
          expect(run.grade!.extras, isEmpty);
          expect(run.grade!.missed, isEmpty);
        }
        expect(run.phase, wrong ? RunnerPhase.missed : RunnerPhase.passed);
      },
    );
  }
}
