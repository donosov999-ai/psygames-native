class BoundaryMap {
  BoundaryMap(
    this.side,
    this.capitals,
    List<int> layout, {
    this.requiresCoast = true,
  }) : _layout = List.unmodifiable(layout),
       cells = List.generate(side * side, (i) => capitals.indexOf(i));

  final int side;
  final bool requiresCoast;
  final List<int> capitals;
  final List<int> _layout;
  final List<int> cells;

  static List<BoundaryMap> levels() => [
    BoundaryMap(3, const [0, 8], const [0, 0, 1, 0, 1, 1, 0, 0, 1]),
    BoundaryMap(
      4,
      const [0, 11, 13],
      const [0, 0, 0, 1, 0, 0, 1, 1, 2, 0, 1, 1, 2, 2, 2, 1],
    ),
  ];

  static BoundaryMap coastalChallenge() => BoundaryMap(
    5,
    const [0, 4, 11, 23, 20],
    const [
      0,
      0,
      0,
      1,
      1,
      0,
      2,
      2,
      1,
      1,
      0,
      2,
      2,
      3,
      3,
      4,
      2,
      2,
      3,
      3,
      4,
      4,
      2,
      3,
      3,
    ],
  );

  static BoundaryMap inlandMap() => BoundaryMap(
    5,
    const [0, 4, 11, 23, 20, 12],
    const [
      0,
      0,
      0,
      1,
      1,
      0,
      2,
      2,
      1,
      1,
      0,
      2,
      5,
      3,
      3,
      4,
      2,
      2,
      3,
      3,
      4,
      4,
      3,
      3,
      3,
    ],
    requiresCoast: false,
  );

  int _count(List<int> board, int coast, int stride) {
    final start = stride == 1 ? coast ~/ side * side : coast % side;
    return Iterable<int>.generate(side)
        .where((i) => board[start + i * stride] == board[coast])
        .length;
  }

  int clue(int coast, {required bool vertical}) =>
      _count(_layout, coast, vertical ? side : 1);

  void label(int cell, int country) {
    if (!capitals.contains(cell)) cells[cell] = country;
  }

  Iterable<int> _neighbors(int cell) sync* {
    if (cell % side > 0) yield cell - 1;
    if (cell % side < side - 1) yield cell + 1;
    if (cell >= side) yield cell - side;
    if (cell < cells.length - side) yield cell + side;
  }

  bool get solved {
    if (cells.any((country) => country < 0 || country >= capitals.length)) {
      return false;
    }
    for (var i = 0; i < side; i++) {
      final left = i * side;
      final bottom = cells.length - side + i;
      if (_count(cells, i, side) != clue(i, vertical: true) ||
          _count(cells, bottom, side) != clue(bottom, vertical: true) ||
          _count(cells, left, 1) != clue(left, vertical: false) ||
          _count(cells, left + side - 1, 1) !=
              clue(left + side - 1, vertical: false)) {
        return false;
      }
    }
    for (var country = 0; country < capitals.length; country++) {
      final capital = capitals[country];
      final reached = {capital};
      final queue = [capital];
      for (var i = 0; i < queue.length; i++) {
        for (final next in _neighbors(queue[i])) {
          if (cells[next] == country && reached.add(next)) queue.add(next);
        }
      }
      if (reached.length != cells.where((cell) => cell == country).length) {
        return false;
      }
      if (requiresCoast &&
          !reached.any(
            (cell) =>
                cell < side ||
                cell >= cells.length - side ||
                cell % side == 0 ||
                cell % side == side - 1,
          )) {
        return false;
      }
    }
    return true;
  }
}
