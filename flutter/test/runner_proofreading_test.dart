import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/proofreading/model.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/proofreading_road.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void pick(ProofreadingRoad run, int id) {
    run.selectRow((id ~/ 8) * 2 + (id % 8) ~/ 4);
    crossCounting(run, id % 4);
  }

  test(
    'full first source grid, render without revealing the target gates',
    () async {
      await ProofScripts.load();
      final run = ProofreadingRoad(231, 'cyrillic')..resume();
      final source = ProofGame(level: 1, rnd: Random(231))..begin();
      expect(run.source.grid.letters, source.grid.letters);
      expect(run.source.grid.targets, source.grid.targets);
      expect(run.source.grid.letters, hasLength(64));
      expect(run.secondsLeft, 64);
      expect(run.source.params.minFoundPct, .8);
      expect({
        for (var r = 0; r < run.rowCount; r++)
          for (var c = 0; c < run.columnCount; c++) run.cellAt(r, c),
      }, hasLength(64));

      for (var i = 0; i < 4; i++) {
        run.hint();
        source.takeHint();
      }
      expect(run.source.hints, 3);
      expect(run.source.hintCell, source.hintCell);
      final wrong = List<int>.generate(
        64,
        (i) => i,
      ).firstWhere((id) => !source.grid.targetIndices.contains(id));
      pick(run, wrong);
      expect(run.source.errors, 1);
      expect(run.wrongAt, wrong);
      expect(run.road.nextRow, 1);
      for (final id in source.grid.targetIndices) {
        pick(run, id);
        expect(run.canAim(id % 4), isFalse);
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.source.omissionPct, 0);
    },
  );

  test('timeout uses source 80% threshold and stops during pause', () async {
    await ProofScripts.load();
    // Find a real board that allows at least one omission at the pass line.
    final seed = Iterable<int>.generate(100).firstWhere(
      (seed) =>
          (ProofGame(level: 1, rnd: Random(seed))..begin()).grid.total >= 5,
    );
    for (final success in [true, false]) {
      final run = ProofreadingRoad(seed, 'cyrillic')..resume();
      final hits = success ? run.goal : run.goal - 1;
      for (final id in run.source.grid.targetIndices.take(hits)) {
        pick(run, id);
      }
      final seconds = run.elapsed;
      run.pause();
      for (var i = 0; i < 150; i++) {
        run.advance(.5);
      }
      expect(run.elapsed, seconds);
      run.resume();
      for (var i = 0; i < 150 && run.phase == RunnerPhase.running; i++) {
        run.advance(.5);
      }
      expect(run.source.finalSec, 64);
      expect(run.source.missed, run.possible - hits);
      expect(run.phase, success ? RunnerPhase.passed : RunnerPhase.missed);
      expect(
        run.road.nextRow,
        hits,
        reason: 'Timeout does not fabricate a crossing',
      );
    }
  });
}
