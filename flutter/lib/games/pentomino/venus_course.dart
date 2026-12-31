import 'model.dart';
import 'planet_rings.dart';

class VenusLevel {
  VenusLevel(this.solution, Map<Cell, String> labels, List<String> rows)
    : labels = Map.unmodifiable(labels),
      regions = _readRegions(rows);

  final PlanetRings solution;
  final Map<Cell, String> labels;
  final List<Set<Cell>> regions;

  PlanetRings get start => PlanetRings(solution.sectors);
}

List<Set<Cell>> _readRegions(List<String> rows) {
  final groups = <String, Set<Cell>>{};
  for (final (y, row) in rows.indexed) {
    for (var x = 0; x < row.length; x++) {
      groups.putIfAbsent(row[x], () => {}).add(Cell(x, y));
    }
  }
  return List.unmodifiable(groups.values.map(Set<Cell>.unmodifiable));
}

final venusCourse = List<VenusLevel>.unmodifiable([
  VenusLevel(
    const PlanetRings(10, offsets: [0, 1, 3]),
    {
      const Cell(0, 0): 'Y',
      const Cell(1, 0): 'W',
      const Cell(2, 0): 'W',
      const Cell(4, 0): 'T',
      const Cell(0, 1): 'P',
      const Cell(2, 1): 'W',
      const Cell(8, 1): 'U',
      const Cell(0, 2): 'W',
      const Cell(1, 2): 'T',
      const Cell(2, 2): 'P',
      const Cell(4, 2): 'U',
      const Cell(5, 2): 'U',
      const Cell(5, 0): 'A',
    },
    ['0112223000', '4112335054', '1233555444'],
  ),
  VenusLevel(
    const PlanetRings(10, offsets: [0, 2, 5]),
    {
      const Cell(1, 0): 'I',
      const Cell(3, 0): 'I',
      const Cell(7, 0): 'V',
      const Cell(9, 0): 'U',
      const Cell(0, 1): 'P',
      const Cell(4, 1): 'Z',
      const Cell(5, 1): 'V',
      const Cell(6, 1): 'U',
      const Cell(7, 1): 'Y',
      const Cell(2, 2): 'V',
      const Cell(4, 2): 'Y',
      const Cell(9, 2): 'Z',
      const Cell(0, 0): 'C',
    },
    ['0111112300', '5522230405', '3334444552'],
  ),
  VenusLevel(
    const PlanetRings(10, offsets: [0, 4, 1]),
    {
      const Cell(0, 0): 'L',
      const Cell(7, 0): 'V',
      const Cell(8, 0): 'P',
      const Cell(0, 1): 'Y',
      const Cell(1, 1): 'Y',
      const Cell(2, 1): 'Y',
      const Cell(3, 1): 'V',
      const Cell(8, 1): 'N',
      const Cell(9, 1): 'Y',
      const Cell(1, 2): 'I',
      const Cell(3, 2): 'I',
      const Cell(5, 2): 'I',
      const Cell(3, 0): 'E',
    },
    ['0000122233', '1112330441', '4555552344'],
  ),
]);
