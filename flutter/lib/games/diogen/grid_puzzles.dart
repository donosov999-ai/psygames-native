import 'dart:math' as math;

import '../sudoku/levels.dart';
import '../sudoku/rules.dart';

typedef AxisCounts = ({List<int> rows, List<int> cols});

Iterable<int> adjacent(int cell, int n, {bool diagonal = false}) sync* {
  final r = cell ~/ n, c = cell % n;
  for (var dr = -1; dr <= 1; dr++) {
    for (var dc = -1; dc <= 1; dc++) {
      if ((dr == 0 && dc == 0) || (!diagonal && dr != 0 && dc != 0)) continue;
      final rr = r + dr, cc = c + dc;
      if (rr >= 0 && cc >= 0 && rr < n && cc < n) yield rr * n + cc;
    }
  }
}

AxisCounts axisCounts(List<int> values, int n, int mark) {
  final rows = List.filled(n, 0), cols = List.filled(n, 0);
  for (var i = 0; i < n * n; i++) {
    if (values[i] != mark) continue;
    rows[i ~/ n]++;
    cols[i % n]++;
  }
  return (rows: rows, cols: cols);
}

bool _same(List<int> a, List<int> b) {
  return a.length == b.length &&
      a.indexed.every((entry) => b[entry.$1] == entry.$2);
}

bool countsMatch(List<int> values, int n, int mark, AxisCounts expected) {
  final counts = axisCounts(values, n, mark);
  return _same(counts.rows, expected.rows) && _same(counts.cols, expected.cols);
}

bool _exceedsClue(
  List<int> values,
  int n,
  int cell,
  int mark,
  AxisCounts expected,
) {
  final counts = axisCounts(values, n, mark);
  final row = cell ~/ n, col = cell % n;
  return counts.rows[row] > expected.rows[row] ||
      counts.cols[col] > expected.cols[col];
}

class TentPuzzle {
  const TentPuzzle(this.n, this.trees, this.clues);

  final int n;
  final Set<int> trees;
  final AxisCounts clues;

  bool conflictsAt(int cell, List<int> values) {
    if (values[cell] != 1) return false;
    final around = adjacent(cell, n, diagonal: true);
    return !around.any(trees.contains) ||
        around.any((other) => values[other] == 1) ||
        _exceedsClue(values, n, cell, 1, clues);
  }

  bool won(List<int> cells) {
    if (cells.length != n * n || !countsMatch(cells, n, 1, clues)) return false;
    final tents = {
      for (final (cell, value) in cells.indexed)
        if (value == 1) cell,
    };
    if (tents.length != trees.length * 2 || tents.any(trees.contains)) {
      return false;
    }
    if (tents.any((t) => adjacent(t, n, diagonal: true).any(tents.contains))) {
      return false;
    }
    // Match every tent to one of the two slots of a neighboring tree.
    final slots = [
      for (final tree in trees) ...[tree, tree],
    ];
    final assigned = <int, int>{};
    bool match(int slot, Set<int> visited) {
      for (final tent in adjacent(slots[slot], n, diagonal: true)) {
        if (!tents.contains(tent) || !visited.add(tent)) continue;
        final other = assigned[tent];
        if (other != null && !match(other, visited)) continue;
        assigned[tent] = slot;
        return true;
      }
      return false;
    }

    return slots.indexed.every((entry) => match(entry.$1, {}));
  }
}

typedef MineClue = ({int a, int b});

class MinePuzzle {
  const MinePuzzle(this.n, this.clues);

  final int n;
  final Map<int, MineClue> clues;

  bool conflictsAt(int cell, List<int> cells) {
    if (cells[cell] != 1 && cells[cell] != 2) return false;
    return clues.entries.any((entry) {
      final around = adjacent(entry.key, n, diagonal: true);
      return around.contains(cell) &&
          (around.where((i) => cells[i] == 1).length > entry.value.a ||
              around.where((i) => cells[i] == 2).length > entry.value.b);
    });
  }

