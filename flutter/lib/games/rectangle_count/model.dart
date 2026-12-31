typedef RectangleEdge = ({int row, int column});
typedef GridRectangle = ({int top, int left, int bottom, int right});

/// Each edge marks one unit interval on the lattice, not one whole line.
class RectangleFigure {
  RectangleFigure({
    required this.width,
    required this.height,
    required Set<RectangleEdge> horizontal,
    required Set<RectangleEdge> vertical,
  }) : horizontal = Set.unmodifiable(horizontal),
       vertical = Set.unmodifiable(vertical) {
    if (width < 1 ||
        height < 1 ||
        horizontal.any(
          (edge) =>
              edge.row < 0 ||
              edge.row > height ||
              edge.column < 0 ||
              edge.column >= width,
        ) ||
        vertical.any(
          (edge) =>
              edge.row < 0 ||
              edge.row >= height ||
              edge.column < 0 ||
              edge.column > width,
        )) {
      throw ArgumentError('Edges must lie on the figure lattice');
    }
  }

  final int width, height;
  final Set<RectangleEdge> horizontal, vertical;

  bool _horizontalSide(int row, int from, int to) {
    for (var col = from; col < to; col++) {
      if (!horizontal.contains((row: row, column: col))) return false;
    }
    return true;
  }

  bool _verticalSide(int col, int from, int to) {
    for (var row = from; row < to; row++) {
      if (!vertical.contains((row: row, column: col))) return false;
    }
    return true;
  }

  Iterable<GridRectangle> get rectangles sync* {
    for (var top = 0; top < height; top++) {
      for (var bottom = top + 1; bottom <= height; bottom++) {
        for (var left = 0; left < width; left++) {
          if (!_verticalSide(left, top, bottom)) continue;
          for (var right = left + 1; right <= width; right++) {
            if (_verticalSide(right, top, bottom) &&
                _horizontalSide(top, left, right) &&
                _horizontalSide(bottom, left, right)) {
              yield (top: top, left: left, bottom: bottom, right: right);
            }
          }
        }
      }
    }
  }

  late final int answer = rectangles.length;
  bool accepts(int count) => count == answer;
}
