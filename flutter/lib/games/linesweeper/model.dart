import '../diogen/logic_model.dart';

class LinesweeperPuzzle {
  LinesweeperPuzzle({required this.side, required Map<int, int> clues})
    : clues = Map.unmodifiable(clues),
      layout = LogicLayout.square(side, side) {
    if (side < 2 ||
        clues.entries.any(
          (clue) =>
              clue.key < 0 ||
              clue.key >= layout.cells.length ||
              clue.value < 0 ||
              clue.value >
                  layout
                      .neighbors(clue.key, corners: true)
                      .where(canUse)
                      .length,
        )) {
      throw ArgumentError('Invalid Linesweeper puzzle');
    }
  }

  final int side;
  final Map<int, int> clues;
  final LogicLayout layout;

  bool canUse(int cell) =>
      cell >= 0 && cell < layout.cells.length && !clues.containsKey(cell);

  bool canRestore(List<int> path) {
    final seen = <int>{};
    for (final (index, cell) in path.indexed) {
      if (!canUse(cell) ||
          !seen.add(cell) ||
          index > 0 && !layout.neighbors(path[index - 1]).contains(cell)) {
        return false;
      }
    }
    return true;
  }

  bool canClose(List<int> path) =>
      path.length >= 4 && layout.neighbors(path.last).contains(path.first);

  int clueCount(int cell, Set<int> path) =>
      layout.neighbors(cell, corners: true).where(path.contains).length;

  bool won(List<int> path) {
    if (!canRestore(path) || !canClose(path)) return false;
    final visited = path.toSet();
    return clues.entries.every(
      (clue) => clueCount(clue.key, visited) == clue.value,
    );
  }
}
