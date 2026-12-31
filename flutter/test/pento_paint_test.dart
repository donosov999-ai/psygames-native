import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/pento_paint.dart';
import 'package:psygames_flutter/games/pentomino/pento_paint_course.dart';

void main() {
  for (final (index, level) in pentoPaintCourse.indexed) {
    test('Pento Paint ${index + 1} checks both painting and partition', () {
      var board = PentoPaintBoard(level.puzzle);
      for (final cell in level.painted) {
        expect(board.dividing, isFalse);
        board = board.tap(cell)!;
      }
      expect(board.dividing, isTrue);
      expect(board.solved, isFalse);
      for (final shape in level.solution) {
        final remaining = shape.toSet();
        while (remaining.isNotEmpty) {
          final cell = remaining.firstWhere((cell) => board.tap(cell) != null);
          board = board.tap(cell)!;
          remaining.remove(cell);
        }
      }
      expect(board.solved, isTrue);
      expect(
        level.puzzle.solved(level.painted, level.solution.skip(1)),
        isFalse,
      );
      expect(
        level.puzzle.paintSolved(
          level.painted.toSet()..remove(level.painted.first),
        ),
        isFalse,
      );
    });
  }

  test('row and column clues alone cannot validate an enclosed hole', () {
    const puzzle = PentoPaintPuzzle(
      rows: [
        [3],
        [1, 1],
        [3],
      ],
      columns: [
        [3],
        [1, 1],
        [3],
      ],
      inventory: {},
    );
    expect(
      puzzle.paintSolved({
        for (var y = 0; y < 3; y++)
          for (var x = 0; x < 3; x++)
            if (x != 1 || y != 1) Cell(x, y),
      }),
      isFalse,
    );
  });

  test('row and column clues alone cannot validate a painted 2×2', () {
    const puzzle = PentoPaintPuzzle(
      rows: [
        [2],
        [2],
      ],
      columns: [
        [2],
        [2],
      ],
      inventory: {},
    );
    expect(
      puzzle.paintSolved({
        const Cell(0, 0),
        const Cell(1, 0),
        const Cell(0, 1),
        const Cell(1, 1),
      }),
      isFalse,
    );
  });
}
