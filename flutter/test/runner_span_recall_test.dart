import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/ospan/model.dart' as ospan;
import 'package:psygames_flutter/games/reading_span/model.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/span_recall_road.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_counting_new_test.dart' show tickCounting;
import 'runner_counting_puzzles_test.dart' show crossCounting;

void enter(SpanRecallRoad run, String token) {
  expect(run.bank, contains(token));
  while (!run.pageChoices.contains(token)) {
    run.pageBy(1);
  }
  crossCounting(run, run.pageChoices.indexOf(token));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'reading uses three source sentences and the source last-word score',
    () async {
      const seed = 175;
      final run = await ReadingSpanRoad.load(seed, 'ru');
      run.resume();
      final source = rspanDeal(
        run.pool,
        3,
        const [],
        Random(seed).nextDouble,
      ).picked;
      final expected = [
        for (final sentence in source) sentence.last('ru').toLowerCase().trim(),
      ];
      expect(run.possible, 3);
      expect(run.holdMs, 0);
      final initialZ = run.road.z;
      tickCounting(run, 25);
      expect(run.road.z, initialZ, reason: 'reading is untimed');
      for (final (i, sentence) in source.indexed) {
        expect(run.stimulus, sentence.text('ru'));
        final decision = i == 0 ? !sentence.ok : sentence.ok;
        crossCounting(run, decision ? 0 : 2);
      }
      expect(run.judgeHits, 2);
      expect(run.recalling, isTrue);
      expect(run.stimulus, isEmpty);
      expect(run.bank, containsAll(expected));
      expect(run.bank.length, inInclusiveRange(4, 6));
      final bank = [...run.bank];
      run.takeCues();
      for (final word in expected) {
        enter(run, word);
        expect(run.recallErrors, isNull);
        expect(run.score, 0);
        expect(run.bank, bank);
      }
      expect(
        run.takeCues().map((cue) => cue.kind),
        everyElement(RunnerCueKind.boardMove),
      );
      run.undoToken();
      expect(run.draft, expected.take(2));
      enter(run, expected.last);
      run.toggleSend();
      expect(run.phase, RunnerPhase.running);
      crossCounting(run, 1);
      expect(run.phase, RunnerPhase.passed);
      expect(run.score, 3);
      expect(run.sourceScore, rspanScore(3, 2, 0));
      run.restart();
      expect(run.draft, isEmpty);
      expect(run.recallErrors, isNull);
      expect(run.stimulus, source.first.text('ru'));
    },
  );

  for (final extra in [false, true]) {
    test(
      'OSpan uses source equations, 1.1s reveal and validates the whole row (extra=$extra)',
      () {
        const seed = 650;
        final run = OspanRoad(seed, 'ru')..resume();
        final random = Random(seed).nextDouble;
        final answers = <String>[];
        expect(run.possible, 3);
        expect(run.bank, ospan.lettersRu);
        for (var i = 0; i < run.possible; i++) {
          final equation = ospan.makeEquation(0, false, random);
          final letter = run.bank[(random() * run.bank.length).floor()];
          answers.add(letter);
          expect(run.stimulus, '${equation.left} = ${equation.right}');
          expect(run.visibleToken, isNull);
          crossCounting(run, equation.isCorrect ? 2 : 0);
          expect(run.visibleToken, letter);
          final after = run.road.nextRow;
          run.choose(0);
          run.advance(.55);
          run.advance(.549);
          expect(run.visibleToken, letter);
          expect(run.road.nextRow, after);
          run.pause();
          tickCounting(run, 5);
          expect(run.visibleToken, letter);
          run.resume();
          run.advance(.002);
          expect(run.visibleToken, isNull);
          expect(
            run.stage,
            i == 2 ? SpanRoadStage.recall : SpanRoadStage.judge,
          );
        }
        expect(run.judgeHits, 0);
        for (final token in [...answers, if (extra) answers.first]) {
          enter(run, token);
          expect(run.recallErrors, isNull);
        }
        run.toggleSend();
        crossCounting(run, 1);
        expect(run.score, 3);
        expect(run.recallErrors, extra ? 1 : 0);
        expect(run.phase, extra ? RunnerPhase.missed : RunnerPhase.passed);
      },
    );
  }

  test(
    'no options or tokens are visible in the source retention phase',
    () async {
      final base = await ReadingSpanRoad.load(17, 'en');
      final run = ReadingSpanRoad(
        17,
        'en',
        base.pool.take(4).toList(),
        level: 3,
      )..resume();
      expect(run.holdMs, 700);
      for (var i = 0; i < run.possible; i++) {
        crossCounting(run, 0);
      }
      expect(run.stage, SpanRoadStage.hold);
      expect(run.inputUnlocked, isFalse);
      expect(run.stimulus, isEmpty);
      expect(run.gates.toSet(), {'—'});
      tickCounting(run, .71);
      expect(run.recalling, isTrue);
      run.toggleSend();
      crossCounting(run, 1);
      expect(
        run.recallErrors,
        4,
        reason: 'omitting all words is a real submitted miss',
      );
      expect(run.phase, RunnerPhase.missed);
    },
  );

  test(
    'both locales include the separate scores, instructions and navigation',
    () async {
      for (final locale in ['ru', 'en']) {
        await L.load(locale);
        for (final k in [
          'runnerReadingSpan',
          'runnerOspan',
          'runnerSpanSenseQuestion',
          'runnerSpanRecallWords',
          'runnerSpanEdit',
          'runnerSpanHold',
          'runnerReadingSpanResults',
          'runnerOspanResults',
          'runnerSpanNext',
        ]) {
          expect(L.t(k), isNot(k));
        }
      }
    },
  );
}
