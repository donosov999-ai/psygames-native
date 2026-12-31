import 'model.dart';

const _steps = [Cell(0, 1), Cell(1, 0), Cell(0, -1), Cell(-1, 0)];

abstract interface class ShadePartitionPuzzle {
  int get width;
  int get height;
  bool contains(Cell cell);
  bool paintSolved(Set<Cell> painted);
  bool solved(Set<Cell> painted, Iterable<Set<Cell>> regions);
}

class ShadePartitionBoard {
  const ShadePartitionBoard(
    this.puzzle, {
    this.marks = const {},
    this.moves = const [],
  });

  final ShadePartitionPuzzle puzzle;
  final Map<Cell, bool> marks;
  final List<Cell> moves;

  Set<Cell> get painted => {
    for (final entry in marks.entries)
      if (entry.value) entry.key,
  };
  bool get dividing => puzzle.paintSolved(painted);
  bool get filled => dividing && moves.length == painted.length;
  bool get solved =>
      filled &&
      puzzle.solved(painted, [
        for (var i = 0; i < moves.length; i += 5) moves.skip(i).take(5).toSet(),
      ]);

  ShadePartitionBoard? tap(Cell cell) {
    if (!puzzle.contains(cell)) return null;
    if (!dividing) {
      final edited = Map<Cell, bool>.of(marks);
      switch (marks[cell]) {
        case null:
          edited[cell] = true;
        case true:
          edited[cell] = false;
        case false:
          edited.remove(cell);
      }
      return ShadePartitionBoard(puzzle, marks: Map.unmodifiable(edited));
    }
    if (filled || marks[cell] != true || moves.contains(cell)) return null;
    final current = moves.skip(moves.length ~/ 5 * 5);
    if (current.isNotEmpty &&
        !_steps.any((step) => current.contains(cell + step))) {
      return null;
    }
    return ShadePartitionBoard(
      puzzle,
      marks: marks,
      moves: List.unmodifiable([...moves, cell]),
    );
  }
}
