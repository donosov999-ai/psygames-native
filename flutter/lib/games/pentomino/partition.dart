import 'model.dart';

const _steps = [Cell(0, 1), Cell(1, 0), Cell(0, -1), Cell(-1, 0)];

const _patterns = {
  'F': ['.##', '##.', '.#.'],
  'I': ['#####'],
  'L': ['#.', '#.', '#.', '##'],
  'N': ['##..', '.###'],
  'P': ['##', '##', '#.'],
  'T': ['###', '.#.', '.#.'],
  'U': ['#.#', '###'],
  'V': ['#..', '#..', '###'],
  'W': ['#..', '##.', '.##'],
  'X': ['.#.', '###', '.#.'],
  'Y': ['.#', '##', '.#', '.#'],
  'Z': ['##.', '.#.', '.##'],
};

final pentominoShapes = Map<String, Piece>.unmodifiable({
  for (final entry in _patterns.entries)
    entry.key: List<Cell>.unmodifiable([
      for (final (y, row) in entry.value.indexed)
        for (var x = 0; x < row.length; x++)
          if (row[x] == '#') Cell(x, y),
    ]),
});

String _signature(Iterable<Cell> cells) {
  final sorted = cells.toList()
    ..sort((a, b) => a.y == b.y ? a.x.compareTo(b.x) : a.y.compareTo(b.y));
  return sorted.map((cell) => '${cell.x},${cell.y}').join(';');
}

final _typesByOrientation = {
  for (final entry in pentominoShapes.entries)
    for (final mirror in [false, true])
      for (var turns = 0; turns < 4; turns++)
        _signature(orient(entry.value, turns: turns, mirror: mirror)):
            entry.key,
};

String? pentominoType(Set<Cell> cells) => cells.length == 5
    ? _typesByOrientation[_signature(orient(cells.toList()))]
    : null;

typedef DeshonClue = ({Cell entry, int length});

class DeshonBoard {
  const DeshonBoard(this.puzzle, [this.moves = const []]);

  final PentominousDeshon puzzle;
  final List<Cell> moves;

  int get completedRegions => moves.length ~/ 5;
  bool get filled => moves.length == puzzle.width * puzzle.height;
  bool get solved =>
      filled &&
      puzzle.solved([
        for (var i = 0; i < completedRegions; i++)
          moves.skip(i * 5).take(5).toSet(),
      ]);

  DeshonBoard? select(Cell cell) {
    if (filled || !puzzle.contains(cell) || moves.contains(cell)) return null;
    final partial = moves.skip(completedRegions * 5);
    if (partial.isNotEmpty &&
        !_steps.any((step) => partial.contains(cell + step))) {
      return null;
    }
    return DeshonBoard(puzzle, List.unmodifiable([...moves, cell]));
  }

  DeshonBoard undo() => moves.isEmpty
      ? this
      : DeshonBoard(puzzle, List.unmodifiable(moves.take(moves.length - 1)));
}

class PentominousDeshon {
  const PentominousDeshon({
    required this.width,
    required this.height,
    required this.letters,
    required this.paths,
  });

  final int width;
  final int height;
  final Map<Cell, String> letters;
  final List<DeshonClue> paths;

  bool contains(Cell cell) =>
      cell.x >= 0 && cell.x < width && cell.y >= 0 && cell.y < height;

  bool solved(Iterable<Set<Cell>> regions) {
    final types = <Cell, String>{};
    for (final cells in regions) {
      final type = pentominoType(cells);
      if (type == null ||
          cells.any(
            (cell) =>
                !contains(cell) ||
                types.containsKey(cell) ||
                (letters.containsKey(cell) && letters[cell] != type) ||
                _steps.any((step) => types[cell + step] == type),
          )) {
        return false;
      }
      final clues = paths.where((clue) => cells.contains(clue.entry)).toList();
      if (clues.isNotEmpty &&
          !cells.any(
            (center) => clues.every(
              (clue) => _hasPath(cells, clue.entry, center, clue.length, {
                clue.entry,
              }),
            ),
          )) {
        return false;
      }
      for (final cell in cells) {
        types[cell] = type;
      }
    }
    return types.length == width * height;
  }
}

bool _hasPath(
  Set<Cell> region,
  Cell current,
  Cell center,
  int remaining,
  Set<Cell> visited,
) {
  if (remaining == 1) return current == center;
  if (remaining < 1 || remaining > region.length || current == center) {
    return false;
  }
  for (final step in _steps) {
    final next = current + step;
    if (!region.contains(next) || !visited.add(next)) continue;
    final reaches = _hasPath(region, next, center, remaining - 1, visited);
    visited.remove(next);
    if (reaches) return true;
  }
  return false;
}
