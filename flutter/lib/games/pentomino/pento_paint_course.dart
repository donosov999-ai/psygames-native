import 'model.dart';
import 'pento_paint.dart';
import 'shade_partition.dart';

class ShadePartitionLevel {
  ShadePartitionLevel(this.puzzle, List<String> solutionRows)
    : solution = _groups(solutionRows);

  final ShadePartitionPuzzle puzzle;
  final List<Set<Cell>> solution;

  Set<Cell> get painted => {for (final group in solution) ...group};
}

List<Set<Cell>> _groups(List<String> rows) {
  final groups = <String, Set<Cell>>{};
  for (final (y, row) in rows.indexed) {
    for (var x = 0; x < row.length; x++) {
      if (row[x] != '.') groups.putIfAbsent(row[x], () => {}).add(Cell(x, y));
    }
  }
  return List.unmodifiable(groups.values.map(Set<Cell>.unmodifiable));
}

final pentoPaintCourse = List<ShadePartitionLevel>.unmodifiable([
  ShadePartitionLevel(
    const PentoPaintPuzzle(
      rows: [
        [1],
        [3],
        [2, 2],
        [1, 1],
      ],
      columns: [
        [1],
        [3],
        [1],
        [3],
        [2],
      ],
      inventory: {'N': 1, 'F': 1},
    ),
    ['...0.', '.110.', '11.00', '.1..0'],
  ),
  ShadePartitionLevel(
    const PentoPaintPuzzle(
      rows: [
        [1],
        [1, 3],
        [2, 1],
        [1, 3],
        [3],
      ],
      columns: [
        [1],
        [4],
        [1],
        [1, 2],
        [4],
        [1, 1],
      ],
      inventory: {'X': 1, 'N': 1, 'Y': 1},
    ),
    ['....0.', '.2.000', '22..0.', '.2.111', '.211..'],
  ),
  ShadePartitionLevel(
    const PentoPaintPuzzle(
      rows: [
        [1],
        [5],
        [1, 1, 1],
        [5],
        [1, 2],
        [1, 2],
      ],
      columns: [
        [2],
        [3],
        [1, 1],
        [3],
        [1, 2],
        [2, 2],
        [2, 1],
      ],
      inventory: {'W': 1, 'U': 1, 'N': 1, 'F': 1},
    ),
    ['.....3.', '..11333', '2..1..3', '22110..', '.2..00.', '.2...00'],
  ),
]);
