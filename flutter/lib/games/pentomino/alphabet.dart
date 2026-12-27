import 'dart:math';

import 'model.dart';

typedef Stroke = ({Cell from, Cell to});
typedef LetterMove = ({String letter, int board, Cell origin});

/// Original straight-line block letters. Each token is a polyline of
/// integer vertices, with a space between separate strokes.
const _outlines = {
  'A': '03 10 23  12 02',
  'B': '03 00 20 21 01  21 22 23 03',
  'C': '20 00 03 23',
  'D': '00 03 13 22 21 10 00',
  'E': '20 00 03 23  01 11',
  'F': '20 00 03  01 11',
  'G': '20 00 03 23 22 12',
  'H': '00 03  20 23  01 21',
  'I': '00 20  10 13  03 23',
  'J': '00 20 23 03 02',
  'K': '00 03  20 01 23',
  'L': '00 03 23',
  'M': '03 00 11 20 23',
  'N': '03 00 23 20',
  'O': '00 20 23 03 00',
  'P': '03 00 20 21 01',
  'Q': '00 20 23 03 00  12 24',
  'R': '03 00 20 21 01 23',
  'S': '20 00 01 21 23 03',
  'T': '00 20  10 13',
  'U': '00 03 23 20',
  'V': '00 13 20',
  'W': '00 13 21 33 40',
  'X': '00 23  20 03',
  'Y': '00 11 20  11 13',
  'Z': '00 20 03 23',
};

final alphabetStrokes = Map<String, List<Stroke>>.unmodifiable({
  for (final entry in _outlines.entries)
    entry.key: List<Stroke>.unmodifiable([
      for (final line in entry.value.split(RegExp('  +')))
        for (final (index, token) in line.split(' ').indexed)
          if (index > 0)
            (from: _vertex(line.split(' ')[index - 1]), to: _vertex(token)),
    ]),
});

Cell _vertex(String token) => Cell(int.parse(token[0]), int.parse(token[1]));

Iterable<Stroke> placedStrokes(LetterMove move) =>
    alphabetStrokes[move.letter]!.map<Stroke>(
      (stroke) =>
          (from: stroke.from + move.origin, to: stroke.to + move.origin),
    );

class AlphabetLevel {
  const AlphabetLevel(
    this.width,
    this.height,
    this.perBoard,
    this.palette,
    this.rows,
    this.columns,
    this.solution,
    this.givens,
  );
  final int width;
  final int height;
  final int perBoard;
  final List<String> palette;
  final List<List<int>> rows;
  final List<List<int>> columns;
  final List<LetterMove> solution;
  final int givens;

  AlphabetBoard start() =>
      AlphabetBoard(this, List.unmodifiable(solution.take(givens)));
}

class AlphabetBoard {
  const AlphabetBoard(this.level, [this.moves = const []]);
  final AlphabetLevel level;
  final List<LetterMove> moves;

  Iterable<LetterMove> onBoard(int board) =>
      moves.where((move) => move.board == board);

  AlphabetBoard? place(LetterMove move) {
    if (move.board < 0 ||
        move.board >= level.rows.length ||
        !level.palette.contains(move.letter) ||
        moves.any((entry) => entry.letter == move.letter) ||
        onBoard(move.board).length == level.perBoard) {
      return null;
    }
    final strokes = placedStrokes(move).toList();
    bool fits(Cell p) =>
        p.x >= 0 && p.x <= level.width && p.y >= 0 && p.y <= level.height;
    if (strokes.any((stroke) => !fits(stroke.from) || !fits(stroke.to))) {
      return null;
    }
    final other = onBoard(move.board).expand(placedStrokes);
    if (other.any(
      (stroke) => strokes.any((candidate) => _touches(stroke, candidate)),
    )) {
      return null;
    }
    return AlphabetBoard(level, List.unmodifiable([...moves, move]));
  }

  AlphabetBoard? remove(LetterMove move) {
    final index = moves.indexOf(move);
    if (index < level.givens || index < 0) return null;
    return AlphabetBoard(level, List.unmodifiable([...moves]..removeAt(index)));
  }

