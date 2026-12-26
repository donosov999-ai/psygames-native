import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/knights_queens/game.dart';
import 'package:psygames_flutter/games/knights_queens/ladder.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/queens_placement_road.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;

int badQueenSquare(QueensPlacementRoad run) {
  final board = run.source.board;
  return Iterable.generate(board.n * board.n).firstWhere(
    (id) =>
        board.canToggle(id) &&
        !board.solutions.any((solution) => solution.contains(id)),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('five source boards, immutable givens and holes, recover through a remove gate', () async {
    final corpus = await KqCorpus.load();
    final run = QueensPlacementRoad(corpus, 174)..resume();
    expect(
      run.deck.map((p) => p.id),
      queensDeckFor(corpus, 1, seed: 174).map((p) => p.id),
    );
    expect(run.source.secondsLeft, 90);
    final initial = run.source.board;
    for (final cell in {...initial.givens, ...initial.holes}) {
      run.selectRow(cell ~/ initial.n);
      expect(run.canAim(cell % initial.n), isFalse);
    }
    void toggle(int cell) {
      run.selectRow(cell ~/ run.columnCount);
      crossCounting(run, cell % run.columnCount);
    }

    final bad = badQueenSquare(run);
    toggle(bad);
    run.checkMistake();
    expect(run.source.mistakeCell, bad);
    toggle(bad);
    expect(run.source.board.placed, isEmpty);
    for (var i = 0; i < run.possible; i++) {
      final board = run.source.board;
      for (final cell in board.solutions.first.difference(board.givens)) {
        toggle(cell);
      }
      expect(run.source.verdict, KqVerdict.solved);
      run.advance(.65);
      run.advance(.4);
    }
    expect(run.phase, RunnerPhase.passed);
    expect(run.source.result!.solved, 5);
    expect(run.score, 4);
  });

  test(
    'retry is not a clean solve and never resets the source clock',
    () async {
      final run = await QueensPlacementRoad.load(174)
        ..resume();
      run.advance(.6);
      final time = run.source.secondsLeft;
      run.retryPuzzle();
      expect(run.source.retries, 1);
      expect(run.source.secondsLeft, time);
      expect(run.selectedRow, isNull);
      for (var i = 0; i < 180; i++) {
        run.advance(.5);
      }
      expect(run.source.attempts.single.clean, isFalse);
      expect(run.source.verdict, KqVerdict.timeout);
      expect(
        run.road.nextRow,
        0,
        reason: 'Deadline must not invent a queen placement',
      );
    },
  );
}
