import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/json_asset.dart';
import 'package:psygames_flutter/games/runner/lexical_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_counting_new_test.dart' show tickCounting;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'real English deck is balanced, pseudowords absent, 12/14 clears',
    () async {
      final trials = await LexicalRunner.loadTrials('174');
      final corpus =
          await loadJsonAsset('assets/vocab/translation-vocab.json') as List;
      final real = {for (final row in corpus) (row as Map)['en']};
      expect(trials.where((t) => t.isWord), hasLength(7));
      expect(trials.where((t) => !t.isWord), hasLength(7));
      expect(trials.map((t) => t.text).toSet(), hasLength(14));
      for (final trial in trials) {
        expect(trial.lang, 'en');
        expect(real.contains(trial.text), trial.isWord);
      }
      final run = LexicalRunner(trials, yes: 'Word', no: 'Not a word')
        ..resume();
      expect(run.goal, 12);
      for (final (i, trial) in trials.indexed) {
        expect(run.question!.prompt, trial.text);
        if (i == 0) {
          run.choose(trial.isWord ? 2 : 0);
        } else if (i != 1) {
          run.choose(trial.isWord ? 0 : 2);
        }
        tickCounting(run, 2.5);
        expect(run.road.nextRow, i);
        if (i == 1) {
          run.pause();
          tickCounting(run, 3);
          expect(run.road.nextRow, i);
          run.resume();
        }
        tickCounting(run, .5);
        expect(run.road.nextRow, i + 1);
        if (i == 1) expect(run.lastAnswer!.lane, 0);
      }
      expect(run.score, 12);
      expect(run.phase, RunnerPhase.passed);
    },
  );
}
