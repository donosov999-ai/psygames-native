import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/word_pairs_runner.dart';
import 'package:psygames_flutter/games/word_pairs/model.dart';

void _cross(WordPairsRunner run, int lane) {
  final before = run.road.nextRow;
  run.choose(lane);
  for (var i = 0; i < 50 && run.road.nextRow == before; i++) {
    run.advance(.1);
  }
  expect(run.road.nextRow, before + 1);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final errors in [1, 2]) {
    test('all four original pairs must be solved; $errors errors', () async {
      final content = await WordPairsRunner.loadContent();
      final run = WordPairsRunner(content, 'ru', 174)..resume();
      final partners = {for (final p in run.studyPairs) p.left: p.right};
      expect(partners, hasLength(wordPairsLevelParams(1).pairCount));
      expect(run.studySeconds, 28);
      run.choose(2);
      run.advance(10);
      run.pause();
      run.advance(30);
      expect(run.studySeconds, 18);
      expect(run.road.z, 0);
      expect(run.question!.choices, everyElement('—'));
      run.resume();
      run.advance(18);
      expect(run.studyPairs, isEmpty);

      final prompt = run.question!.prompt;
      final chosen = partners[prompt];
      final choices = {...run.visibleOptions};
      expect(run.canRotate, isTrue);
      run.rotateChoices();
      expect({...choices, ...run.visibleOptions}, hasLength(4));
      run.advance(90);
      expect(run.road.nextRow, 0, reason: 'recall has no deadline');
      expect(run.errors, 0);

      for (var i = 0; i < errors; i++) {
        final wrong = run.visibleOptions.indexWhere((w) => w != chosen);
        _cross(run, wrong);
        expect(run.question!.prompt, prompt);
        expect(run.errors, i + 1);
        expect(run.matched, 0);
        expect(run.takeCues().single.kind, RunnerCueKind.gateWrong);
      }
      while (run.question != null) {
        final target = partners[run.question!.prompt];
        if (!run.visibleOptions.contains(target)) run.rotateChoices();
        final right = run.visibleOptions.indexOf(target);
        expect(right, isNonNegative);
        _cross(run, right);
        expect(run.visibleOptions.whereType<String>(), isNot(contains(target)));
      }
      expect(run.matched, partners.length);
      expect(run.score, partners.length - errors);
      expect(run.phase, errors == 1 ? RunnerPhase.passed : RunnerPhase.missed);
      run.restart();
      expect(run.errors, 0);
      expect(run.studyPairs.map((p) => p.left), partners.keys);
    });
  }

  test('unavailable lanes cannot start a crossing', () async {
    final bank = await WordPairsRunner.loadContent();
    final run = WordPairsRunner(bank, 'ru', 174)..resume();
    final partners = {for (final p in run.studyPairs) p.left: p.right};
    run.advance(28);
    for (var i = 0; i < 2; i++) {
      final partner = partners[run.question!.prompt];
      if (!run.visibleOptions.contains(partner)) run.rotateChoices();
      _cross(run, run.visibleOptions.indexOf(partner));
    }
    expect(run.visibleOptions[2], isNull);
    final z = run.road.z;
    run.choose(2);
    run.advance(5);
    expect(run.road.z, z);
    expect(run.errors, 0);
  });
}
