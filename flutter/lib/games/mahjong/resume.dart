import 'dart:math';

import 'model.dart';

const mahjongResumeVersion =
    1; // Web MahjongResume: keep the same snapshot key and fields.
const mahjongPairScore = 20;

typedef MahjongExtent = ({int halfX, int halfY, int layer});

MahjongExtent mahjongExtent(Iterable<Tile> tiles) {
  var halfX = 1, halfY = 1, layer = 0;
  for (final t in tiles) {
    halfX = max(halfX, t.x + 2);
    halfY = max(halfY, t.y + 2);
    layer = max(layer, t.layer);
  }
  return (halfX: halfX, halfY: halfY, layer: layer);
}

class MahjongResume {
  const MahjongResume({
    required this.level,
    required this.tiles,
    required this.pairsTotal,
    required this.matched,
    required this.errors,
    required this.score,
    required this.shufflesUsed,
    required this.undosUsed,
    required this.elapsedMs,
    required this.extent,
    this.practice = false,
    this.firstMoveMs,
    this.planRevisions = 0,
    this.movesBeforeFirstReveal,
    this.moves = 0,
    this.boardWaitMs = 0,
    this.hintsUsed = 0,
  });

  final int level,
      pairsTotal,
      matched,
      errors,
      score,
      shufflesUsed,
      undosUsed,
      elapsedMs;
  final List<Tile> tiles;
  final MahjongExtent extent;
  final bool practice;
  final int? firstMoveMs, movesBeforeFirstReveal;
  final int planRevisions, moves, boardWaitMs, hintsUsed;

  Map<String, Object?> toJson() => {
    'level': level,
    'tiles': [
      for (final t in tiles)
        {'id': t.id, 'x': t.x, 'y': t.y, 'layer': t.layer, 'symbol': t.symbol},
    ],
    'pairsTotal': pairsTotal,
    'matched': matched,
    'errors': errors,
    'score': score,
    'shufflesUsed': shufflesUsed,
    'undosUsed': undosUsed,
    'hintsUsed': hintsUsed,
    'elapsed': elapsedMs / 1000,
    // Optional fields read only in Flutter: keep the draw bounds after higher
    // layers disappear, and keep a lesson non-counting across a reopen.
    'frame': [extent.halfX, extent.halfY, extent.layer],
    'practice': practice,
    'boardWaitMs': boardWaitMs,
    'hiddenStats': {
      'firstMoveMs': firstMoveMs,
      'planRevisions': planRevisions,
      'movesBeforeFirstReveal': movesBeforeFirstReveal,
      'moves': moves,
    },
  };

  static MahjongResume? read(Map<String, Object?>? json) {
    if (json == null) return null;
    final level = json['level'];
    final rows = json['tiles'];
    final total = json['pairsTotal'];
    final matched = json['matched'];
    final errors = json['errors'];
    final score = json['score'];
    final shuffles = json['shufflesUsed'];
    final undos = json['undosUsed'] ?? 0;
    final seconds = json['elapsed'];
    if (level is! int ||
        level < 1 ||
        level > 999 ||
        rows is! List ||
        rows.isEmpty ||
        rows.length > 144 ||
        total is! int ||
        total < 1 ||
        total > 72 ||
        matched is! int ||
        matched < 0 ||
        rows.length != 2 * (total - matched) ||
        errors is! int ||
        errors < 0 ||
        score is! int ||
        score < 0 ||
        shuffles is! int ||
        shuffles < 0 ||
        undos is! int ||
        undos < 0 ||
        seconds is! num ||
        !seconds.isFinite ||
        seconds < 0 ||
        seconds > const Duration(days: 30).inSeconds) {
      return null;
    }
    final ids = <int>{};
    final places = <(int, int, int)>{};
    final tiles = <Tile>[];
    for (final row in rows) {
      if (row is! Map) return null;
      final id = row['id'],
          x = row['x'],
          y = row['y'],
          layer = row['layer'],
          symbol = row['symbol'];
      if (id is! int ||
          !ids.add(id) ||
          x is! int ||
          x < 0 ||
          x > 80 ||
          y is! int ||
          y < 0 ||
          y > 80 ||
          layer is! int ||
          layer < 0 ||
          layer > 8 ||
          !places.add((x, y, layer)) ||
          symbol is! int ||
          symbol < 0 ||
          symbol >= 36) {
        return null;
      }
      tiles.add(Tile(id: id, x: x, y: y, layer: layer, symbol: symbol));
    }
    var extent = mahjongExtent(tiles);
    final frame = json['frame'];
    if (frame case [final int x, final int y, final int layer]) {
      if (x >= extent.halfX &&
          x <= 82 &&
          y >= extent.halfY &&
          y <= 82 &&
          layer >= extent.layer &&
          layer <= 8) {
        extent = (halfX: x, halfY: y, layer: layer);
      }
    }
    final hidden = json['hiddenStats'];
    int? optionalInt(Object? value) =>
        value is int && value >= 0 ? value : null;
    return MahjongResume(
      boardWaitMs: optionalInt(json['boardWaitMs']) ?? (seconds * 1000).round(),
      firstMoveMs: hidden is Map ? optionalInt(hidden['firstMoveMs']) : null,
      planRevisions: hidden is Map
          ? optionalInt(hidden['planRevisions']) ?? 0
          : 0,
      movesBeforeFirstReveal: hidden is Map
          ? optionalInt(hidden['movesBeforeFirstReveal'])
          : null,
      moves: hidden is Map ? optionalInt(hidden['moves']) ?? 0 : 0,
      level: level,
      tiles: tiles,
      pairsTotal: total,
      matched: matched,
      errors: errors,
      score: score,
      shufflesUsed: shuffles,
      undosUsed: undos,
      hintsUsed: optionalInt(json['hintsUsed']) ?? 0,
      elapsedMs: (seconds * 1000).round(),
      extent: extent,
      practice: json['practice'] == true,
    );
  }
}
