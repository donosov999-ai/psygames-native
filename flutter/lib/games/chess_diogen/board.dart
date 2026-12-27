part 'levels.dart';

enum ChessDiogen {
  knight('018'),
  chain('044'),
  queens('071'),
  arrows('111');

  const ChessDiogen(this.id);
  final String id;

  List<DiogenBoard> get levels => switch (this) {
    knight => _knightLevels,
    chain => _chainLevels,
    queens => _queensLevels,
    arrows => _arrowsLevels,
  };

  String levelId(int level) =>
      'chess_diogen_${id}_${level.toString().padLeft(2, '0')}';
}

const directions = [
  (-1, -1),
  (-1, 0),
  (-1, 1),
  (0, -1),
  (0, 1),
  (1, -1),
  (1, 0),
  (1, 1),
];
const arrowGlyphs = ['↖', '↑', '↗', '←', '→', '↙', '↓', '↘'];
const chainPieces = ['♖', '♗', '♘', '♙'];

class DiogenBoard {
  const DiogenBoard(
    this.size, {
    this.start = 0,
    this.goal = 0,
    this.clues = const {},
    this.blocked = const {},
    this.given = const {},
    this.arrowCells = const {},
    this.innerArrowCore = 0,
    this.legacyArrows = false,
  });

  final int size;
  final int start;
  final int goal;
  final Map<int, int> clues;
  final Set<int> blocked;
  final Map<int, int> given;
  final Set<int> arrowCells;
  final int innerArrowCore;
  final bool legacyArrows;

  int get _coreStart => (size - innerArrowCore) ~/ 2;
  int get _coreEnd => _coreStart + innerArrowCore - 1;

  bool _inSquare(int row, int column, int first, int last) =>
      row >= first && column >= first && row <= last && column <= last;

  bool isArrowCore(int cell) =>
      _inSquare(cell ~/ size, cell % size, _coreStart, _coreEnd);

  int get cellCount => size * size;

  bool contains(int cell) => cell >= 0 && cell < cellCount;

  Iterable<int> ray(int cell, (int, int) direction) sync* {
    var r = cell ~/ size + direction.$1;
    var c = cell % size + direction.$2;
    while (r >= 0 && r < size && c >= 0 && c < size) {
      yield r * size + c;
      r += direction.$1;
      c += direction.$2;
    }
  }

  bool knightJump(int a, int b) {
    final r = (a ~/ size - b ~/ size).abs();
    final c = (a % size - b % size).abs();
    return r * c == 2 && r + c == 3;
  }

  int _turn(int a, int b, int c) =>
      (b ~/ size - a ~/ size) * (c % size - a % size) -
      (b % size - a % size) * (c ~/ size - a ~/ size);

  bool canExtendKnight(List<int> path, int cell) {
    if (!contains(cell) || blocked.contains(cell)) return false;
    if (path.isEmpty) return cell == start;
    final from = path.last;
    if (path.contains(cell) || !knightJump(from, cell)) return false;
    for (var i = 1; i < path.length; i++) {
      final a = path[i - 1], b = path[i];
      if (_turn(a, b, from) * _turn(a, b, cell) < 0 &&
          _turn(from, cell, a) * _turn(from, cell, b) < 0) {
        return false;
      }
    }
    return true;
  }

  int visibleQueens(int cell, Set<int> queens) => directions
      .where((direction) => ray(cell, direction).any(queens.contains))
      .length;

  bool queensSolved(Set<int> queens) =>
      queens.every(
        (cell) => cell >= 0 && cell < cellCount && !clues.containsKey(cell),
      ) &&
      clues.entries.every(
        (clue) => visibleQueens(clue.key, queens) == clue.value,
      );

  bool arrowDirectionAllowed(int cell, int direction) {
    if (!arrowCells.contains(cell) ||
        blocked.contains(cell) ||
        direction < 0 ||
        direction >= directions.length) {
      return false;
    }
    if (legacyArrows) return true;
    final row = cell ~/ size;
    final column = cell % size;
    final (dr, dc) = directions[direction];
    final nextRow = row + dr;
    final nextColumn = column + dc;
    if (!_inSquare(row, column, 1, size - 2)) {
      return _inSquare(nextRow, nextColumn, 1, size - 2);
    }

    final ringStart = _coreStart - 1;
    final ringEnd = _coreEnd + 1;
    final horizontalSide = row == ringStart || row == ringEnd;
    final verticalSide = column == ringStart || column == ringEnd;
    if (innerArrowCore == 0 ||
        !_inSquare(row, column, ringStart, ringEnd) ||
        horizontalSide == verticalSide) {
      return false;
    }

    // The inner arrow ring surrounds the numbered core. A first step
    // must enter the core or leave the ring, never follow its perimeter.
    return _inSquare(nextRow, nextColumn, _coreStart, _coreEnd) ||
        !_inSquare(nextRow, nextColumn, ringStart, ringEnd);
  }

  Iterable<int> arrowTargets(int cell, int direction) sync* {
    if (!arrowDirectionAllowed(cell, direction)) return;
    for (final target in ray(cell, directions[direction])) {
      if (arrowCells.contains(target) || blocked.contains(target)) break;
      if (clues.containsKey(target)) yield target;
    }
  }

  bool arrowsSolved(Map<int, int> arrows) {
    if (arrows.length != arrowCells.length ||
        given.entries.any((entry) => arrows[entry.key] != entry.value)) {
      return false;
    }
    final counts = {for (final cell in clues.keys) cell: 0};
    for (final arrow in arrows.entries) {
      if (!arrowCells.contains(arrow.key) ||
          arrow.value < 0 ||
          arrow.value >= directions.length) {
        return false;
      }
      final targets = arrowTargets(arrow.key, arrow.value).toList();
      if (targets.isEmpty) return false;
      for (final target in targets) {
        counts[target] = counts[target]! + 1;
      }
    }
    return clues.entries.every((clue) => counts[clue.key] == clue.value);
  }

  Iterable<int> _attacks(int cell, int piece, Set<int> occupied) sync* {
    if (piece == 2) {
      yield* occupied.where((target) => knightJump(cell, target));
    } else if (piece == 3) {
      yield* occupied.where(
        (target) =>
            target ~/ size == cell ~/ size - 1 &&
            (target % size - cell % size).abs() == 1,
      );
    } else {
      for (final direction in directions) {
        final straight = direction.$1 == 0 || direction.$2 == 0;
        if (straight != (piece == 0)) continue;
        final target = ray(
          cell,
          direction,
        ).where(occupied.contains).firstOrNull;
        if (target != null) yield target;
      }
    }
  }

  bool chainSolved(Map<int, int> pieces) {
    if (pieces.length != chainPieces.length ||
        given.entries.any((entry) => pieces[entry.key] != entry.value) ||
        pieces.keys.any(blocked.contains) ||
        pieces.values.toSet().length != chainPieces.length ||
        pieces.keys.any((cell) => cell < 0 || cell >= cellCount) ||
        pieces.values.any(
          (piece) => piece < 0 || piece >= chainPieces.length,
        ) ||
        pieces.entries.any((entry) => entry.value == 3 && entry.key < size)) {
      return false;
    }
    final occupied = pieces.keys.toSet();
    final links = <int, int>{};
    for (final entry in pieces.entries) {
      final attacks = _attacks(entry.key, entry.value, occupied).toList();
      if (attacks.length != 1) return false;
      links[entry.key] = attacks.single;
    }
    final first = pieces.keys.first;
    var next = first;
    final visited = <int>{};
    while (visited.add(next)) {
      next = links[next]!;
    }
    return next == first && visited.length == pieces.length;
  }
}
