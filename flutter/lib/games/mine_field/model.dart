import '../diogen/logic_model.dart';

class MineFieldPuzzle {
  MineFieldPuzzle({
    required this.side,
    required this.start,
    required this.end,
    required Map<int, int> clues,
  }) : clues = Map.unmodifiable(clues),
       layout = LogicLayout.square(side, side) {
    if (side < 2 ||
        !contains(start) ||
        !contains(end) ||
        start == end ||
        this.clues.containsKey(start) ||
        this.clues.containsKey(end) ||
        this.clues.entries.any(
          (entry) =>
              !contains(entry.key) ||
              entry.value < 0 ||
              entry.value >
                  layout
                      .neighbors(entry.key, corners: true)
                      .where(canMine)
                      .length,
        )) {
      throw ArgumentError('Invalid Mine Field clues or endpoints');
    }
  }

  final int side, start, end;
  final Map<int, int> clues;
  final LogicLayout layout;

  bool contains(int cell) => cell >= 0 && cell < side * side;
  bool canMine(int cell) =>
      contains(cell) &&
      cell != start &&
      cell != end &&
      !clues.containsKey(cell);
  bool canVisit(int cell, Set<int> mines) =>
      contains(cell) && !clues.containsKey(cell) && !mines.contains(cell);

  int nearbyMines(int clue, Set<int> mines) =>
      layout.neighbors(clue, corners: true).where(mines.contains).length;

  bool canRestore(Set<int> mines, List<int> path) {
    if (!mines.every(canMine) ||
        path.isEmpty ||
        path.first != start ||
        path.toSet().length != path.length ||
        path.contains(end) && path.last != end) {
      return false;
    }
    for (final (index, cell) in path.indexed) {
      if (!canVisit(cell, mines) ||
          index > 0 && !layout.neighbors(path[index - 1]).contains(cell)) {
        return false;
      }
    }
    return true;
  }

  bool won(Set<int> mines, List<int> path) =>
      canRestore(mines, path) &&
      path.last == end &&
      clues.entries.every((clue) => nearbyMines(clue.key, mines) == clue.value);
}

class MineFieldRound {
  MineFieldRound(this.puzzle, {Set<int>? mines, List<int>? path}) {
    if (mines != null && path != null && puzzle.canRestore(mines, path)) {
      _mines.addAll(mines);
      _path.addAll(path);
    } else {
      _path.add(puzzle.start);
    }
  }

  final MineFieldPuzzle puzzle;
  final _mines = <int>{};
  final _path = <int>[];

  Set<int> get mines => Set.unmodifiable(_mines);
  List<int> get path => List.unmodifiable(_path);
  bool get solved => puzzle.won(_mines, _path);

  bool toggleMine(int cell) {
    if (!puzzle.canMine(cell) || _path.contains(cell)) return false;
    if (!_mines.remove(cell)) _mines.add(cell);
    return true;
  }

  bool trace(int cell) {
    if (_path.length > 1 && _path[_path.length - 2] == cell) {
      _path.removeLast();
      return true;
    }
    if (_path.last == puzzle.end ||
        !puzzle.canVisit(cell, _mines) ||
        _path.contains(cell) ||
        !puzzle.layout.neighbors(_path.last).contains(cell)) {
      return false;
    }
    _path.add(cell);
    return true;
  }
}
