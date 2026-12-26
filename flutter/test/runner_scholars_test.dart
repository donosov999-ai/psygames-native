import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/scholars_runner.dart';
import 'package:psygames_flutter/games/scholars_mate/check.dart';
import 'package:psygames_flutter/games/scholars_mate/deck.dart';

void tickChess(ScholarsRunner run, double seconds) {
  for (var i = 0; i < (seconds * 40).ceil(); i++) {
    run.advance(.025);
  }
}

String runnerMate(ScholarsPuzzle puzzle) =>
    puzzle.solutions.firstWhere((move) => check(puzzle, move).mated);

String runnerWrongChessMove(ScholarsPuzzle puzzle, String source) {
  final fen = shownFen(puzzle);
  return movesFrom(fen, source)
      .map((target) => completeMove(fen, '$source$target'))
      .firstWhere((move) => !check(puzzle, move).correct);
}

int _aim(ScholarsRunner run, String move) {
  run.select(move.substring(0, 2));
  final to = move.substring(2, 4);
  expect(run.legalTargets, contains(to));
  for (var i = 0; i < 12 && !run.destinations.contains(to); i++) {
    run.nextPage();
  }
  final lane = run.destinations.indexOf(to);
  expect(lane, isNonNegative);
  run.choose(lane);
  return lane;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'only a native crossing moves a piece and pages cover every legal target',
    () async {
      final run = ScholarsRunner(await ScholarsCorpus.load(), 174)..resume();
      final mate = runnerMate(run.deck.first);
      final fen = run.fen;
      run.select(mate.substring(0, 2));
      final legal = run.legalTargets.toSet();
      expect(legal.length, greaterThan(3));
      final available = <String>{};
      for (var i = 0; i < (legal.length + 2) ~/ 3; i++) {
        available.addAll(run.destinations.whereType<String>());
        run.nextPage();
      }
      expect(available, legal);
      run.select(
        mate.substring(2, 4),
      ); // Board taps must never play a destination.
      expect(run.fen, fen);
      expect(run.progress, 0);
      run.choose(1);
      tickChess(run, .8);
      expect(run.road.z, 0);

      _aim(run, mate);
      tickChess(run, .25);
      expect(run.road.z, greaterThan(0));
      expect(run.fen, fen);
      final z = run.road.z;
      final remaining = run.seconds;
      run.pause();
      tickChess(run, 3);
      expect(run.seconds, remaining);
      expect(run.road.z, z);
      run.resume();
      tickChess(run, 1.13);
      expect(run.fen, isNot(fen));
      expect(run.score, 1);
      expect(
        run.position,
        0,
        reason: 'show the applied checkmate before advancing',
      );
      expect(run.lastMove!.answer, mate);
      expect(run.takeCues().single.kind, RunnerCueKind.gateCorrect);
      tickChess(run, 1);
      expect(run.position, 1);
      expect(run.selected, isNull);
      expect(run.seconds, 20);
    },
  );

  test(
    'original eight positions: one timeout and one legal wrong move still pass',
    () async {
      final run = ScholarsRunner(await ScholarsCorpus.load(), 174)..resume();
      expect(run.possible, 8);
      expect(run.goal, 6);
      final first = run.fen;
      tickChess(run, 21.4);
      expect(run.lastMove!.timeout, isTrue);
      expect(run.fen, first);
      expect(run.score, 0);
      tickChess(run, 1.7);
      expect(run.position, 1);
      final puzzle = run.deck[1];
      final wrong = runnerWrongChessMove(
        puzzle,
        runnerMate(puzzle).substring(0, 2),
      );
      _aim(run, wrong);
      tickChess(run, 1.4);
      expect(run.lastMove!.answer, wrong);
      expect(run.lastMove!.correct, isFalse);
      expect(run.fen, check(puzzle, wrong).fenAfter);
      tickChess(run, 1.6);
      for (var i = 2; i < 8; i++) {
        expect(run.position, i);
        _aim(run, runnerMate(run.deck[i]));
        tickChess(run, 2);
      }
      expect(run.score, 6);
      expect(run.phase, RunnerPhase.passed);
      expect(run.road.nextRow, 8);
      expect(run.takeCues().last.kind, RunnerCueKind.won);
    },
  );

  test(
    'ignoring every gate completes as a failure once, without phantom moves',
    () async {
      final run = ScholarsRunner(await ScholarsCorpus.load(), 174)..resume();
      tickChess(run, 200);
      expect(run.phase, RunnerPhase.missed);
      expect(run.score, 0);
      expect(run.progress, 1);
      final cues = run.takeCues();
      expect(
        cues.where((c) => c.kind == RunnerCueKind.gateWrong),
        hasLength(8),
      );
      expect(cues.where((c) => c.kind == RunnerCueKind.lost), hasLength(1));
      run.restart();
      expect(run.phase, RunnerPhase.ready);
      expect(run.fen, shownFen(run.deck.first));
    },
  );
}
