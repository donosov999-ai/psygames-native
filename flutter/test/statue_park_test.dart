import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/statue_park.dart';
import 'package:psygames_flutter/games/pentomino/statue_park_course.dart';

void main() {
  for (final (name, levels) in [
    ('Double', doubleStatueParkCourse),
    ('Quad', quadStatueParkCourse),
  ]) {
    for (final (index, level) in levels.indexed) {
      test(
        '$name Statue Park ${index + 1} fits its bank and validates all rules',
        () {
          expect(level.puzzle.solved(level.sections, level.pieces), isTrue);
          expect(
            level.puzzle.solved(level.sections, level.pieces.skip(1)),
            isFalse,
          );
          final placed = <StatuePiece>[];
          for (final solution in level.pieces) {
            final candidates = [
              for (final cell in level.puzzle.cells)
                for (var turn = 0; turn < 4; turn++)
                  for (final mirror in [false, true])
                    level.puzzle.placement(
                      level.sections,
                      placed,
                      section: solution.section,
                      slot: solution.slot,
                      anchor: cell,
                      turns: turn,
                      mirror: mirror,
                    ),
            ];
            final match = candidates.nonNulls.firstWhere(
              (piece) => piece.cells.containsAll(solution.cells),
            );
            placed.add(match);
          }
          expect(level.puzzle.solved(level.sections, placed), isTrue);
        },
      );
    }
  }

  test('Quad enforces a seam across opposing edges', () {
    final level = quadStatueParkCourse.first;
    final original = level.puzzle;
    final seam = original.seams.firstWhere(
      (seam) => (seam.first.x - seam.second.x).abs() > 1,
    );
    final flipped = StatueParkPuzzle(
      width: original.width,
      height: original.height,
      banks: original.banks,
      blackCircles: original.blackCircles,
      whiteCircles: original.whiteCircles,
      quadrants: original.quadrants,
      seams: [(first: seam.first, second: seam.second, equal: !seam.equal)],
    );
    expect(flipped.solved(level.sections, level.pieces), isFalse);
  });

  test('Double cannot leave a section enclosed by the other section', () {
    final level = doubleStatueParkCourse.last;
    final areas = level.puzzle.doubleSections({const Cell(2, 1)});
    expect(level.puzzle.solved(areas, level.pieces), isFalse);
  });
}
