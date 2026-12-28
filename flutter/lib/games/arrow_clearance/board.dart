/// A ribbon is stored tip-first. Its body follows the original bent path
/// before sliding through the tip and continuing straight off the board.
typedef RibbonCell = (int, int);

class ClearanceBoard {
  const ClearanceBoard(this.width, this.height, this.ribbons);

  final int width, height;
  final List<List<int>> ribbons;

  RibbonCell position(int cell) => (cell % width, cell ~/ width);

  RibbonCell direction(int ribbon) {
    final (x, y) = position(ribbons[ribbon][0]);
    final (a, b) = position(ribbons[ribbon][1]);
    return (x - a, y - b);
  }

  Iterable<int> exitRay(int ribbon) sync* {
    var (x, y) = position(ribbons[ribbon].first);
    final (dx, dy) = direction(ribbon);
    while (true) {
      x += dx;
      y += dy;
      if (x < 0 || y < 0 || x >= width || y >= height) return;
      yield y * width + x;
    }
  }

  Map<int, int> occupiedBy(Set<int> remaining) => {
    for (final id in remaining)
      for (final cell in ribbons[id]) cell: id,
  };

  /// Return the first blocking ribbon, or null when the entire ray is clear.
  int? blocker(int ribbon, Map<int, int> occupancy) {
    for (final cell in exitRay(ribbon)) {
      final id = occupancy[cell];
      if (id != null) return id;
    }
    return null;
  }

  Set<int> get all => {for (var id = 0; id < ribbons.length; id++) id};

  bool validHistory(List<int> history) {
    final remaining = all;
    for (final id in history) {
      if (!remaining.contains(id) ||
          blocker(id, occupiedBy(remaining)) != null) {
        return false;
      }
      remaining.remove(id);
    }
    return true;
  }
}
