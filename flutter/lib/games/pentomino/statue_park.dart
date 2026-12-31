import 'model.dart';

const _steps = [Cell(0, 1), Cell(1, 0), Cell(0, -1), Cell(-1, 0)];

typedef StatueSeam = ({Cell first, Cell second, bool equal});
typedef StatuePiece = ({int section, int slot, Set<Cell> cells});

class StatueParkPuzzle {
  const StatueParkPuzzle({
    required this.width,
    required this.height,
    required this.banks,
    required this.blackCircles,
    required this.whiteCircles,
    this.quadrants,
    this.seams = const [],
  });

  final int width;
  final int height;
  final List<List<Piece>> banks;
  final Set<Cell> blackCircles;
  final Set<Cell> whiteCircles;
  final List<Set<Cell>>? quadrants;
  final List<StatueSeam> seams;

  bool contains(Cell cell) =>
      cell.x >= 0 && cell.x < width && cell.y >= 0 && cell.y < height;
  bool onEdge(Cell cell) =>
      cell.x == 0 || cell.x == width - 1 || cell.y == 0 || cell.y == height - 1;

  Iterable<Cell> get cells sync* {
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        yield Cell(x, y);
      }
    }
  }

  List<Set<Cell>> doubleSections(Set<Cell> second) => [
    cells.toSet().difference(second),
    second,
  ];

  StatuePiece? placement(
    List<Set<Cell>> sections,
    Iterable<StatuePiece> placed, {
    required int section,
    required int slot,
    required Cell anchor,
    int turns = 0,
    bool mirror = false,
  }) {
    if (section < 0 ||
        section >= banks.length ||
        section >= sections.length ||
        slot < 0 ||
        slot >= banks[section].length) {
      return null;
    }
    final body = {
      for (final offset in orient(
        banks[section][slot],
        turns: turns,
        mirror: mirror,
      ))
        anchor + offset,
    };
    if (body.any(
      (cell) =>
          !contains(cell) ||
          !sections[section].contains(cell) ||
          whiteCircles.contains(cell),
    )) {
      return null;
    }
    for (final piece in placed) {
      if (body.any(piece.cells.contains)) return null;
      if (piece.section == section &&
          (piece.slot == slot ||
              body.any(
                (cell) =>
                    _steps.any((step) => piece.cells.contains(cell + step)),
              ))) {
        return null;
      }
    }
    return (section: section, slot: slot, cells: Set<Cell>.unmodifiable(body));
  }

  bool solved(List<Set<Cell>> sections, Iterable<StatuePiece> pieces) {
    if (sections.length != banks.length) return false;
    final coveredSections = <Cell>{};
    for (final (index, region) in sections.indexed) {
      if (!_connected(region) ||
          region.any((cell) => !contains(cell) || !coveredSections.add(cell)) ||
          (quadrants == null && !region.any(onEdge))) {
        return false;
      }
      if (quadrants case final fixed?) {
        if (region.length != fixed[index].length ||
            !region.containsAll(fixed[index])) {
          return false;
        }
      }
    }
    if (coveredSections.length != width * height) return false;
    final occupied = <Cell>{};
    final piecesBySection = List.generate(banks.length, (_) => <StatuePiece>[]);
    for (final piece in pieces) {
      if (piece.section < 0 ||
          piece.section >= banks.length ||
          piece.slot < 0 ||
          piece.slot >= banks[piece.section].length ||
          !piece.cells.every(sections[piece.section].contains) ||
          piece.cells.any(
            (cell) => whiteCircles.contains(cell) || occupied.contains(cell),
          )) {
        return false;
      }
      final section = piecesBySection[piece.section];
      if (!_matchesShape(piece.cells, banks[piece.section][piece.slot]) ||
          section.any(
            (other) =>
                other.slot == piece.slot ||
                piece.cells.any(
                  (cell) =>
                      _steps.any((step) => other.cells.contains(cell + step)),
                ),
          )) {
        return false;
      }
      section.add(piece);
      occupied.addAll(piece.cells);
    }
    if (!occupied.containsAll(blackCircles)) return false;
    for (var i = 0; i < sections.length; i++) {
      if (piecesBySection[i].length != banks[i].length ||
          !_connected(sections[i].difference(occupied))) {
        return false;
      }
    }
    return seams.every(
      (seam) =>
          (occupied.contains(seam.first) == occupied.contains(seam.second)) ==
          seam.equal,
    );
  }
}

bool _matchesShape(Set<Cell> cells, Piece piece) {
  if (cells.length != piece.length) return false;
  final normalized = orient(cells.toList()).toSet();
  for (final mirror in [false, true]) {
    for (var turns = 0; turns < 4; turns++) {
      if (normalized.containsAll(orient(piece, turns: turns, mirror: mirror))) {
        return true;
      }
    }
  }
  return false;
}

bool _connected(Set<Cell> cells) {
  if (cells.isEmpty) return false;
  final visited = {cells.first};
  final queue = [cells.first];
  for (var i = 0; i < queue.length; i++) {
    for (final step in _steps) {
      final next = queue[i] + step;
      if (cells.contains(next) && visited.add(next)) queue.add(next);
    }
  }
  return visited.length == cells.length;
}
