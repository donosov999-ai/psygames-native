import 'model.dart';
import 'partition.dart';

class DeshonLevel {
  DeshonLevel(
    List<String> rows,
    Map<Cell, String> letters,
    List<DeshonClue> paths,
  ) : puzzle = PentominousDeshon(
        width: rows.first.length,
        height: rows.length,
        letters: Map.unmodifiable(letters),
        paths: List.unmodifiable(paths),
      ),
      solution = _regions(rows);

  final PentominousDeshon puzzle;
  final List<Set<Cell>> solution;
}

List<Set<Cell>> _regions(List<String> rows) {
  final groups = <String, Set<Cell>>{};
  for (final (y, row) in rows.indexed) {
    for (var x = 0; x < row.length; x++) {
      groups.putIfAbsent(row[x], () => {}).add(Cell(x, y));
    }
  }
  return List.unmodifiable(groups.values.map(Set<Cell>.unmodifiable));
}

final deshonCourse = List<DeshonLevel>.unmodifiable([
  DeshonLevel(
    ['AAAAC', 'ABCCC', 'BBBBC'],
    {const Cell(3, 0): 'L', const Cell(1, 2): 'Y', const Cell(2, 1): 'T'},
    [
      (entry: const Cell(3, 0), length: 5),
      (entry: const Cell(0, 0), length: 2),
    ],
  ),
  DeshonLevel(
    ['ABBBD', 'ACCBD', 'ACCBD', 'AACDD'],
    {
      const Cell(0, 3): 'L',
      const Cell(3, 1): 'V',
      const Cell(1, 2): 'P',
      const Cell(3, 3): 'L',
    },
    [
      (entry: const Cell(1, 3), length: 5),
      (entry: const Cell(0, 2), length: 3),
    ],
  ),
  DeshonLevel(
    ['AAAAD', 'BBADD', 'BCDDE', 'BCEEE', 'BCCCE'],
    {
      const Cell(1, 0): 'Y',
      const Cell(1, 1): 'L',
      const Cell(3, 4): 'V',
      const Cell(3, 1): 'W',
      const Cell(2, 3): 'T',
    },
    [
      (entry: const Cell(2, 4), length: 4),
      (entry: const Cell(3, 4), length: 5),
    ],
  ),
]);
