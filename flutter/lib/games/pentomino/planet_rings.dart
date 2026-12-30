import 'model.dart';
import 'partition.dart';

const _steps = [Cell(1, 0), Cell(-1, 0), Cell(0, 1), Cell(0, -1)];

/// Three rings share sector boundaries. Coordinates used for clues and edits
/// stay on their original ring as it turns. Adjacency uses aligned sectors.
class PlanetRings {
  const PlanetRings(this.sectors, {this.offsets = const [0, 0, 0]});

  final int sectors;
  final List<int> offsets;

  Iterable<Cell> get cells sync* {
    for (var ring = 0; ring < 3; ring++) {
      for (var sector = 0; sector < sectors; sector++) {
        yield Cell(sector, ring);
      }
    }
  }

  bool contains(Cell cell) =>
      cell.y >= 0 && cell.y < 3 && cell.x >= 0 && cell.x < sectors;

  Cell aligned(Cell local) =>
      Cell((local.x + offsets[local.y]) % sectors, local.y);

  bool touches(Cell a, Cell b) =>
      _steps.any((direction) => _adjacent(aligned(a), direction) == aligned(b));

  PlanetRings turn(int ring, int shift) => PlanetRings(
    sectors,
    offsets: List.unmodifiable([
      for (final (i, offset) in offsets.indexed)
        (offset + (i == ring ? shift : 0)) % sectors,
    ]),
  );

  Cell? _adjacent(Cell cell, Cell direction) {
    final ring = cell.y + direction.y;
    return ring < 0 || ring >= 3
        ? null
        : Cell((cell.x + direction.x) % sectors, ring);
  }

  Iterable<Set<Cell>> components(Set<Cell> selected) sync* {
    final remaining = selected.toSet();
    while (remaining.isNotEmpty) {
      final root = remaining.first;
      remaining.remove(root);
      final queue = [root];
      for (var i = 0; i < queue.length; i++) {
        for (final direction in _steps) {
          final next = _adjacent(queue[i], direction);
          if (next != null && remaining.remove(next)) queue.add(next);
        }
      }
      yield queue.toSet();
    }
  }

  bool _rectangle(Set<Cell> region) {
    final columns = region.map((cell) => cell.x).toSet();
    final rings = region.map((cell) => cell.y).toSet();
    // Components are connected, so their distinct rings and circular sectors
    // are consecutive. A rectangle contains every ring/sector combination.
    return region.length == columns.length * rings.length;
  }

  bool neptuneSolved(Set<Cell> marked, Map<Cell, int> clues) {
    if (!marked.every(contains) || !clues.keys.every(contains)) return false;
    final shaded = marked.map(aligned).toSet();
    final clear = cells.toSet().difference(shaded);
    final numbers = clues.map((cell, value) => MapEntry(aligned(cell), value));
    for (final (color, set) in [(true, shaded), (false, clear)]) {
      for (final component in components(set)) {
        if (_rectangle(component) != color ||
            component.any(
              (cell) =>
                  numbers.containsKey(cell) &&
                  numbers[cell] != component.length,
            )) {
          return false;
        }
      }
    }
    return true;
  }

  String? _venusShape(Set<Cell> region) {
    if (region.length != 5 || sectors <= region.length) return null;
    final start = region.first;
    final coordinates = {start: const Cell(0, 0)};
    final queue = [start];
    for (var i = 0; i < queue.length; i++) {
      final cell = queue[i];
      for (final direction in _steps) {
        final next = _adjacent(cell, direction);
        if (next != null &&
            region.contains(next) &&
            !coordinates.containsKey(next)) {
          coordinates[next] = coordinates[cell]! + direction;
          queue.add(next);
        }
      }
    }
    return pentominoType(coordinates.values.toSet());
  }

  bool venusSolved(Iterable<Set<Cell>> regions, Map<Cell, String> clues) {
    if (!clues.keys.every(contains)) return false;
    final owners = <Cell, String>{};
    for (final local in regions) {
      if (!local.every(contains)) return false;
      final region = local.map(aligned).toSet();
      final type = _venusShape(region);
      if (type == null ||
          local.any(
            (cell) =>
                clues.containsKey(cell) &&
                pentominoShapes.containsKey(clues[cell]) &&
                clues[cell] != type,
          ) ||
          region.any(
            (cell) =>
                owners.containsKey(cell) ||
                _steps.any(
                  (direction) => owners[_adjacent(cell, direction)] == type,
                ),
          )) {
        return false;
      }
      for (final cell in region) {
        owners[cell] = type;
      }
    }
    return owners.length == sectors * 3;
  }
}
