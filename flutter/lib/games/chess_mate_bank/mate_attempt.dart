import 'package:bishop/bishop.dart' as chess;

enum MateMove { illegal, wrong, continued, solved }

/// Children contain every winning white move, or every legal black defense.
typedef MateTree = Map<String, Object?>;

class MatePosition {
  const MatePosition(this.fen, this.moves, this.tree);

  final String fen;
  final int moves;
  final MateTree tree;
}

class MateAttempt {
  MateAttempt(this.position, {this.defenseOffset = 0})
    : _game = chess.Game(variant: chess.Variant.standard(), fen: position.fen),
      _tree = position.tree,
      remaining = position.moves;

  final MatePosition position;
  final int defenseOffset;
  final chess.Game _game;
  MateTree _tree;
  int remaining;
  bool solved = false;
  String? lastMove;

  String get fen => _game.fen;

  List<String> legalMovesFrom(String square) => [
    for (final move in _game.generateLegalMoves().map(_game.toAlgebraic))
      if (move.startsWith(square)) move,
  ];

  MateMove play(String uci) {
    if (solved) return MateMove.illegal;
    final move = _game
        .generateLegalMoves()
        .where((move) => _game.toAlgebraic(move) == uci)
        .firstOrNull;
    if (move == null) return MateMove.illegal;
    final reply = _tree[uci] as MateTree?;
    if (reply == null) return MateMove.wrong;
    if (!_game.makeMove(move, false)) return MateMove.illegal;
    remaining--;
    if (_game.checkmate) {
      lastMove = uci;
      solved = true;
      return MateMove.solved;
    }
    final defenses = reply.keys.toList();
    final choice =
        (defenseOffset + position.moves - remaining - 1) % defenses.length;
    final defense = defenses[choice];
    if (!_game.makeMoveString(defense)) {
      throw StateError('Invalid authored defense: $defense');
    }
    lastMove = defense;
    _tree = reply[defense]! as MateTree;
    return MateMove.continued;
  }
}
