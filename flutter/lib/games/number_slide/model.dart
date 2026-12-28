const numberSlideRoute = '/games/number-slide';

enum SlideDifficulty {
  easy(5, 5),
  medium(4, 4),
  hard(3, 4);

  const SlideDifficulty(this.columns, this.rows);
  final int columns, rows;
  int get size => columns * rows;
  String get route =>
      this == medium ? numberSlideRoute : '$numberSlideRoute?mode=$name';
  String get gameId => 'number_slide_$name';
  static const courseLength = 9;
  static int goalAt(int level) => 1 << (2 + level.clamp(1, courseLength));
}

enum SlideDirection { left, right, up, down }

typedef TileMotion = ({int origin, int destination, int value});
typedef SlideTurn = ({SlideBoard board, List<TileMotion> motion, int spawned});

class SlideBoard {
  SlideBoard(this.difficulty, List<int> cells, this.seed, {this.score = 0})
    : cells = List.unmodifiable(cells);

  final SlideDifficulty difficulty;
  final List<int> cells;
  final int seed, score;
  static const goal = 2048;
  static const maxTile = 1 << 30;

  static int _draw(int seed) => (1664525 * seed + 1013904223) & 0xffffffff;

  factory SlideBoard.deal(SlideDifficulty difficulty, int seed) {
    final cells = List.filled(difficulty.size, 0);
    final first = _draw(seed);
    final second = _draw(first);
    _spawn(cells, first);
    _spawn(cells, second);
    return SlideBoard(difficulty, cells, second);
  }

  factory SlideBoard.course(SlideDifficulty difficulty, int level) {
    final seed = 42 + (level - 1) * 7919;
    if (level != 1) return SlideBoard.deal(difficulty, seed);
    final cells = List.filled(difficulty.size, 0)..[0] = 4..[1] = 4;
    return SlideBoard(difficulty, cells, seed);
  }

  static int _spawn(List<int> cells, int seed) {
    final empty = [
      for (var i = 0; i < cells.length; i++)
        if (cells[i] == 0) i,
    ];
    final index = empty[(seed >> 16) % empty.length];
    cells[index] = (seed & 15) < 2 ? 4 : 2;
    return index;
  }

  int get highest => cells.reduce((a, b) => a > b ? a : b);

  Iterable<List<int>> _lines(SlideDirection direction) sync* {
    final horizontal =
        direction == SlideDirection.left || direction == SlideDirection.right;
    final reverse =
        direction == SlideDirection.right || direction == SlideDirection.down;
    final width = difficulty.columns;
    final count = horizontal ? difficulty.rows : width;
    final length = horizontal ? width : difficulty.rows;
    for (var line = 0; line < count; line++) {
      final positions = List.generate(
        length,
        (offset) => horizontal ? line * width + offset : offset * width + line,
      );
      yield reverse ? positions.reversed.toList() : positions;
    }
  }

  SlideTurn? move(SlideDirection direction) {
    final next = List.filled(cells.length, 0);
    final motion = <TileMotion>[];
    var points = 0;
    for (final line in _lines(direction)) {
      final occupied = line.where((index) => cells[index] != 0).toList();
      var read = 0, write = 0;
      while (read < occupied.length) {
        final origin = occupied[read++];
        final destination = line[write++];
        var value = cells[origin];
        motion.add((origin: origin, destination: destination, value: value));
        if (read < occupied.length &&
            value < maxTile &&
            value == cells[occupied[read]]) {
          motion.add((
            origin: occupied[read++],
            destination: destination,
            value: value,
          ));
          value *= 2;
          points += value;
        }
        next[destination] = value;
      }
    }
    if (!motion.any((tile) => tile.origin != tile.destination)) return null;
    final seed = _draw(this.seed);
    final spawned = _spawn(next, seed);
    return (
      board: SlideBoard(difficulty, next, seed, score: score + points),
      motion: motion,
      spawned: spawned,
    );
  }

  bool get hasMoves {
    final width = difficulty.columns;
    if (cells.contains(0)) return cells.any((value) => value != 0);
    for (var i = 0; i < cells.length; i++) {
      final value = cells[i];
      if (value == maxTile) continue;
      if (i % width < width - 1 && cells[i + 1] == value) return true;
      if (i + width < cells.length && cells[i + width] == value) return true;
    }
    return false;
  }

  Map<String, Object?> toJson() => {
    'mode': difficulty.name,
    'cells': cells,
    'seed': seed,
    'score': score,
  };

  static SlideBoard? restore(SlideDifficulty difficulty, Object? data) {
    if (data is! Map || data['mode'] != difficulty.name) return null;
    final cells = data['cells'], seed = data['seed'], score = data['score'];
    if (cells is! List ||
        cells.length != difficulty.size ||
        cells.every((value) => value == 0) ||
        cells.any(
          (v) =>
              v is! int || v < 0 || v == 1 || v > maxTile || (v & (v - 1)) != 0,
        ) ||
        seed is! int ||
        seed < 0 ||
        seed > 0xffffffff ||
        score is! int ||
        score < 0) {
      return null;
    }
    return SlideBoard(difficulty, cells.cast<int>(), seed, score: score);
  }
}
