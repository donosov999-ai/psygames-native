import 'dart:math';

import '../block_puzzles/board.dart' show blockShapes;

typedef DropCell = Point<int>;

enum FallingMode {
  numbers(6, 10, 1),
  sand(24, 36, 3),
  fruit(300, 376, 1);

  const FallingMode(this.width, this.height, this.grain);
  final int width, height, grain;
  int get lanes => width ~/ grain;
  String get route => this == numbers
      ? '/games/falling-blocks'
      : '/games/falling-blocks?mode=$name';
  String get id => 'falling_blocks_$name';

  List<int> get goals => switch (this) {
    numbers => const [4, 12, 24, 40, 64, 96, 144, 200, 280, 400],
    sand => const [36, 72, 144, 216, 300, 420, 580, 760, 980, 1250],
    fruit => const [3, 6, 10, 18, 30, 48, 70, 98, 135, 180],
  };

  int goalAt(int level) => goals[level.clamp(1, goals.length) - 1];
}

typedef FallingPiece = ({List<DropCell> cells, int value});
typedef SandClear = ({int frame, List<int> grains});
typedef FallingTurn = ({
  FallingBoard next,
  int landing,
  int bonus,
  List<List<int>> settling,
  List<SandClear> sandClears,
});

class FallingBoard {
  FallingBoard(this.mode, this.seed, {List<int>? cells, this.score = 0})
    : cells = List.unmodifiable(
        cells ?? List.filled(mode.width * mode.height, 0),
      );

  final FallingMode mode;
  final int seed, score;
  final List<int> cells;

  factory FallingBoard.course(FallingMode mode, int level) {
    final seed = 50 + (level - 1) * 7919;
    final board = FallingBoard(mode, seed);
    if (mode != FallingMode.numbers || level > 2) return board;
    final cells = board.cells.toList();
    cells[(mode.height - 1) * mode.width + 2] = board.piece.value;
    return FallingBoard(mode, seed, cells: cells);
  }

  static int _next(int seed) => (1664525 * seed + 1013904223) & 0xFFFFFFFF;
  FallingPiece get piece => _piece(_next(seed));
  FallingPiece get upcoming => _piece(_next(_next(seed)));

  FallingPiece _piece(int draw) {
    if (mode == FallingMode.numbers) {
      return (cells: [const Point(0, 0)], value: 1 << (1 + (draw >> 16) % 3));
    }
    final shape = blockShapes[(draw >> 16) % 11];
    final grain = mode.grain;
    return (
      cells: [
        for (final c in shape)
          for (var dy = 0; dy < grain; dy++)
            for (var dx = 0; dx < grain; dx++)
              Point(c.x * grain + dx, c.y * grain + dy),
      ],
      value: 1 + (draw >> 24) % 4,
    );
  }

  int get maxLane =>
      mode.lanes - 1 - piece.cells.map((p) => p.x ~/ mode.grain).reduce(max);

  int? landing(int lane) => _landing(piece, lane);

  int? _landing(FallingPiece shape, int lane) {
    final x = lane * mode.grain;
    bool fits(int y) => shape.cells.every(
      (p) =>
          p.x + x < mode.width &&
          p.y + y < mode.height &&
          cells[(p.y + y) * mode.width + p.x + x] == 0,
    );
    if (lane < 0 || !fits(0)) return null;
    var y = 0;
    while (fits(y + 1)) {
      y++;
    }
    return y;
  }

  bool get over {
    final shape = piece;
    for (var lane = 0; lane <= maxLane; lane++) {
      if (_landing(shape, lane) != null) return false;
    }
    return true;
  }

  FallingTurn? drop(int lane) {
    final shape = piece;
    final row = _landing(shape, lane);
    if (row == null) return null;
    final next = cells.toList();
    final x = lane * mode.grain;
    for (final cell in shape.cells) {
      next[(row + cell.y) * mode.width + x + cell.x] = shape.value;
    }
    final settling = <List<int>>[];
    final sandClears = <SandClear>[];
    final bonus = mode == FallingMode.numbers
        ? _joinNumbers(next, row * mode.width + x, settling)
        : _resolveSand(next, settling, sandClears);
    return (
      next: FallingBoard(
        mode,
        _next(seed),
        cells: next,
        score:
            score + bonus + (mode == FallingMode.sand ? shape.cells.length : 0),
      ),
      landing: row,
      bonus: bonus,
      settling: settling,
      sandClears: List.unmodifiable(sandClears),
    );
  }

