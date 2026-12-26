import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/find_move/corpus.dart';
import 'package:psygames_flutter/games/find_move/ladder.dart';
import 'package:psygames_flutter/games/runner/find_move_road.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;

int laneFor(FindMoveRoad run, String dest) =>
    List.generate(3, run.target).indexOf(dest);

void advanceFindMoveReview(FindMoveRoad run) {
  for (
    var i = 0;
    i < 31 && run.phase == RunnerPhase.running && run.source.verdict != null;
    i++
  ) {
    run.advance(.08);
  }
}

void solveFindMove(FindMoveRoad run) {
  while (run.source.verdict == null) {
    final move = run.source.puzzle.line[run.source.moveIndex * 2];
    final destination = move.substring(2, 4);
    final fen = run.source.fen;
    run.select(move.substring(0, 2));
    expect(run.source.fen, fen);
    expect(run.source.targets, contains(destination));
    for (var i = 0; i < run.pages && laneFor(run, destination) < 0; i++) {
      run.nextPage();
    }
    crossCounting(run, laneFor(run, destination));
    if (move.length > 4) {
      expect(run.source.promotion, contains(move));
      crossCounting(run, run.source.promotion.indexOf(move));
    }
  }
  expect(run.source.verdict!.ok, isTrue);
  advanceFindMoveReview(run);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Find Move: authentic first deck, delayed hint and clean-solves threshold',
    () async {
      final corpus = await FindMoveCorpus.load();
      for (final hints in [1, 2]) {
        final run = FindMoveRoad(corpus, 174)..resume();
        expect(
          run.deck.map((p) => p.id),
          findMoveDeckFor(corpus, 1, seed: 174).map((p) => p.id),
        );
        expect(run.goal, 4);
        for (var i = 0; i < run.possible; i++) {
          if (i < hints) {
            expect(run.canHint, isFalse);
            for (var tick = 0; tick < 61; tick++) {
              run.advance(.5);
            }
            expect(run.canHint, isTrue);
            run.takeHint();
            expect(run.source.hintSquare, isNotNull);
          }
          expect(run.source.whiteBottom, run.whiteBottom);
          solveFindMove(run);
        }
        expect(run.source.result!.solved, 5);
        expect(run.source.result!.clean, 5 - hints);
        expect(run.phase, hints == 1 ? RunnerPhase.passed : RunnerPhase.missed);
      }
    },
  );

  test('Selecting another board square cannot play a move; late crossing times out', () async {
    final run = await FindMoveRoad.load(174)
      ..resume();
    final move = run.source.puzzle.line.first;
    final sourceFen = run.source.fen;
    run.select(move.substring(0, 2));
    run.select(move.substring(2, 4));
    expect(run.source.fen, sourceFen);
    expect(run.source.attempts, isEmpty);
    run.select(move.substring(0, 2));
    final dest = move.substring(2, 4);
    for (var i = 0; i < run.pages && laneFor(run, dest) < 0; i++) {
      run.nextPage();
    }
    for (var i = 0; i < 119; i++) {
      run.advance(.5);
    }
    run.pause();
    final seconds = run.source.secondsLeft;
    run.advance(.7);
    expect(run.source.secondsLeft, seconds);
    run.resume();
    run.choose(laneFor(run, dest));
    run.advance(.6);
    expect(run.road.nextRow, 0);
    expect(run.source.fen, sourceFen);
    expect(run.source.attempts.single.timeout, isTrue);
    expect(run.aimedGate, isNull);
    advanceFindMoveReview(run);
    for (var i = 1; i < run.possible; i++) {
      solveFindMove(run);
    }
    expect(run.score, 4);
    expect(run.phase, RunnerPhase.passed);
  });
}
