import '../diogen/logic_model.dart';

enum CrowdDirection {
  east(1, 0),
  southeast(0, 1),
  southwest(-1, 1),
  west(-1, 0),
  northwest(0, -1),
  northeast(1, -1);

  const CrowdDirection(this.dx, this.dy);

  final int dx, dy;
}

class PointingCrowdPuzzle {
  PointingCrowdPuzzle({
    required int radius,
    required Map<int, CrowdDirection> arrows,
  }) : layout = LogicLayout.hexagon(radius),
       arrows = Map.unmodifiable(arrows) {
    if (radius < 1 ||
        arrows.isEmpty ||
        arrows.keys.any((cell) => cell < 0 || cell >= layout.cells.length)) {
      throw ArgumentError('Invalid crowd arrow field');
    }
  }

  final LogicLayout layout;
  final Map<int, CrowdDirection> arrows;

  late final _rays = [
    for (final cell in layout.cells)
      [
        for (final direction in CrowdDirection.values)
          List<int>.unmodifiable(_ray(cell, direction)),
      ],
  ];

  bool canMark(int cell) =>
      cell >= 0 && cell < layout.cells.length && !arrows.containsKey(cell);

  Iterable<int> _ray(LogicPoint source, CrowdDirection direction) sync* {
    var (x, y) = (source.x, source.y);
    while (true) {
      x += direction.dx;
      y += direction.dy;
      final cell = layout.index[(x: x, y: y)];
      if (cell == null) return;
      yield cell;
    }
  }

  List<int> countsAt(int cell, Set<int> marked) => [
    for (final ray in _rays[cell]) ray.where(marked.contains).length,
  ];

  Iterable<CrowdDirection> maximaAt(int cell, Set<int> marked) sync* {
    final counts = countsAt(cell, marked);
    final maximum = counts.reduce((a, b) => a > b ? a : b);
    for (final direction in CrowdDirection.values) {
      if (counts[direction.index] == maximum) yield direction;
    }
  }

  bool tiesAtArrow(int cell, Set<int> marked) {
    final direction = arrows[cell];
    if (direction == null) return false;
    final counts = countsAt(cell, marked);
    final intended = counts[direction.index];
    return intended > 0 &&
        counts.every((count) => count <= intended) &&
        counts.where((count) => count == intended).length > 1;
  }

  bool satisfied(int cell, Set<int> marked) {
    final maxima = maximaAt(cell, marked).toList();
    return maxima.length == 1 && maxima.single == arrows[cell];
  }

  bool won(Set<int> marked) =>
      marked.every(canMark) &&
      arrows.keys.every((cell) => satisfied(cell, marked));
}