  // Resolve contacts below first, then to the sides. The cube touched receives
  // the doubled value. After every merge, unsupported cubes fall.
  int _joinNumbers(List<int> board, int active, List<List<int>> frames) {
    var score = 0;
    final width = mode.width;
    while (true) {
      final x = active % width;
      final y = active ~/ width;
      final value = board[active];
      if (value >= 1 << 28) return score;
      final adjacent = [
        if (y + 1 < mode.height) active + width,
        if (x > 0) active - 1,
        if (x + 1 < width) active + 1,
        if (y > 0) active - width,
      ];
      final target = adjacent.where((i) => board[i] == value).firstOrNull;
      if (target == null) return score;
      board[active] = 0;
      board[target] = value * 2;
      score += value * 2;
      var nextActive = target;
      for (var col = 0; col < width; col++) {
        var to = mode.height - 1;
        for (var from = to; from >= 0; from--) {
          final at = from * width + col;
          if (board[at] == 0) continue;
          final end = to * width + col;
          if (at == target) nextActive = end;
          if (end != at) {
            board[end] = board[at];
            board[at] = 0;
          }
          to--;
        }
      }
      frames.add(List.of(board));
      active = nextActive;
    }
  }

  int _resolveSand(
    List<int> board,
    List<List<int>> frames,
    List<SandClear> clears,
  ) {
    var score = 0;
    frames.add(List.of(board)); // Whole figure at the moment it lands.
    while (true) {
      _settleSand(board, frames);
      final connected = _spanningGrains(board);
      if (connected.isEmpty) return score;
      clears.add((frame: frames.length, grains: List.unmodifiable(connected)));
      for (final index in connected) {
        board[index] = 0;
      }
      score += connected.length * 3;
      frames.add(List.of(board));
    }
  }

  void _settleSand(List<int> board, List<List<int>> frames) {
    final width = mode.width;
    var step = 0;
    // Every move lowers a grain, so the loop always terminates.
    while (true) {
      var moved = false;
      for (var row = mode.height - 2; row >= 0; row--) {
        for (var column = 0; column < width; column++) {
          final x = (step + row).isEven ? column : width - 1 - column;
          final from = row * width + x;
          if (board[from] == 0) continue;
          final below = from + width;
          final options = [
            below,
            if (x > 0 && board[from - 1] == 0) below - 1,
            if (x + 1 < width && board[from + 1] == 0) below + 1,
          ];
          final dest = options.where((i) => board[i] == 0).firstOrNull;
          if (dest == null) continue;
          board[dest] = board[from];
          board[from] = 0;
          moved = true;
        }
      }
      if (!moved) return;
      step++;
      frames.add(List.of(board));
    }
  }

  // An orthogonally connected run of one color clears once it joins both walls.
  Set<int> _spanningGrains(List<int> board) {
    final width = mode.width;
    final examined = <int>{};
    final cleared = <int>{};
    for (var row = 0; row < mode.height; row++) {
      final start = row * width;
      final value = board[start];
      if (value == 0 || !examined.add(start)) continue;
      final group = [start];
      var spans = false;
      for (var i = 0; i < group.length; i++) {
        final at = group[i];
        final x = at % width;
        spans |= x == width - 1;
        for (final other in [
          if (x > 0) at - 1,
          if (x + 1 < width) at + 1,
          if (at >= width) at - width,
          if (at + width < board.length) at + width,
        ]) {
          if (board[other] == value && examined.add(other)) group.add(other);
        }
      }
      if (spans) cleared.addAll(group);
    }
    return cleared;
  }

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'seed': seed,
    'score': score,
    'cells': cells,
  };

  static FallingBoard? restore(FallingMode mode, Map<String, Object?>? data) {
    if (data?['mode'] != mode.name) return null;
    final seed = data?['seed'], score = data?['score'], cells = data?['cells'];
    if (seed is! int ||
        seed < 0 ||
        seed > 0xFFFFFFFF ||
        score is! int ||
        score < 0 ||
        cells is! List ||
        cells.length != mode.width * mode.height ||
        cells.any(
          (v) =>
              v is! int ||
              v < 0 ||
              (mode == FallingMode.sand
                  ? v > 4
                  : v != 0 && (v < 2 || v > 1 << 28 || v & (v - 1) != 0)),
        )) {
      return null;
    }
    return FallingBoard(mode, seed, score: score, cells: cells.cast<int>());
  }
}
