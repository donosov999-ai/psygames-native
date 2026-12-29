const numberChainsRoute = '/games/number-chains';

enum ChainDifficulty {
  easy(4, 5, 3),
  medium(5, 7, 5),
  hard(6, 7, 7);

  const ChainDifficulty(this.columns, this.rows, this.ranks);
  final int columns, rows, ranks;
  int get size => columns * rows;
  String get gameId => 'number_chains_$name';
  String get route =>
      this == medium ? numberChainsRoute : '$numberChainsRoute?mode=$name';
  static const courseLength = 13;
  static int goalAt(int level) => 1 << (2 + level.clamp(1, courseLength));
}

class ChainBoard {
  ChainBoard(this.difficulty, List<int> tiles, this.seed, {this.score = 0})
    : tiles = List.unmodifiable(tiles);

  final ChainDifficulty difficulty;
  final List<int> tiles;
  final int seed, score;
  static const goal = 32768;

  static int _advance(int seed) => (1664525 * seed + 1013904223) & 0xffffffff;
  static int _draw(ChainDifficulty difficulty, int seed) =>
      2 << ((seed >> 16) % difficulty.ranks);

  factory ChainBoard.deal(ChainDifficulty difficulty, int seed) {
    final tiles = List.generate(difficulty.size, (_) {
      seed = _advance(seed);
      return _draw(difficulty, seed);
    });
    // Guarantee a starting pair without prescribing the first move.
    tiles[1] = tiles[0];
    return ChainBoard(difficulty, tiles, seed);
  }

  factory ChainBoard.course(ChainDifficulty difficulty, int level) {
    final deal = ChainBoard.deal(difficulty, 81 + (level - 1) * 7919);
    final ceiling = ChainDifficulty.goalAt(level) ~/ 2;
    final cells = deal.tiles.map((value) => value.clamp(2, ceiling)).toList();
    if (level <= 2) cells[0] = cells[1] = ceiling;
    return ChainBoard(difficulty, cells, deal.seed);
  }

  bool adjacent(int a, int b) {
    final width = difficulty.columns;
    return a != b &&
        (a % width - b % width).abs() <= 1 &&
        (a ~/ width - b ~/ width).abs() <= 1;
  }

  bool canAppend(List<int> path, int next) {
    if (next < 0 || next >= tiles.length || path.contains(next)) return false;
    if (path.isEmpty) return true;
    final last = path.last;
    return adjacent(last, next) &&
        (tiles[next] == tiles[last] ||
            (path.length >= 2 && tiles[next] == 2 * tiles[last]));
  }

  bool get won => tiles.contains(goal);

  bool get hasMoves {
    for (var i = 0; i < tiles.length; i++) {
      for (var j = i + 1; j < tiles.length; j++) {
        if (tiles[i] == tiles[j] && adjacent(i, j)) return true;
      }
    }
    return false;
  }

  int result(List<int> path) {
    if (path.length < 2) return 0;
    final sum = path.fold(0, (total, position) => total + tiles[position]);
    final value = 1 << (sum - 1).bitLength;
    return value.clamp(0, goal);
  }

  ChainBoard? play(List<int> path) {
    if (path.length < 2 || won) return null;
    final checked = <int>[];
    for (final index in path) {
      if (!canAppend(checked, index)) return null;
      checked.add(index);
    }
    final value = result(path);
    final next = tiles.toList();
    for (final position in path) {
      next[position] = 0;
    }
    next[path.last] = value;
    final width = difficulty.columns;
    var seed = this.seed;
    for (var x = 0; x < width; x++) {
      var write = difficulty.rows - 1;
      for (var y = write; y >= 0; y--) {
        final tile = next[y * width + x];
        if (tile != 0) next[write-- * width + x] = tile;
      }
      while (write >= 0) {
        seed = _advance(seed);
        next[write-- * width + x] = _draw(difficulty, seed);
      }
    }
    return ChainBoard(difficulty, next, seed, score: score + value);
  }

  Map<String, Object?> toJson() => {
    'mode': difficulty.name,
    'tiles': tiles,
    'score': score,
    'seed': seed,
  };

  static ChainBoard? restore(ChainDifficulty difficulty, Object? value) {
    if (value is! Map || value['mode'] != difficulty.name) return null;
    final tiles = value['tiles'];
    final seed = value['seed'];
    final score = value['score'];
    if (seed is! int ||
        seed < 0 ||
        seed > 0xffffffff ||
        score is! int ||
        score < 0 ||
        tiles is! List ||
        tiles.length != difficulty.size ||
        tiles.any(
          (v) => v is! int || v < 2 || v > goal || (v & (v - 1)) != 0,
        )) {
      return null;
    }
    return ChainBoard(difficulty, tiles.cast<int>(), seed, score: score);
  }
}
