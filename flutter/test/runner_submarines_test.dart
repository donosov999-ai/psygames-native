import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/submarines_road.dart';
import 'package:psygames_flutter/games/submarines/model.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;

void main() {
  void fire(SubmarinesRoad run, Cell cell) {
    final (row, col) = cell;
    run.selectRow(row * 2 + col ~/ 3);
    crossCounting(run, col % 3);
  }

  test(
    'first sea and budget are identical; only crossing fires a new shot',
    () {
      const seed = 571;
      final expected = SubBoard.deal(1, Random(seed));
      final run = SubmarinesRoad(seed)..resume();
      expect(run.size, 6);
      expect(run.board.sea.ships, expected.sea.ships);
      expect(run.board.budget, expected.budget);
      expect(run.board.bot, expected.bot);
      expect({
        for (var r = 0; r < run.rowCount; r++)
          for (var c = 0; c < run.columnCount; c++) run.cellAt(r, c),
      }, hasLength(36));
      run.selectRow(0);
      run.choose(0);
      expect(run.shots, 0);
      run.pause();
      for (var i = 0; i < 5; i++) {
        run.advance(.7);
      }
      expect(run.shots, 0);
      run.resume();
      fire(run, (0, 0));
      expect(run.shots, 1);
      expect(run.canAim(0), isFalse);
      expected.sea.fire(0, 0);

      for (final (r, c) in expected.sea.ships.values.expand((v) => v)) {
        if (expected.sea.shots.containsKey((r, c))) continue;
        fire(run, (r, c));
        expected.sea.fire(r, c);
        expect(run.board.sea.shots, expected.sea.shots);
        expect(run.board.sea.sunk, expected.sea.sunk);
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.points, 100 + (run.board.budget - run.shots) * 10);
    },
  );

  test('running out of shots applies the original loss and stopped budget', () {
    final seed = Iterable<int>.generate(100)
        .firstWhere((s) => SubBoard.deal(1, Random(s)).budget < 36);
    final run = SubmarinesRoad(seed)..resume();
    final avoid = run.board.sea.ships.values.first.first;
    final staged = [
      for (var r = 0; r < run.size; r++)
        for (var c = 0; c < run.size; c++)
          if ((r, c) != avoid) (r, c),
    ];
    for (final cell in staged.take(run.board.budget)) {
      fire(run, cell);
    }
    expect(run.phase, RunnerPhase.missed);
    expect(run.shots, run.board.budget);
    expect(run.points, run.board.sea.sunk.length * 20);
  });
}
