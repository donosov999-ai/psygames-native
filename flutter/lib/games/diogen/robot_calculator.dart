enum RobotMove {
  up(-1, 0, '↑'),
  right(0, 1, '→'),
  down(1, 0, '↓'),
  left(0, -1, '←');

  const RobotMove(this.dr, this.dc, this.arrow);
  final int dr, dc;
  final String arrow;
}

class RobotPuzzle {
  const RobotPuzzle(this.n, this.start, this.finish, this.walls, this.limit);
  final int n, start, finish, limit;
  final Set<int> walls;

  List<int> run(List<int> program) {
    final path = [start];
    if (program.isEmpty ||
        program.length > limit ||
        program.any((i) => i < 0 || i >= RobotMove.values.length)) {
      return path;
    }
    final seen = <(int, int)>{};
    var pointer = 0;
    while (path.last != finish && seen.add((path.last, pointer))) {
      final move = RobotMove.values[program[pointer]];
      final r = path.last ~/ n + move.dr;
      final c = path.last % n + move.dc;
      final inside = r >= 0 && r < n && c >= 0 && c < n;
      final next = r * n + c;
      path.add(inside && !walls.contains(next) ? next : path.last);
      pointer = (pointer + 1) % program.length;
    }
    return path;
  }
}

const sevenSegments = [63, 6, 91, 79, 102, 109, 125, 7, 127, 111];

class BrokenCalculator {
  const BrokenCalculator(this.rows);
  final List<List<int>> rows;

  // A segment permutation exists iff the multiset of the three-row patterns
  // of its seven segments is the same, independently in each display slot.
  static List<int> _patterns(Iterable<int> masks) {
    final values = masks.toList();
    return [
      for (var s = 0; s < 7; s++)
        ((values[0] >> s) & 1) |
            (((values[1] >> s) & 1) << 1) |
            (((values[2] >> s) & 1) << 2),
    ]..sort();
  }

  static List<int> _display(int n) => [
    for (final glyph in '$n'.padLeft(4).split(''))
      glyph == ' ' ? 0 : sevenSegments[int.parse(glyph)],
  ];

  bool won(List<int> numbers) {
    if (numbers.length != 3 ||
        numbers.any((n) => n <= 0 || n > 9999) ||
        numbers[0] * numbers[1] != numbers[2]) {
      return false;
    }
    final digits = numbers.map(_display).toList();
    for (var column = 0; column < 4; column++) {
      final expected = _patterns(rows.map((row) => row[column]));
      final actual = _patterns(digits.map((row) => row[column]));
      if (expected.indexed.any((e) => actual[e.$1] != e.$2)) return false;
    }
    return true;
  }

  Iterable<List<int>> solutions() sync* {
    int places(List<int> row) => row.where((v) => v != 0).length;
    final maxA = [0, 9, 99, 999, 9999][places(rows[0])];
    final maxB = [0, 9, 99, 999, 9999][places(rows[1])];
    int minFor(int max) => max ~/ 10 + 1;
    for (var a = minFor(maxA); a <= maxA; a++) {
      for (var b = minFor(maxB); b <= maxB && a * b <= 9999; b++) {
        final answer = [a, b, a * b];
        if (won(answer)) yield answer;
      }
    }
  }
}
