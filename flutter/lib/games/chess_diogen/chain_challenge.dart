import 'package:bishop/bishop.dart' as bishop;

import '../chess_common/board.dart';
import '../scholars_mate/screen.dart' show scholarsPieces;
import 'board.dart' show directions;

part 'chain_challenge_fields.dart';

class ChainChallenge {
  const ChainChallenge({
    required this.id,
    required this.moveBudget,
    required this.maximum,
    required this.proof,
  });

  final String id;

  /// Half-moves, including moves by both sides, from this author's position.
  final int moveBudget;
  final int maximum;

  /// A cooperative legal game prefix from the standard initial position.
  final String proof;

  bishop.Game start() {
    final game = replayChainChess(proof.trim().split(RegExp(r'\s+')));
    if (game == null) throw StateError('Invalid proof for $id');
    return game;
  }
}

final _chainStandard = bishop.Variant.standard().copyWith(
  // A knight on each side is not dead material: the defender's knight can
  // block the last escape square. Keep all ordinary move/king checks.
  materialConditions: bishop.MaterialConditions.standard.copyWith(
    combinedPairMaters: ['B', 'N'],
  ),
);

bishop.Game? replayChainChess(Iterable<String> moves) {
  final game = bishop.Game(variant: _chainStandard);
  for (final move in moves) {
    if (game.gameOver || !game.makeMoveString(move)) return null;
  }
  return game;
}

/// Geometric attacks are independent of turn, check, pins, or target colour.
/// The game engine establishes reachability before a board can score.
Set<int> chainAttackTargets(Map<int, BoardPiece> pieces, int from) {
  final piece = pieces[from];
  if (piece == null) return {};
  final row = from ~/ 8;
  final column = from % 8;
  final type = piece.type.toLowerCase();
  final targets = <int>{};

  void add(int r, int c) {
    if (r >= 0 && r < 8 && c >= 0 && c < 8) {
      final cell = r * 8 + c;
      if (pieces.containsKey(cell)) targets.add(cell);
    }
  }

  switch (type) {
    case 'p':
      final forward = piece.white ? -1 : 1;
      add(row + forward, column - 1);
      add(row + forward, column + 1);
    case 'n':
      for (final (dr, dc) in const [
        (-2, -1),
        (-2, 1),
        (-1, -2),
        (-1, 2),
        (1, -2),
        (1, 2),
        (2, -1),
        (2, 1),
      ]) {
        add(row + dr, column + dc);
      }
    case 'k':
      for (final (dr, dc) in directions) {
        add(row + dr, column + dc);
      }
    case 'b' || 'r' || 'q':
      for (final (dr, dc) in directions) {
        final orthogonal = dr == 0 || dc == 0;
        if ((type == 'b' && orthogonal) || (type == 'r' && !orthogonal)) {
          continue;
        }
        var r = row + dr;
        var c = column + dc;
        while (r >= 0 && r < 8 && c >= 0 && c < 8) {
          final cell = r * 8 + c;
          if (pieces.containsKey(cell)) {
            targets.add(cell);
            break;
          }
          r += dr;
          c += dc;
        }
      }
  }
  return targets;
}

/// The ordered cycle, or empty if there is an extra attack, a dead end,
/// or a cycle that fails to include every man on the board.
List<int> chainCycle(Map<int, BoardPiece> pieces) {
  if (pieces.length < 2) return const [];
  final edges = <int, int>{};
  for (final cell in pieces.keys) {
    final targets = chainAttackTargets(pieces, cell);
    if (targets.length != 1) return const [];
    edges[cell] = targets.single;
  }
  final first = pieces.keys.first;
  final visited = <int>{};
  var next = first;
  while (visited.add(next)) {
    next = edges[next]!;
  }
  return next == first && visited.length == pieces.length
      ? visited.toList()
      : const [];
}

class ChainChallengeRound {
  ChainChallengeRound(this.field) : _game = field.start();

  final ChainChallenge field;
  final bishop.Game _game;
  final _moves = <String>[];

  List<String> get moves => List.unmodifiable(_moves);
  String get fen => _game.fen;
  bool get whiteToMove => _game.turn == bishop.Bishop.white;
  int get remaining => field.moveBudget - _moves.length;
  Map<int, BoardPiece> get pieces => scholarsPieces(fen, whiteBottom: true);
  List<int> get cycle => chainCycle(pieces);
  bool get won => cycle.length == field.maximum;

  List<String> get legalMoves => remaining > 0 && !_game.gameOver && !won
      ? _game.generateLegalMoves().map(_game.toAlgebraic).toList()
      : const [];

  bool play(String move) {
    if (!legalMoves.contains(move) || !_game.makeMoveString(move)) return false;
    _moves.add(move);
    return true;
  }

  void undo() {
    if (_moves.isEmpty) return;
    _game.undo();
    _moves.removeLast();
  }

  void reset() {
    while (_moves.isNotEmpty) {
      undo();
    }
  }
}
