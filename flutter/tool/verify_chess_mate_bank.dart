import 'dart:io';

import 'package:bishop/bishop.dart' as chess;

import 'package:psygames_flutter/games/chess_mate_bank/mate_attempt.dart';
import 'package:psygames_flutter/games/chess_mate_bank/positions.dart';

void require(bool pass, String message) {
  if (!pass) throw StateError(message);
}

/// Independent depth-limited search. Every black reply is adversarial.
/// A position with no moves and no check is a draw.
bool force(chess.Game game, int plies) {
  if (game.checkmate) return game.turn == chess.Bishop.black;
  if (plies == 0) return false;
  final moves = game.generateLegalMoves();
  if (moves.isEmpty) return false;
  final white = game.turn == chess.Bishop.white;
  bool winning(chess.Move move) {
    game.makeMove(move, false);
    final answer = force(game, plies - 1);
    game.undo();
    return answer;
  }

  return white ? moves.any(winning) : moves.every(winning);
}

int verifyTree(chess.Game game, MateTree tree, int plies) {
  if (tree.isEmpty) {
    require(
      game.checkmate && game.turn == chess.Bishop.black,
      'Leaf without mate: ${game.fen}',
    );
    return 1;
  }
  require(plies > 0, 'Branch exceeded target: ${game.fen}');
  final white = game.turn == chess.Bishop.white;
  final expected = <String>{};
  var mates = 0;
  for (final move in game.generateLegalMoves()) {
    final uci = game.toAlgebraic(move);
    final entry = tree[uci];
    game.makeMove(move, false);
    if (!white || force(game, plies - 1)) {
      expected.add(uci);
      require(entry is MateTree, 'Missing continuation $uci');
      mates += verifyTree(game, entry as MateTree, plies - 1);
    }
    game.undo();
  }
  require(
    expected.length == tree.length && expected.containsAll(tree.keys),
    'Extra or refutable continuation: ${game.fen}',
  );
  return mates;
}

void verifyPlay(MatePosition position) {
  final attempt = MateAttempt(position);
  final start = attempt.fen;
  require(attempt.play('a1a1') == MateMove.illegal, 'Illegal move accepted');
  final game = chess.Game(variant: chess.Variant.standard(), fen: start);
  final wrong = game
      .generateLegalMoves()
      .map(game.toAlgebraic)
      .firstWhere((uci) => !position.tree.containsKey(uci));
  require(
    attempt.play(wrong) == MateMove.wrong && attempt.fen == start,
    'Wrong attempt advanced the board',
  );
  var tree = position.tree;
  for (var turn = 0; turn < position.moves; turn++) {
    final move = tree.keys.first;
    final defense = tree[move]! as MateTree;
    require(!attempt.solved, 'Credit before mating move');
    final outcome = attempt.play(move);
    if (defense.isEmpty) {
      require(
        outcome == MateMove.solved && attempt.solved,
        'No credit on checkmate',
      );
      require(attempt.play(move) == MateMove.illegal, 'Input after checkmate');
      return;
    }
    require(
      outcome == MateMove.continued && !attempt.solved,
      'Intermediate move credited',
    );
    require(
      defense.containsKey(attempt.lastMove),
      'Displayed defense is missing from proof',
    );
    tree = defense[attempt.lastMove]! as MateTree;
  }
  throw StateError('Attempt never reached mate');
}

void main() {
  final positions = [...beginnerMates, ...advancedMates];
  require(
    positions.map((p) => p.fen).toSet().length == positions.length,
    'Duplicate FEN',
  );
  var leaves = 0;
  for (final position in positions) {
    final game = chess.Game(
      variant: chess.Variant.standard(),
      fen: position.fen,
    );
    require(!game.inCheck, 'Unexpected starting check');
    final plies = position.moves * 2 - 1;
    require(!force(game, plies - 2 < 0 ? 0 : plies - 2), 'Shorter mate exists');
    final count = verifyTree(game, position.tree, plies);
    require(count > 0, 'No mating line');
    verifyPlay(position);
    leaves += count;
    stdout.writeln(
      '#${position.moves} ${position.fen} · ${position.tree.length} keys · $count mate leaves',
    );
  }
  stdout.writeln('${positions.length} positions, $leaves verified mate leaves');
}
