import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/semantic_runner.dart';

import 'runner_counting_new_test.dart' show tickCounting;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'source semantic categories: waiting and middle lane never submit',
    () async {
      final rounds = await SemanticRunner.loadRounds('174');
      final run = SemanticRunner(rounds, category: (key) => key)..resume();
      expect(rounds.map((r) => r.word).toSet(), hasLength(10));
      expect(run.goal, 8);
      for (final (i, row) in rounds.indexed) {
        final station = run.question!;
        expect(station.prompt, row.word);
        expect([station.choices.first, station.choices.last], row.cats);
        final correct = row.cats.indexOf(row.correctCat) * 2;
        expect(station.correctLane, correct);
        run.choose(1);
        tickCounting(run, 3);
        expect(run.road.nextRow, i);
        run.choose(i < 2 ? 2 - correct : correct);
        tickCounting(run, 1.95);
        expect(run.road.nextRow, i + 1);
      }
      expect(run.score, 8);
      expect(run.phase, RunnerPhase.passed);
    },
  );
}
