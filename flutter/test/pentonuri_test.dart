import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/pentonuri.dart';
import 'package:psygames_flutter/games/pentomino/pentonuri_course.dart';

void main() {
  for (final (index, level) in pentonuriCourse.indexed) {
    test(
      'Pentonuri ${index + 1} validates island sizes and the sea pieces',
      () {
        expect(level.puzzle.paintSolved(level.painted), isTrue);
        expect(level.puzzle.solved(level.painted, level.solution), isTrue);
        expect(
          level.puzzle.solved(level.painted, level.solution.skip(1)),
          isFalse,
        );
      },
    );
  }

  test('the same symbol may be a Roman numeral and a pentomino letter', () {
    final level = pentonuriCourse[1];
    final puzzle = level.puzzle as PentonuriPuzzle;
    expect(puzzle.labels[const Cell(1, 4)], 'I');
    expect(puzzle.labels[const Cell(0, 0)], 'I');
    expect(level.painted.contains(const Cell(1, 4)), isFalse);
    expect(level.painted.contains(const Cell(0, 0)), isFalse);
    // The two V clues in this level have different roles.
    expect(puzzle.labels[const Cell(4, 1)], 'V');
    expect(puzzle.labels[const Cell(4, 2)], 'V');
    expect(level.painted.contains(const Cell(4, 1)), isFalse);
    expect(level.painted.contains(const Cell(4, 2)), isTrue);
    expect(puzzle.solved(level.painted, level.solution), isTrue);
  });
}
