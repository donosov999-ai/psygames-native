typedef TripletClue = ({int occupied, int sum});

class NumberTriplets {
  const NumberTriplets(this.size, this.rows, this.columns);

  final int size;
  final List<TripletClue> rows;
  final List<TripletClue> columns;

  List<int>? triple(int start, int end) {
    if (start < 0 || end < 0 || start >= size * size || end >= size * size) {
      return null;
    }
    final dx = (start % size - end % size).abs();
    final dy = (start ~/ size - end ~/ size).abs();
    return (dx == 2 && dy == 0) || (dx == 0 && dy == 2)
        ? [start, (start + end) ~/ 2, end]
        : null;
  }

  bool fits(List<List<int>> triples, List<int> piece) {
    if (piece.length != 3) return false;
    final line = triple(piece.first, piece.last);
    if (line == null || line[1] != piece[1]) return false;
    return triples.every(
      (other) =>
          other.every((used) => piece.every((cell) => !_touches(cell, used))),
    );
  }

  bool _touches(int a, int b) =>
      (a % size - b % size).abs() <= 1 && (a ~/ size - b ~/ size).abs() <= 1;

  bool solves(List<List<int>> triples) {
    final accepted = <List<int>>[];
    final values = List.filled(size * size, 0);
    for (final piece in triples) {
      if (!fits(accepted, piece)) return false;
      accepted.add(piece);
      for (final (index, cell) in piece.indexed) {
        values[cell] = index + 1;
      }
    }
    for (var line = 0; line < size; line++) {
      final row = values.sublist(line * size, (line + 1) * size);
      final col = [for (var r = 0; r < size; r++) values[r * size + line]];
      if (_clue(row) != rows[line] || _clue(col) != columns[line]) return false;
    }
    return true;
  }

  static TripletClue _clue(List<int> values) => (
    occupied: values.where((value) => value > 0).length,
    sum: values.fold(0, (sum, value) => sum + value),
  );

  static NumberTriplets fromClues(
    int size,
    List<(int, int)> row,
    List<(int, int)> col,
  ) => NumberTriplets(
    size,
    [for (final (occupied, sum) in row) (occupied: occupied, sum: sum)],
    [for (final (occupied, sum) in col) (occupied: occupied, sum: sum)],
  );

  // Original arrangements; counts and sums were derived from them. The
  // constraints (including direction) have exactly one solution per board.
  static final boards = [
    fromClues(
      5,
      [(3, 6), (0, 0), (1, 3), (4, 8), (1, 1)],
      [(4, 7), (1, 2), (2, 4), (1, 2), (1, 3)],
    ),
    fromClues(
      7,
      [(1, 1), (1, 2), (4, 9), (0, 0), (3, 3), (3, 6), (3, 9)],
      [(4, 9), (1, 2), (1, 1), (3, 6), (0, 0), (6, 12), (0, 0)],
    ),
  ];
}
