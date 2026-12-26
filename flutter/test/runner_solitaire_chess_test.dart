import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/solitaire_chess_road.dart';
import 'package:psygames_flutter/games/solitaire_chess/game.dart';
import 'package:psygames_flutter/games/solitaire_chess/ladder.dart';
import 'package:psygames_flutter/games/solitaire_chess/puzzle.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'five exact source boards; retry keeps time and costs a clean solve',
    () async {
      final corpus = await SolitaireCorpus.load();
      const seed = 174;
      final run = SolitaireChessRoad(corpus, seed)..resume();
      expect(run.possible, 5);
      expect(
        run.deck.map((p) => p.id),
        solitaireDeckFor(corpus, 1, seed: seed).map((p) => p.id),
      );
      final original = run.source.board;
      expect(original.count, 3);
      expect(original.dim, 4);
      final (first, last) = solitaireSolution(original).first;
      run.select(first);
      run.select(last);
      expect(run.source.board.code, original.code);
      run.select(first);
      crossCounting(run, run.source.targets.indexOf(last));
      expect(run.source.board.count, 2);
      final time = run.source.secondsLeft;
      run.retryPuzzle();
      expect(run.source.board.code, original.code);
      expect(run.source.secondsLeft, time);
      expect(run.source.restarts, 1);

      for (var i = 0; i < run.possible; i++) {
        while (run.source.verdict == null) {
          final (from, to) = solitaireSolution(run.source.board).first;
          run.select(from);
          crossCounting(run, run.source.targets.indexOf(to));
        }
        expect(run.source.verdict, SolitaireVerdict.solved);
        run.advance(.65);
        run.advance(.4);
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.source.result!.solved, 5);
      expect(run.source.result!.clean, 4);
    },
  );

  test(
    'deadline cancels an incomplete crossing and consumes exactly one board',
    () async {
      final run = await SolitaireChessRoad.load(174)
        ..resume();
      final (from, to) = solitaireSolution(run.source.board).first;
      run.select(from);
      for (var i = 0; i < 179; i++) {
        run.advance(.5);
      }
      run.choose(run.source.targets.indexOf(to));
      run.advance(.6);
      expect(run.road.nextRow, 0);
      expect(run.source.board.count, 3);
      expect(run.source.verdict, SolitaireVerdict.timeout);
      expect(run.source.attempts, hasLength(1));
      for (var i = 0; i < 4; i++) {
        run.advance(.5);
      }
      expect(run.source.step, 1);
      expect(run.source.attempts, hasLength(1));
    },
  );
}
