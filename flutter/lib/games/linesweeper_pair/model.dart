import '../linesweeper/model.dart';

typedef GarlandClue = ({int row, int column, int number});

class LinesweeperPair {
  LinesweeperPair({
    required this.lines,
    required this.mineCount,
    required List<GarlandClue> garland,
  }) : garland = List.unmodifiable(garland) {
    if (mineCount < 1 ||
        mineCount > lines.layout.cells.length - lines.clues.length ||
        garland.isEmpty ||
        garland.map((cell) => (cell.row, cell.column)).toSet().length !=
            garland.length ||
        garland.any(
          (cell) =>
              cell.row < 0 ||
              cell.column < 0 ||
              cell.row >= lines.side ||
              cell.column >= lines.side ||
              cell.number < 0 ||
              cell.number > 8,
        )) {
      throw ArgumentError('Invalid Minesweeper and Linesweeper pair');
    }
  }

  final LinesweeperPuzzle lines;
  final int mineCount;
  final List<GarlandClue> garland;

  Map<int, int>? overlayAt(int origin) {
    final side = lines.side;
    if (!lines.canUse(origin)) return null;
    final row = origin ~/ side;
    final col = origin % side;
    final overlay = <int, int>{};
    for (final cell in garland) {
      if (row + cell.row >= side || col + cell.column >= side) return null;
      final index = (row + cell.row) * side + col + cell.column;
      if (!lines.canUse(index)) return null;
      overlay[index] = cell.number;
    }
    return overlay;
  }

  bool acceptsMines(Set<int> mines, int origin) {
    final overlay = overlayAt(origin);
    if (overlay == null ||
        mines.length != mineCount ||
        mines.any((cell) => !lines.canUse(cell) || overlay.containsKey(cell))) {
      return false;
    }
    return [
      ...lines.clues.entries,
      ...overlay.entries,
    ].every((clue) => lines.clueCount(clue.key, mines) == clue.value);
  }

  bool won({
    required List<int> loop,
    required Set<int> mines,
    required int origin,
  }) => lines.won(loop) && acceptsMines(mines, origin);
}