  bool won(List<int> cells) {
    if (cells.length != n * n ||
        cells.any((v) => v < 0 || v > 2) ||
        clues.keys.any((i) => cells[i] != 0)) {
      return false;
    }
    for (final MapEntry(key: cell, value: clue) in clues.entries) {
      final around = adjacent(cell, n, diagonal: true);
      if (around.where((i) => cells[i] == 1).length != clue.a ||
          around.where((i) => cells[i] == 2).length != clue.b) {
        return false;
      }
    }
    return true;
  }
}

class MagnetPuzzle {
  const MagnetPuzzle(this.n, this.givenNeutral, this.plus, this.minus);

  final int n;
  final int givenNeutral;
  final AxisCounts plus, minus;

  int strip(int i) {
    final r = i ~/ n, c = i % n;
    return math.min(math.min(r, n - 1 - r), math.min(c, n - 1 - c));
  }

  bool canPair(int a, int b) =>
      a >= 0 &&
      b >= 0 &&
      a < n * n &&
      b < n * n &&
      strip(a) == strip(b) &&
      adjacent(a, n).contains(b);

  bool conflictsAt(int cell, List<int> poles, List<int> mates) {
    final pole = poles[cell];
    if (pole < 0) return false;
    final mate = mates[cell];
    if (mate >= 0 &&
        poles[mate] >= 0 &&
        poles[mate] != (pole == 0 ? 0 : 3 - pole)) {
      return true;
    }
    return pole != 0 &&
        (adjacent(cell, n).any((other) => poles[other] == pole) ||
            _exceedsClue(poles, n, cell, pole, pole == 1 ? plus : minus));
  }

  bool won(List<int> poles, List<int> mates) {
    if (poles.length != n * n ||
        mates.length != n * n ||
        poles[givenNeutral] != 0 ||
        !countsMatch(poles, n, 1, plus) ||
        !countsMatch(poles, n, 2, minus)) {
      return false;
    }
    for (var i = 0; i < poles.length; i++) {
      final mate = mates[i];
      final pole = poles[i];
      if (!canPair(i, mate) ||
          mates[mate] != i ||
          pole < 0 ||
          pole > 2 ||
          (pole == 0 ? poles[mate] != 0 : poles[mate] != 3 - pole) ||
          (pole != 0 && adjacent(i, n).any((j) => poles[j] == pole))) {
        return false;
      }
    }
    return true;
  }
}

List<List<int>> square(List<int> data, int n) => [
  for (var i = 0; i < n; i++) data.sublist(i * n, (i + 1) * n),
];

class DiogenNumbers {
  DiogenNumbers({
    required this.n,
    required this.br,
    required this.bc,
    required this.givens,
    required this.variant,
    required this.geometry,
    this.authoredAnswer,
  });

  final int n, br, bc;
  final List<int> givens;
  final String variant;
  final BoardGeometry geometry;
  final List<int>? authoredAnswer;
  List<List<int>> get puzzle => square(givens, n);
  Iterable<List<List<int>>> get solutions =>
      solveGrids(puzzle, n, br, bc, variant: variant, geometry: geometry);
  late final solution = authoredAnswer == null
      ? solutions.first
      : square(authoredAnswer!, n);

  bool won(List<int> values) {
    if (values.length != n * n) return false;
    final grid = square(values, n);
    for (final (cell, value) in values.indexed) {
      if (value < 1 ||
          value > n ||
          (givens[cell] != 0 && givens[cell] != value)) {
        return false;
      }
      final r = cell ~/ n, c = cell % n;
      grid[r][c] = 0;
      final ok = isValid(
        grid,
        r,
        c,
        value,
        n,
        br,
        bc,
        variant: variant,
        geometry: geometry,
      );
      grid[r][c] = value;
      if (!ok) return false;
    }
    return true;
  }

  late final board = SudokuBoard(
    level: 1,
    n: n,
    br: br,
    bc: bc,
    variant: variant,
    puzzle: puzzle,
    solution: solution,
    geometry: geometry,
  );
}
