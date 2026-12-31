import 'model.dart';

/// Clues count the four orthogonal sight lines and the clue cell itself.
/// Pieces stop sight but may never occupy the clue.
class SightPuzzle {
  const SightPuzzle(this.width, this.height, this.clues);

  final int width, height;
  final Map<Cell, int> clues;

  static const _rays = [Cell(1, 0), Cell(-1, 0), Cell(0, 1), Cell(0, -1)];

  int visibleFrom(Cell clue, Set<Cell> covered) {
    if (covered.contains(clue)) return 0;
    var count = 1;
    for (final ray in _rays) {
      var cell = clue + ray;
      while (cell.x >= 0 &&
          cell.x < width &&
          cell.y >= 0 &&
          cell.y < height &&
          !covered.contains(cell)) {
        count++;
        cell += ray;
      }
    }
    return count;
  }

  bool accepts(Map<int, Set<Cell>> placed, {bool complete = false}) {
    final owners = <Cell, int>{
      for (final entry in placed.entries)
        for (final cell in entry.value) cell: entry.key,
    };
    if (clues.keys.any(owners.containsKey)) return false;
    for (final MapEntry(key: cell, value: piece) in owners.entries) {
      for (final offset in const [
        Cell(1, 0),
        Cell(-1, 1),
        Cell(0, 1),
        Cell(1, 1),
      ]) {
        final adjacent = owners[cell + offset];
        if (adjacent != null && adjacent != piece) return false;
      }
    }
    if (!complete) return true;
    final covered = owners.keys.toSet();
    return clues.entries.every(
      (clue) => visibleFrom(clue.key, covered) == clue.value,
    );
  }
}
