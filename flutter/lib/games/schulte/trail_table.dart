import 'dart:math' show Random;

import '../../shell/js_compat.dart';
import 'model.dart';

/// Fixed classic tables for the Search trail. The normal single-game ladder
/// and its language-dependent random deals are separate.
class SchulteTrailTable {
  const SchulteTrailTable._(this.id, this.level, this.params);

  static const route = '/games/schulte';
  static const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  final String id;
  final int level;
  final LevelParams params;

  String get rules => 'schulte-classic-v1|latin|${params.signature}';

  static final all = List<SchulteTrailTable>.unmodifiable([
    for (final side in [3, 4])
      SchulteTrailTable._(
        'schulte/intro-$side',
        1,
        LevelParams(
          gridSize: side,
          contentMode: ContentMode.numbers,
          direction: Direction.forward,
          colorMode: false,
          surpriseStart: false,
          moving: false,
        ),
      ),
    for (var level = 1; level <= schulteLevelsTop; level++)
      SchulteTrailTable._('$route/level/$level', level, LevelParams.of(level)),
  ]);

  static final byId = {for (final table in all) table.id: table};

  SchulteGame deal() => SchulteGame(
    level: level,
    alphabet: _alphabet,
    override: params,
    rnd: _TableRandom(id),
  );

  /// Replaying accepted taps also restores the RNG position on moving tables.
  /// Use the same engine as live input, not a separate snapshot-only model.
  ({SchulteGame board, List<int> moves, int elapsedMs})? restore(
    Map<String, Object?>? snapshot,
  ) {
    if (snapshot == null || snapshot['rules'] != rules) return null;
    final moves = snapshot['moves'];
    final elapsed = snapshot['elapsedMs'];
    if (moves is! List || elapsed is! int || elapsed < 0) return null;
    final board = deal();
    final accepted = <int>[];
    for (final cell in moves) {
      if (cell is! int) return null;
      final result = board.press(cell);
      if (result == PressResult.ignored || result == PressResult.finished) {
        return null;
      }
      accepted.add(cell);
    }
    return (board: board, moves: accepted, elapsedMs: elapsed);
  }
}

/// Use the app's explicit seeded algorithm, not dart:math's SDK-dependent
/// seeded sequence. A runtime upgrade cannot change a published table.
class _TableRandom implements Random {
  _TableRandom(String seed) : _rng = createRng(seed);
  final Rng _rng;

  @override
  double nextDouble() => _rng();

  @override
  int nextInt(int max) => (_rng() * max).floor();

  @override
  bool nextBool() => _rng() < .5;
}
