import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/chess_blind/game.dart';
import 'package:psygames_flutter/games/chess_blind/positions.dart';
import 'package:psygames_flutter/games/runner/chess_blind_road.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;

List<(String, String, int)> piecesOf(ChessBlindRoad run) => [
  for (final p in run.pieces) (p.type, p.white ? 'w' : 'b', p.sq),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'eight seconds exposure and the exact masked source move with frozen pause',
    () async {
      final corpus = await PositionCorpus.load();
      final example = ChessBlindGame.start(
        level: 1,
        corpus: corpus,
        random: Random(174),
      );
      final run = ChessBlindRoad(corpus, 174)..resume();
      expect(run.exposeLeft, 8);
      expect(run.masked, isFalse);
      expect(run.canAim(1), isFalse);
      expect(piecesOf(run), [
        for (final p in example.start) (p.type, p.white ? 'w' : 'b', p.sq),
      ]);
      for (var i = 0; i < 15; i++) {
        run.advance(.5);
      }
      expect(run.masked, isFalse);
      run.pause();
      run.advance(.7);
      expect(run.masked, isFalse);
      run.resume();
      run.advance(.58);
      expect(run.masked, isTrue);
      expect(run.source.phase, ChessBlindPhase.blind);
      expect(run.shownMoves, 0);
      run.advance(.6);
      expect(run.highlightedFrom, example.moves.single.from);
      expect(run.highlightedTo, example.moves.single.to);
      run.advance(.55);
      expect(run.shownMoves, 1);
      expect(piecesOf(run), [
        for (final p in example.finalPieces)
          (p.type, p.white ? 'w' : 'b', p.sq),
      ]);
      run.advance(.7);
      expect(run.source.phase, ChessBlindPhase.blind);
      run.advance(.5);
      expect(run.source.phase, ChessBlindPhase.quiz);
      expect(run.source.asked, 0);
      expect(run.options, example.questions.first.options);
      expect(run.options, hasLength(6));
    },
  );

  test('all original questions, freely ordered, with one-miss pass and two-miss fail', () async {
    final corpus = await PositionCorpus.load();
    for (final errors in [1, 2]) {
      final run = ChessBlindRoad(corpus, 174)..resume();
      for (var i = 0; i < 22; i++) {
        run.advance(.5);
      }
      for (var i = 0; i < run.possible; i++) {
        final square = run.source.pendingSquares.last;
        run.selectQuestion(square);
        final q = run.source.current!;
        expect(q.sq, square);
        final correct = q.options.indexOf('${q.type}${q.white ? 'w' : 'b'}');
        final answer = i < errors ? (correct + 1) % q.options.length : correct;
        run.selectBank(answer ~/ 3);
        expect(run.source.asked, i);
        crossCounting(run, answer % 3);
        expect(run.source.asked, i + 1);
        expect(run.reveal!.question.sq, square);
        expect(run.canAim(answer % 3), isFalse);
        run.advance(.75);
        run.advance(.75);
      }
      expect(run.source.errors, errors);
      expect(run.phase, errors == 1 ? RunnerPhase.passed : RunnerPhase.missed);
    }
  });
}
