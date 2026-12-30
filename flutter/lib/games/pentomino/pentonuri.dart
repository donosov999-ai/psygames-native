import 'model.dart';
import 'partition.dart';
import 'shade_partition.dart';

const _steps = [Cell(1, 0), Cell(-1, 0), Cell(0, 1), Cell(0, -1)];

class PentonuriPuzzle implements ShadePartitionPuzzle {
  const PentonuriPuzzle(this.width, this.height, this.labels);

  @override
  final int width;
  @override
  final int height;
  final Map<Cell, String> labels;

  @override
  bool contains(Cell cell) =>
      cell.x >= 0 && cell.x < width && cell.y >= 0 && cell.y < height;

  @override
  bool paintSolved(Set<Cell> shaded) {
    if (shaded.isEmpty || shaded.length % 5 != 0 || !shaded.every(contains)) {
      return false;
    }
    final seaLabels = labels.entries.where((clue) => shaded.contains(clue.key));
    if (seaLabels.length != shaded.length ~/ 5 ||
        seaLabels.any((clue) => !pentominoShapes.containsKey(clue.value))) {
      return false;
    }
    for (final cell in shaded) {
      if (shaded.contains(cell + const Cell(1, 0)) &&
          shaded.contains(cell + const Cell(0, 1)) &&
          shaded.contains(cell + const Cell(1, 1))) {
        return false;
      }
    }
    if (_components(shaded).length != 1) return false;
    final white = {
      for (var y = 0; y < height; y++)
        for (var x = 0; x < width; x++)
          if (!shaded.contains(Cell(x, y))) Cell(x, y),
    };
    for (final island in _components(white)) {
      final clues = island.where(labels.containsKey).toList();
      if (clues.length != 1 || labels[clues.single] != _roman(island.length)) {
        return false;
      }
    }
    return true;
  }

  @override
  bool solved(Set<Cell> shaded, Iterable<Set<Cell>> regions) {
    if (!paintSolved(shaded)) return false;
    final covered = <Cell>{};
    for (final region in regions) {
      final type = pentominoType(region);
      if (type == null ||
          !region.every(shaded.contains) ||
          region.any(covered.contains)) {
        return false;
      }
      final clues = region.where(labels.containsKey).toList();
      if (clues.length != 1 || labels[clues.single] != type) return false;
      covered.addAll(region);
    }
    return covered.length == shaded.length;
  }
}

Iterable<Set<Cell>> _components(Set<Cell> cells) sync* {
  final remaining = cells.toSet();
  while (remaining.isNotEmpty) {
    final seed = remaining.first;
    remaining.remove(seed);
    final group = [seed];
    for (var i = 0; i < group.length; i++) {
      for (final step in _steps) {
        final next = group[i] + step;
        if (remaining.remove(next)) group.add(next);
      }
    }
    yield group.toSet();
  }
}

String _roman(int number) {
  final output = StringBuffer();
  for (final (value, glyph) in const [
    (1000, 'M'),
    (900, 'CM'),
    (500, 'D'),
    (400, 'CD'),
    (100, 'C'),
    (90, 'XC'),
    (50, 'L'),
    (40, 'XL'),
    (10, 'X'),
    (9, 'IX'),
    (5, 'V'),
    (4, 'IV'),
    (1, 'I'),
  ]) {
    while (number >= value) {
      output.write(glyph);
      number -= value;
    }
  }
  return output.toString();
}
