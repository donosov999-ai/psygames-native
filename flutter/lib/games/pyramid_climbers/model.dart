class ClimbersDeal {
  ClimbersDeal({required this.sideLetters, required this.baseLetters})
    : rows = [...sideLetters, ...baseLetters] {
    if (sideLetters.isEmpty ||
        baseLetters.isEmpty ||
        rows.indexed.any((row) => row.$2.length != row.$1 + 1)) {
      throw ArgumentError('Incomplete pyramid projection');
    }
  }

  final List<String> sideLetters;
  final List<String> baseLetters;
  final List<String> rows;

  int get height => rows.length;
  int get bottom => startOf(height - 1);

  static int startOf(int row) => row * (row + 1) ~/ 2;

  late final cells = [
    for (final (r, letters) in rows.indexed)
      for (final (c, letter) in letters.split('').indexed)
        (row: r, column: c, letter: letter),
  ];

  List<List<int>> start() => [
    for (var c = 0; c < height; c++) [bottom + c],
  ];

  bool upward(int from, int to) {
    if (!inBounds(from) || !inBounds(to)) return false;
    final a = cells[from];
    final b = cells[to];
    return b.row + 1 == a.row &&
        (b.column == a.column || b.column + 1 == a.column);
  }

  bool inBounds(int index) => index >= 0 && index < cells.length;

  bool legalExtension(List<List<int>> paths, int climber, int to) {
    if (climber < 0 || climber >= height || !inBounds(to)) return false;
    final current = paths[climber];
    return upward(current.last, to) &&
        paths.every((path) => !path.contains(to)) &&
        current.every((cell) => cells[cell].letter != cells[to].letter);
  }

  bool canRestore(List<List<int>> paths) {
    if (paths.length != height) return false;
    final occupied = <int>{};
    for (final (climber, path) in paths.indexed) {
      if (path.isEmpty || path.first != bottom + climber) return false;
      final seen = <String>{};
      for (final (i, cell) in path.indexed) {
        if (!inBounds(cell) ||
            !occupied.add(cell) ||
            !seen.add(cells[cell].letter) ||
            (i > 0 && !upward(path[i - 1], cell))) {
          return false;
        }
      }
    }
    return true;
  }

  bool solved(List<List<int>> paths) =>
      canRestore(paths) &&
      paths.fold<int>(0, (count, path) => count + path.length) == cells.length;
}
