import 'model.dart';
import 'partition.dart';
import 'shape_filler.dart';
import 'shade_partition.dart';

const _steps = [Cell(0, 1), Cell(1, 0), Cell(0, -1), Cell(-1, 0)];

typedef PentoPaintBoard = ShadePartitionBoard;

class PentoPaintPuzzle implements ShadePartitionPuzzle {
  const PentoPaintPuzzle({
    required this.rows,
    required this.columns,
    required this.inventory,
  });

  final List<List<int>> rows;
  final List<List<int>> columns;
  final Map<String, int> inventory;

  @override
  int get width => columns.length;
  @override
  int get height => rows.length;

  @override
  bool contains(Cell cell) =>
      cell.x >= 0 && cell.x < width && cell.y >= 0 && cell.y < height;

  @override
  bool paintSolved(Set<Cell> painted) {
    if (painted.isEmpty || !painted.every(contains)) {
      return false;
    }
    for (final (y, clue) in rows.indexed) {
      if (!_matches(clue, [
        for (var x = 0; x < width; x++) painted.contains(Cell(x, y)),
      ])) {
        return false;
      }
    }
    for (final (x, clue) in columns.indexed) {
      if (!_matches(clue, [
        for (var y = 0; y < height; y++) painted.contains(Cell(x, y)),
      ])) {
        return false;
      }
    }
    for (final cell in painted) {
      if (painted.contains(cell + const Cell(1, 0)) &&
          painted.contains(cell + const Cell(0, 1)) &&
          painted.contains(cell + const Cell(1, 1))) {
        return false;
      }
    }
    return _connected(painted) && enclosesExactly(width, height, painted, {});
  }

  @override
  bool solved(Set<Cell> painted, Iterable<Set<Cell>> regions) {
    if (!paintSolved(painted)) return false;
    final covered = <Cell>{};
    final counts = <String, int>{};
    for (final region in regions) {
      final type = pentominoType(region);
      if (type == null ||
          !region.every(painted.contains) ||
          region.any(covered.contains)) {
        return false;
      }
      covered.addAll(region);
      counts.update(type, (count) => count + 1, ifAbsent: () => 1);
    }
    return covered.length == painted.length &&
        counts.length == inventory.length &&
        counts.entries.every((entry) => inventory[entry.key] == entry.value);
  }
}

bool _matches(List<int> clue, List<bool> line) {
  var run = 0;
  var index = 0;
  for (final shaded in [...line, false]) {
    if (shaded) {
      run++;
    } else if (run > 0) {
      if (index == clue.length || clue[index] != run) return false;
      index++;
      run = 0;
    }
  }
  return index == clue.length;
}

bool _connected(Set<Cell> painted) {
  final visited = {painted.first};
  final pending = [painted.first];
  for (var i = 0; i < pending.length; i++) {
    for (final step in _steps) {
      final next = pending[i] + step;
      if (painted.contains(next) && visited.add(next)) pending.add(next);
    }
  }
  return visited.length == painted.length;
}
