import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/neptune_course.dart';
import 'package:psygames_flutter/games/pentomino/planet_rings.dart';
import 'package:psygames_flutter/games/pentomino/venus_course.dart';

void main() {
  for (final (index, level) in neptuneCourse.indexed) {
    test('Neptune ${index + 1} validates the authored shade and alignment', () {
      expect(level.solution.neptuneSolved(level.shaded, level.clues), isTrue);
      expect(level.start.neptuneSolved(level.shaded, level.clues), isFalse);
    });
  }
  for (final (index, level) in venusCourse.indexed) {
    test('Venus ${index + 1} validates the authored regions and alignment', () {
      expect(level.solution.venusSolved(level.regions, level.labels), isTrue);
      expect(level.start.venusSolved(level.regions, level.labels), isFalse);
    });
  }
  test('Neptune connects sectors across the seam', () {
    const rings = PlanetRings(5);
    final paint = {Cell(4, 0), Cell(0, 0)};
    expect(rings.neptuneSolved(paint, {Cell(4, 0): 2, Cell(1, 0): 13}), isTrue);
    expect(rings.neptuneSolved(paint, {Cell(4, 0): 1}), isFalse);
  });

  test('Neptune ring rotation moves cell clues and marks together', () {
    const rings = PlanetRings(5);
    final paint = {Cell(0, 0), Cell(0, 1)};
    final numbers = {Cell(0, 1): 2};
    expect(rings.neptuneSolved(paint, numbers), isTrue);
    final moved = rings.turn(1, 1);
    expect(moved.aligned(const Cell(0, 1)), const Cell(1, 1));
    expect(moved.neptuneSolved(paint, numbers), isFalse);
    expect(moved.turn(1, -1).neptuneSolved(paint, numbers), isTrue);
  });

  test('Venus checks a pentomino crossing the wrapped edge', () {
    const rings = PlanetRings(10, offsets: [0, 2, 0]);
    const rows = ['AAAAC', 'ABCCC', 'BBBBC'];
    final regions = <Set<Cell>>[];
    for (var block = 0; block < 2; block++) {
      for (final label in ['A', 'B', 'C']) {
        regions.add({
          for (final (y, row) in rows.indexed)
            for (var x = 0; x < row.length; x++)
              if (row[x] == label)
                Cell((x + block * 5 + 8 - rings.offsets[y]) % 10, y),
        });
      }
    }
    final clues = {Cell(8, 0): 'L', Cell(0, 1): 'C'};
    expect(rings.venusSolved(regions, clues), isTrue);
    expect(rings.venusSolved(regions, {Cell(8, 0): 'T'}), isFalse);
    expect(rings.turn(1, 1).venusSolved(regions, clues), isFalse);
  });
}
