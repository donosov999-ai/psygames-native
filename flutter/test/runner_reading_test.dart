import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/model.dart';
import 'package:psygames_flutter/games/rmet/model.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/reading_runner.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_counting_new_test.dart' show tickCounting;

void cross(LanePilotRun run, int lane) {
  final row = run.road.nextRow;
  run.choose(lane);
  expect(run.road.nextRow, row, reason: 'a tap selects but does not submit');
  tickCounting(run, 1.8);
  expect(run.road.nextRow, row + 1, reason: 'the physical crossing submits');
}

void spell(AnagramRunner run, String word) {
  for (final letter in word.runes.map(String.fromCharCode)) {
    cross(run, run.question!.choices.indexOf(letter));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'classical Anagrams: unlimited think time, reset, retry, skip, full deal',
    () async {
      final bank = await WordBank.load('en');
      final run = AnagramRunner(bank, 174)..resume();
      final source = ClassicGame(
        bank: bank,
        level: AnagramRunner.level,
        rnd: Random(174),
      );
      final target = source.next().target;
      expect(run.word.target, target);
      expect(run.word.letters, hasLength(4));
      tickCounting(run, 80);
      expect(run.road.z, 0);
      cross(run, 0);
      expect(run.assembled, hasLength(1));
      expect(run.question!.choices.first, '—');
      run.choose(0);
      tickCounting(run, 5);
      expect(run.assembled, hasLength(1));
      run.clearLetters();
      expect(run.assembled, isEmpty);

      final letters = run.word.letters;
      final wrong = [
        for (var a = 0; a < 4; a++)
          for (var b = 0; b < 4; b++)
            for (var c = 0; c < 4; c++)
              for (var d = 0; d < 4; d++)
                if ({a, b, c, d}.length == 4)
                  '${letters[a]}${letters[b]}${letters[c]}${letters[d]}',
      ].firstWhere((candidate) => !source.accepts(candidate));
      spell(run, wrong);
      expect(run.lastCorrect, isFalse);
      expect(run.word.target, target);
      expect(run.completed, 0);
      expect(run.assembled, isEmpty);
      expect(run.takeCues().single.kind, RunnerCueKind.gateWrong);
      tickCounting(run, .8);

      final seen = {target};
      spell(run, target);
      expect(run.score, 1);
      expect(run.completed, 1);
      expect(run.lastCorrect, isTrue);
      expect(seen.add(run.word.target), isTrue);
      tickCounting(run, .8);
      final row = run.road.nextRow;
      run.skipWord();
      expect(run.road.nextRow, row);
      expect(run.completed, 2);
      expect(run.score, 1);
      while (run.phase == RunnerPhase.running) {
        expect(seen.add(run.word.target), isTrue);
        spell(run, run.word.target);
        tickCounting(run, .8);
      }
      expect(seen, hasLength(10));
      expect(run.score, 9);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test(
    'Anagrams accepts a different valid permutation from the actual bank',
    () async {
      final bank = await WordBank.load('en');
      String signature(String word) => (word.runes.toList()..sort()).join(',');
      final source = <String, Set<String>>{};
      for (final word in bank.classicBank(4)) {
        final upper = word.toUpperCase();
        (source[signature(upper)] ??= {}).add(upper);
      }
      final run =
          Iterable.generate(
              500,
              (seed) => AnagramRunner(bank, seed),
            ).firstWhere(
              (run) => source[signature(run.word.target)]!.length > 1,
            )
            ..resume();
      final expected = run.word.target;
      final other = source[signature(expected)]!.firstWhere(
        (w) => w != expected,
      );
      spell(run, other);
      expect(run.score, 1);
      expect(run.completed, 1);
      expect(run.word.target, isNot(expected));
    },
  );

  for (final errors in [3, 4]) {
    test(
      'emotion deck uses the source score and nine real eyes ($errors errors)',
      () async {
        final content = await EmotionRunner.readContent();
        final run = EmotionRunner(content, 'ru', 174)..resume();
        final source = RmetSession.start(content, 'ru', 9, seed: 174);
        final files = <String>{};
        for (var i = 0; i < 9; i++) {
          expect(run.session.currentFile, source.currentFile);
          expect(files.add(run.session.currentFile!), isTrue);
          expect(run.question!.choices, source.options);
          final answer = run.question!.correctLane;
          final lane = i < errors ? (answer + 1) % 4 : answer;
          source.answer(source.options[lane], 100);
          source.next();
          cross(run, lane);
          tickCounting(run, .8);
        }
        expect(run.score, source.metrics.hits);
        expect(run.session.metrics.meanRtMs, greaterThan(0));
        expect(
          run.phase,
          source.metrics.passed ? RunnerPhase.passed : RunnerPhase.missed,
        );
      },
    );
  }

  test('new public copy is bundled in both Russian and English', () async {
    for (final locale in ['ru', 'en']) {
      await L.load(locale);
      for (final key in [
        'runnerAnagrams',
        'runnerAnagramsDesc',
        'runnerAnagramSkip',
        'runnerEmotion',
        'runnerEmotionDesc',
        'runnerEmotionImage',
      ]) {
        expect(L.t(key), isNot(key));
      }
    }
  });
}
