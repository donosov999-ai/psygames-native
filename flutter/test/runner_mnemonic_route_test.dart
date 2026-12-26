import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/faces_names/model.dart';
import 'package:psygames_flutter/games/memory_palace/model.dart';
import 'package:psygames_flutter/games/runner/mnemonic_route_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_counting_new_test.dart' show tickCounting;
import 'runner_reading_test.dart' show cross;

int palaceLane(MemoryPalaceRunner run, String id) {
  var index = run.laneItems.indexWhere((item) => item.id == id);
  if (index == -1) {
    run.nextPage();
    index = run.laneItems.indexWhere((item) => item.id == id);
  }
  expect(index, greaterThanOrEqualTo(0), reason: id);
  return index;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final weakReverse in [false, true]) {
    test(
      'palace: five authored landmarks and two-way recall (weak reverse: $weakReverse)',
      () async {
        final content = await MemoryPalaceRunner.loadContent();
        final run = MemoryPalaceRunner(content, 'en', 174);
        final source = MemoryPalaceSession.create(content, '174', 1)..start(0);
        expect(run.session.round.id, source.round.id);
        run.resume();
        tickCounting(run, 60);
        expect(run.road.z, 0);
        run.choose(0);
        tickCounting(run, 3);
        expect(run.visited, 0, reason: 'an empty lane cannot start a transit');
        for (final locus in source.round.loci) {
          expect(run.landmark!.id, locus.id);
          cross(run, 1);
        }
        expect(run.session.phase, MemoryPalacePhase.place);
        source.continueToPlacement();
        final placement = source.round.targetItems.reversed.toList();
        for (final (index, item) in placement.indexed) {
          final lane = palaceLane(run, item.id);
          if (index == 0) expect(run.question!.choices, hasLength(5));
          cross(run, lane);
          source.selectLocus(index);
          source.selectItem(item.id);
        }
        source.confirmPlacements();
        expect(run.session.finalizedPlacements, source.finalizedPlacements);
        expect(
          run.session.finalizedPlacements,
          placement.map((item) => item.id),
        );
        expect(run.session.phase, MemoryPalacePhase.study);
        cross(run, 1);
        source.startRecall();
        final presented = run.laneItems.map((item) => item.id).toSet();
        final distance = run.road.z;
        final row = run.road.nextRow;
        run.nextPage();
        presented.addAll(run.laneItems.map((item) => item.id));
        expect(
          presented,
          source.round.recallCandidates.map((item) => item.id).toSet(),
        );
        expect(run.road.z, distance);
        expect(run.road.nextRow, row, reason: 'paging never submits an answer');
        expect(run.session.forwardResponses, isEmpty);
        for (final item in placement) {
          cross(run, palaceLane(run, item.id));
          source.selectRecallItem(item.id, run.nowMs);
          expect(
            run.takeCues(),
            isEmpty,
            reason: 'no hints before reverse recall',
          );
        }
        expect(run.session.phase, MemoryPalacePhase.transition);
        cross(run, 1);
        source.continueToReverse();
        final reversed = placement.reversed.toList();
        if (weakReverse) reversed.add(reversed.removeAt(0));
        for (final item in reversed) {
          cross(run, palaceLane(run, item.id));
          source.selectRecallItem(item.id, run.nowMs);
        }
        expect(run.score, source.result!.locationHits);
        expect(run.session.result!.accuracy, source.result!.accuracy);
        expect(run.session.result!.forwardLocationAccuracy, 1);
        expect(
          run.session.result!.reverseLocationAccuracy,
          weakReverse ? 0 : 1,
        );
        expect(
          run.phase,
          weakReverse ? RunnerPhase.missed : RunnerPhase.passed,
        );
        expect(run.progress, 1);
        expect(
          run.takeCues().single.kind,
          weakReverse ? RunnerCueKind.lost : RunnerCueKind.won,
        );
      },
    );
  }

  for (final wrongName in [false, true]) {
    test(
      'faces: study, interference, recognition, names and real threshold (wrong name: $wrongName)',
      () async {
        final content = await FacesNamesRunner.loadLibrary();
        final run = FacesNamesRunner(content, 'ru', 174)..resume();
        final source = FacesNamesSession.create(content, '174', 1)..start(0);
        expect(run.session.puzzle.id, source.puzzle.id);
        for (final id in source.puzzle.studiedPersonIds) {
          expect(run.profile!.id, id);
          run.choose(1);
          tickCounting(run, .32);
          run.pause();
          final distance = run.road.z;
          tickCounting(run, 10);
          expect(run.road.z, distance);
          expect(
            run.profile!.id,
            id,
            reason: 'pausing does not skip a portrait',
          );
          run.resume();
          cross(run, 1);
          source.advanceStudy();
        }
        expect(run.session.phase, FacesNamesPhase.interference);
        final prompt = source.currentPrompt!;
        // Arithmetic is a distractor, not one of the four memory points.
        final wrong = prompt.options.indexWhere((n) => n != prompt.answer);
        cross(run, wrong);
        source.answerInterference(prompt.options[wrong]);
        expect(run.score, 0);
        expect(run.session.interferenceCorrect, 0);
        for (final (i, trial) in source.puzzle.trials.indexed) {
          expect(run.portraits.map((p) => p.id), trial.recognitionPersonIds);
          final match = trial.recognitionPersonIds.indexOf(
            trial.targetPersonId,
          );
          cross(run, match);
          source.selectRecognizedFace(trial.recognitionPersonIds[match]);
          expect(run.profile!.id, trial.targetPersonId);
          expect(run.takeCues(), isEmpty);
          final name = wrongName && i == 0
              ? trial.namePersonIds.indexWhere(
                  (id) => id != trial.targetPersonId,
                )
              : trial.namePersonIds.indexOf(trial.targetPersonId);
          cross(run, name);
          source.selectRecalledName(trial.namePersonIds[name], run.nowMs);
        }
        expect(run.session.result!.passed, source.result!.passed);
        expect(run.score, wrongName ? 3 : 4);
        expect(run.phase, wrongName ? RunnerPhase.missed : RunnerPhase.passed);
        expect(run.progress, 1);
      },
    );
  }

  test('mnemonics copy is available in Russian and English', () async {
    for (final locale in ['ru', 'en']) {
      await L.load(locale);
      for (final key in [
        'runnerMemoryPalace',
        'runnerMemoryPalaceDesc',
        'runnerPalaceObjects',
        'runnerFacesNames',
        'runnerFacesNamesDesc',
      ]) {
        expect(L.t(key), isNot(key));
      }
    }
  });
}
