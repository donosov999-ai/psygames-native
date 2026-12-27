class NumberStar {
  NumberStar._(this.targets, this.given)
    : _values = List.generate(cellCount, (cell) => given[cell]);

  static const cellCount = 12;
  static const boardCount = 3;

  /// Triangles are indexed from top to bottom, left to right within each band.
  /// Horizontal clues first, then the diagonal clues from left to right.
  static const lines = [
    [1, 2, 3, 4, 5],
    [6, 7, 8, 9, 10],
    [6, 7, 2, 3, 0],
    [11, 8, 9, 4, 5],
    [11, 8, 7, 2, 1],
    [10, 9, 4, 3, 0],
  ];

  final List<int> targets;
  final Map<int, int> given;
  final List<int?> _values;

  static NumberStar board(int index) => switch (index) {
    0 => NumberStar._(
      const [21, 42, 40, 32, 29, 30],
      const {0: 10, 1: 4, 2: 3, 3: 6, 6: 12, 9: 11},
    ),
    1 => NumberStar._(
      const [27, 36, 32, 25, 34, 32],
      const {2: 4, 3: 2, 6: 5, 8: 1},
    ),
    2 => NumberStar._(
      const [27, 36, 38, 30, 32, 36],
      const {2: 11, 7: 3, 10: 9},
    ),
    _ => throw RangeError.range(index, 0, boardCount - 1),
  };

  int? valueAt(int cell) => _values[cell];

  bool isUsed(int value) => _values.contains(value);

  bool put(int cell, int? value) {
    if (given.containsKey(cell)) return false;
    if (value != null &&
        (value < 1 ||
            value > cellCount ||
            (isUsed(value) && _values[cell] != value))) {
      return false;
    }
    _values[cell] = value;
    return true;
  }

  int? lineTotal(int line) {
    var total = 0;
    for (final cell in lines[line]) {
      final value = _values[cell];
      if (value == null) return null;
      total += value;
    }
    return total;
  }

  bool lineCorrect(int line) => lineTotal(line) == targets[line];

  bool get solved =>
      !_values.contains(null) &&
      List.generate(lines.length, lineCorrect).every((correct) => correct);
}
