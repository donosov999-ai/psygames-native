typedef Domino = ({int start, int end, int first, int second});

class DominoBalance {
  DominoBalance({bool transpose = false})
    : _initial = [
        for (final (start, end, first, second) in const [
          (0, 1, 2, 0),
          (4, 5, 0, 2),
          (10, 11, 2, 0),
          (14, 15, 0, 2),
          (2, 3, 1, 1),
          (12, 13, 0, 0),
        ])
          (
            start: transpose ? _transpose(start) : start,
            end: transpose ? _transpose(end) : end,
            first: transpose ? first * 2 : first,
            second: transpose ? second * 2 : second,
          ),
      ];

  static const side = 4;
  static int _transpose(int cell) => cell % side * side + cell ~/ side;
  final List<Domino> _initial;
  Domino? _placement;
  int? _moved;
  int? get moved => _moved;
  Domino original(int index) => _initial[index];
  List<int?> get owners {
    final ids = List<int?>.filled(side * side, null);
    for (var i = 0; i < _initial.length; i++) {
      if (_moved == i) continue;
      ids[_initial[i].start] = i;
      ids[_initial[i].end] = i;
    }
    final top = _placement;
    if (top != null) {
      ids[top.start] = _moved;
      ids[top.end] = _moved;
    }
    return ids;
  }

  List<int?> get visible {
    final ids = owners;
    return List.generate(ids.length, (i) {
      final owner = ids[i];
      if (owner == null) return null;
      final tile = owner == _moved ? _placement! : _initial[owner];
      return i == tile.start ? tile.first : tile.second;
    });
  }

  bool relocate(
    int tile,
    int start, {
    required bool vertical,
    bool reverse = false,
  }) {
    if (tile < 0 ||
        tile >= _initial.length ||
        start < 0 ||
        start >= side * side ||
        (!vertical && start % side == side - 1) ||
        (vertical && start ~/ side == side - 1) ||
        (_moved != null && _moved != tile)) {
      return false;
    }
    final end = start + (vertical ? side : 1);
    final piece = _initial[tile];
    if (start == piece.start &&
        end == piece.end &&
        (!reverse || piece.first == piece.second)) {
      reset();
    } else {
      _moved = tile;
      _placement = (
        start: start,
        end: end,
        first: reverse ? piece.second : piece.first,
        second: reverse ? piece.first : piece.second,
      );
    }
    return true;
  }

  void reset() {
    _moved = null;
    _placement = null;
  }

  List<int> get lineTotals {
    final cells = visible;
    return [
      for (var row = 0; row < side; row++)
        Iterable.generate(
          side,
          (column) => cells[row * side + column] ?? 0,
        ).fold(0, (a, b) => a + b),
      for (var column = 0; column < side; column++)
        Iterable.generate(
          side,
          (row) => cells[row * side + column] ?? 0,
        ).fold(0, (a, b) => a + b),
    ];
  }

  bool get solved => _moved != null && lineTotals.toSet().length == 1;
}
