import 'model.dart';

/// Flood from the outside over every unoccupied square, including the marked
/// black clues. The unreached squares must be exactly those marked clues.
bool enclosesExactly(
  int width,
  int height,
  Set<Cell> occupied,
  Set<Cell> blocked,
) {
  final empty = {
    for (var y = 0; y < height; y++)
      for (var x = 0; x < width; x++)
        if (!occupied.contains(Cell(x, y))) Cell(x, y),
  };
  final reachable = {
    for (final cell in empty)
      if (cell.x == 0 ||
          cell.y == 0 ||
          cell.x == width - 1 ||
          cell.y == height - 1)
        cell,
  };
  final queue = reachable.toList();
  for (var i = 0; i < queue.length; i++) {
    for (final step in const [
      Cell(1, 0),
      Cell(-1, 0),
      Cell(0, 1),
      Cell(0, -1),
    ]) {
      final next = queue[i] + step;
      if (empty.contains(next) && reachable.add(next)) queue.add(next);
    }
  }
  final holes = empty.difference(reachable);
  return holes.length == blocked.length && holes.containsAll(blocked);
}
