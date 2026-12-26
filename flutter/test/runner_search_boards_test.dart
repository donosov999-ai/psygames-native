import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/find_differences/model.dart' as fd;
import 'package:psygames_flutter/games/kids_find/model.dart' as odd;
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/search_board_roads.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;

void advanceSearch(SearchBoardRoad run, double seconds) {
  while (seconds > 1e-9) {
    final dt = min(seconds, .25);
    run.advance(dt);
    seconds -= dt;
  }
}

void selectAndCross(SearchBoardRoad run, int cell) {
  final options = [
    for (var r = 0; r < run.rowCount; r++)
      for (var c = 0; c < run.columnCount; c++)
        if (run.cellAt(r, c) == cell) (r, c),
  ];
  final (row, col) = options.single;
  run.selectRow(row);
  crossCounting(run, col);
}

Object picture(List<fd.Shape> shapes) => [
  for (final s in shapes) (s.x, s.y, s.size, s.sprite, s.rot),
];

void main() {
  for (final wrong in [1, 2]) {
    test('Find the Odd One: wrong tries stay on the same board ($wrong)', () {
      const seed = 162;
      final rnd = Random(seed);
      final run = OddFindRoad(seed)..resume();
      expect(run.possible, 5);
      expect(run.question!.choices, everyElement('—'));
      for (var i = 0; i < run.possible; i++) {
        final board = odd.FindBoard.deal(1, rnd);
        expect(run.board.items, board.items);
        expect(run.board.unique, isTrue);
        if (i == 0) {
          for (var j = 0; j < wrong; j++) {
            selectAndCross(run, (board.target + 1) % 9);
            expect(run.score, 0);
            expect(run.board.items, board.items);
          }
        }
        selectAndCross(run, board.target);
        expect(run.inputUnlocked, isFalse);
        expect(run.score, i + 1);
        advanceSearch(run, .46);
      }
      expect(run.errors, wrong);
      expect(run.phase, wrong == 1 ? RunnerPhase.passed : RunnerPhase.missed);
    });
  }

  for (final miss in [false, true]) {
    test('Differences: all three real paired scenes, deadline ($miss)', () {
      const seed = 523;
      final rnd = Random(seed).nextDouble;
      final run = DifferencesRoad(seed)..resume();
      final cfg = fd.levelParams(1);
      for (var round = 1; round <= cfg.rounds; round++) {
        final normal = fd.generateScene(
          DifferencesRoad.width,
          DifferencesRoad.height,
          cfg.objectCount,
          cfg.spriteAlphabet,
          rnd,
        );
        final comparison = fd.withDifference(
          normal,
          cfg.diffCount,
          cfg.spriteAlphabet,
          rnd,
          subtlety: cfg.subtlety,
        );
        expect(picture(run.original), picture(normal));
        expect(picture(run.comparison), picture(comparison.shapes));
        expect(run.round, round);
        expect(run.remaining, 40);
        if (miss && round == 1) {
          run.pause();
          advanceSearch(run, 2);
          expect(run.remaining, 40);
          run.resume();
          advanceSearch(run, 39.8);
          final target = comparison.diffIdx.first;
          final shape = normal[target];
          run.selectRow(shape.y ~/ 80);
          run.choose(shape.x ~/ 80);
          final visited = run.road.nextRow;
          advanceSearch(run, .3);
          expect(run.road.nextRow, visited);
          expect(run.lastRoundCleared, isFalse);
        } else {
          final foil = List.generate(
            normal.length,
            (i) => i,
          ).firstWhere((i) => !comparison.diffIdx.contains(i));
          selectAndCross(run, foil);
          expect(run.found, isEmpty);
          for (final correct in comparison.diffIdx) {
            selectAndCross(run, correct);
          }
          expect(run.lastRoundCleared, isTrue);
          expect(run.found, comparison.diffIdx.toSet());
        }
        expect(run.inputUnlocked, isFalse);
        for (var step = 0; step < 150 && run.reviewing; step++) {
          run.advance(.005);
        }
        expect(run.reviewing, isFalse);
      }
      expect(run.score, miss ? 2 : 3);
      expect(run.phase, miss ? RunnerPhase.missed : RunnerPhase.passed);
    });
  }
}
