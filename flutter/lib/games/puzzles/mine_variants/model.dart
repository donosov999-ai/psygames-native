Iterable<int> mineNeighbors(int side, int cell) sync* {
  for (var row = 0; row < side; row++) {
    for (var column = 0; column < side; column++) {
      final neighbor = row * side + column;
      if (neighbor != cell &&
          (row - cell ~/ side).abs() <= 1 &&
          (column - cell % side).abs() <= 1) {
        yield neighbor;
      }
    }
  }
}

Iterable<Iterable<int>> _lines(int side) sync* {
  for (var i = 0; i < side; i++) {
    yield Iterable.generate(side, (j) => i * side + j);
    yield Iterable.generate(side, (j) => j * side + i);
  }
}

/// Diagonal numbers are clues; there is exactly one of each symbol per line.
class MagicMines {
  static const side = 5;
  static const symbols = ['□', '○', '△', '☾'];
  static const clues = [2, 6, 6, 6, 2];
  final cells = List<int>.filled(side * side, -1);

  int? clue(int cell) =>
      cell ~/ side == cell % side ? clues[cell % side] : null;

  void place(int cell, int symbol) {
    if (clue(cell) == null) cells[cell] = symbol;
  }

  bool get solved {
    for (final line in _lines(side)) {
      if (line.map((i) => cells[i]).where((v) => v >= 0).toSet().length !=
          symbols.length) {
        return false;
      }
    }
    for (var i = 0; i < side; i++) {
      if (mineNeighbors(
            side,
            i * (side + 1),
          ).where((cell) => cells[cell] >= 0).length !=
          clues[i]) {
        return false;
      }
    }
    return true;
  }
}

/// For the original small board the optimum is computed over all occupancies.
class NumberNeighbors {
  static const side = 4;
  static final goal = _optimalCount();
  final cells = List<int>.filled(side * side, -1);

  int get count => cells.where((v) => v >= 0).length;

  static bool valid(List<int> cells) {
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] >= 0 &&
          cells[i] !=
              mineNeighbors(side, i).where((j) => cells[j] >= 0).length) {
        return false;
      }
    }
    return _lines(side).every((line) {
      final values = line.map((i) => cells[i]).where((v) => v >= 0).toList();
      return values.length == values.toSet().length;
    });
  }

  bool get solved => count == goal && valid(cells);

  static int _optimalCount() {
    var best = 0;
    const length = side * side;
    final neighbors = List.generate(
      length,
      (i) => mineNeighbors(side, i).toList(),
    );
    for (var mask = 1; mask < (1 << length); mask++) {
      bool occupied(int i) => mask & (1 << i) != 0;
      final indices = Iterable<int>.generate(length).where(occupied);
      if (indices.length <= best) continue;
      final values = List<int>.filled(length, -1);
      for (final i in indices) {
        values[i] = neighbors[i].where(occupied).length;
      }
      if (valid(values)) best = indices.length;
    }
    return best;
  }
}
