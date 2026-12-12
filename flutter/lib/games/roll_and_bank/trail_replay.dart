import 'model.dart';

/// A versioned, checkpointable source for the trail's die. Ordinary play keeps
/// its existing Random. Store the cursor, rather than asking a newly seeded
/// random object to guess how many rolls the bot and the player already made.
class TrailRollDice {
  TrailRollDice(int seed) : _state = seed & 0xffffffff {
    if (_state == 0) _state = 0xa341316c;
  }

  int _state;
  int get state => _state;

  int next() {
    while (true) {
      var value = _state;
      value ^= (value << 13) & 0xffffffff;
      value ^= value >>> 17;
      value ^= (value << 5) & 0xffffffff;
      _state = value;
      // Rejection removes the three residues that would otherwise introduce
      // a modulo bias. The result is a fair six-faced die.
      if (value <= 0xfffffffc) return (value - 1) % 6 + 1;
    }
  }
}

class RollAndBankReplay {
  const RollAndBankReplay({
    required this.moves,
    required this.diceState,
    required this.elapsedMs,
    required this.botRemainingMs,
    required this.usedLesson,
  });

  /// 0 is a bank by the current side; 1–6 are the exact rolled faces.
  final List<int> moves;
  final int diceState;
  final int elapsedMs;
  final int? botRemainingMs;
  final bool usedLesson;

  Map<String, Object?> encode(int level) => {
    'version': 1,
    'level': level,
    'moves': moves.toList(),
    'dice': diceState,
    'elapsedMs': elapsedMs,
    'botRemainingMs': ?botRemainingMs,
    'usedLesson': usedLesson,
  };

  /// Restore the model through its own legal transitions, so its board and
  /// risk metrics cannot start disagreeing about the same prior turn.
  static RollAndBankReplay? restore(
    Map<String, Object?> raw, {
    required int level,
    required RollAndBank game,
    required int botDelayMs,
  }) {
    final moves = raw['moves'];
    final dice = raw['dice'];
    final elapsed = raw['elapsedMs'];
    final remaining = raw['botRemainingMs'];
    final lesson = raw['usedLesson'];
    if (raw['version'] != 1 ||
        raw['level'] != level ||
        moves is! List ||
        moves.any((move) => move is! int || move < 0 || move > 6) ||
        dice is! int ||
        dice <= 0 ||
        dice > 0xffffffff ||
        elapsed is! int ||
        elapsed < 0 ||
        (remaining != null &&
            (remaining is! int || remaining < 0 || remaining > botDelayMs)) ||
        lesson is! bool) {
      return null;
    }
    final history = moves.cast<int>();
    for (final move in history) {
      if (game.over) return null;
      if (move == 0) {
        if (game.unbanked(game.side) <= 0) return null;
        game.bank();
      } else {
        game.roll(move);
      }
    }
    if (game.over || (game.side == 1) != (remaining != null)) return null;
    return RollAndBankReplay(
      moves: history,
      diceState: dice,
      elapsedMs: elapsed,
      botRemainingMs: remaining as int?,
      usedLesson: lesson,
    );
  }
}