  bool get solved {
    for (var board = 0; board < level.rows.length; board++) {
      if (onBoard(board).length != level.perBoard ||
          !_same(projections(board, rows: true), level.rows[board]) ||
          !_same(projections(board, rows: false), level.columns[board])) {
        return false;
      }
    }
    return true;
  }

  List<int> projections(int board, {required bool rows}) {
    final count = rows ? level.height : level.width;
    final strokes = onBoard(board).expand(placedStrokes);
    final totals = List.filled(count, 0);
    for (final line in List.generate(count, (index) => index)) {
      final ray = 2 * line + 1; // Halfway between grid vertices.
      final crossings = <(int, int)>{};
      for (final stroke in strokes) {
        final a = rows ? stroke.from.y : stroke.from.x;
        final b = rows ? stroke.to.y : stroke.to.x;
        if (ray <= 2 * min(a, b) || ray >= 2 * max(a, b)) continue;
        final from = rows ? stroke.from.x : stroke.from.y;
        final to = rows ? stroke.to.x : stroke.to.y;
        final denominator = 2 * (b - a);
        final numerator = from * denominator + (ray - 2 * a) * (to - from);
        final divisor = numerator.gcd(denominator) * denominator.sign;
        crossings.add((numerator ~/ divisor, denominator ~/ divisor));
      }
      totals[line] = crossings.length;
    }
    return totals;
  }
}

bool _same(List<int> a, List<int> b) =>
    a.length == b.length && a.indexed.every((entry) => entry.$2 == b[entry.$1]);

bool _touches(Stroke a, Stroke b) {
  int cross(Cell p, Cell q, Cell r) =>
      (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x);
  bool within(Cell p, Stroke s) =>
      p.x >= min(s.from.x, s.to.x) &&
      p.x <= max(s.from.x, s.to.x) &&
      p.y >= min(s.from.y, s.to.y) &&
      p.y <= max(s.from.y, s.to.y);
  final u = cross(a.from, a.to, b.from);
  final v = cross(a.from, a.to, b.to);
  final x = cross(b.from, b.to, a.from);
  final y = cross(b.from, b.to, a.to);
  return (u * v < 0 && x * y < 0) ||
      (u == 0 && within(b.from, a)) ||
      (v == 0 && within(b.to, a)) ||
      (x == 0 && within(a.from, b)) ||
      (y == 0 && within(a.to, b));
}

final alphabetCourse = List<AlphabetLevel>.unmodifiable([
  _level(1, 2, 0, 1),
  _level(1, 3, 3, 1),
  _level(2, 2, 6, 2),
  _level(2, 3, 9, 1),
  _level(2, 4, 12, 1),
  _level(3, 3, 15, 1),
  _level(3, 4, 18, 0),
  _level(3, 5, 21, 0),
  _level(4, 5, 24, 0),
  _level(4, 6, 1, 1),
]);

AlphabetLevel _level(int boards, int perBoard, int seed, int givens) {
  const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  final pool = [
    for (var i = 0; i < boards * perBoard + 2; i++)
      letters[(i * 7 + seed) % 26],
  ];
  final width = min(perBoard, 3) * 6 + 1;
  final height = (perBoard > 3 ? 2 : 1) * 6 + 1;
  final moves = List<LetterMove>.unmodifiable([
    for (var board = 0; board < boards; board++)
      for (var index = 0; index < perBoard; index++)
        (
          letter: pool[board * perBoard + index],
          board: board,
          origin: Cell(
            1 + (index % 3) * 6 - (seed + board + index) % 2,
            1 + index ~/ 3 * 6 - (seed + index) % 2,
          ),
        ),
  ]);
  final palette = List<String>.unmodifiable([...pool]..sort());
  final scratch = AlphabetBoard(
    AlphabetLevel(width, height, perBoard, palette, [], [], moves, givens),
    moves,
  );
  return AlphabetLevel(
    width,
    height,
    perBoard,
    palette,
    List.unmodifiable([
      for (var i = 0; i < boards; i++) scratch.projections(i, rows: true),
    ]),
    List.unmodifiable([
      for (var i = 0; i < boards; i++) scratch.projections(i, rows: false),
    ]),
    moves,
    givens,
  );
}
