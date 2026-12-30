import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/deshon_course.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/partition.dart';

void main() {
  test(
    'all twelve free pentominoes keep their names on rotation and reflection',
    () {
      expect(pentominoShapes, hasLength(12));
      for (final entry in pentominoShapes.entries) {
        for (var turns = 0; turns < 4; turns++) {
          final cells = orient(entry.value, turns: turns, mirror: true);
          expect(pentominoType(cells.toSet()), entry.key);
        }
      }
    },
  );

  test('paths in a region need the same epicenter', () {
    final level = deshonCourse.first;
    final puzzle = PentominousDeshon(
      width: level.puzzle.width,
      height: level.puzzle.height,
      letters: level.puzzle.letters,
      paths: [level.puzzle.paths.first, (entry: const Cell(0, 0), length: 3)],
    );
    expect(level.puzzle.solved(level.solution), isTrue);
    expect(puzzle.solved(level.solution), isFalse);
  });

  test('identical neighboring pentominoes are forbidden', () {
    const puzzle = PentominousDeshon(
      width: 5,
      height: 2,
      letters: {},
      paths: [],
    );
    expect(
      puzzle.solved([
        for (var y = 0; y < 2; y++) {for (var x = 0; x < 5; x++) Cell(x, y)},
      ]),
      isFalse,
    );
  });

  for (final (index, level) in deshonCourse.indexed) {
    test('Deshon ${index + 1} is fully covered and uniquely solved', () {
      expect(level.puzzle.solved(level.solution.skip(1)), isFalse);
      expect(level.puzzle.solved(level.solution), isTrue);
      expect(_count(level.puzzle), 1);
    });
  }
}

int _count(PentominousDeshon puzzle) {
  final cells = {
    for (var y = 0; y < puzzle.height; y++)
      for (var x = 0; x < puzzle.width; x++) Cell(x, y),
  };
  final byCell = {for (final cell in cells) cell: <Set<Cell>>[]};
  final seen = <String>{};
  for (final base in pentominoShapes.values) {
    for (final mirrored in [false, true]) {
      for (var turns = 0; turns < 4; turns++) {
        final shape = orient(base, turns: turns, mirror: mirrored);
        for (final anchor in cells) {
          final region = shape.map((cell) => cell + anchor).toSet();
          if (!region.every(cells.contains)) continue;
          final indices =
              region.map((cell) => cell.y * puzzle.width + cell.x).toList()
                ..sort();
          if (!seen.add(indices.join(','))) continue;
          for (final cell in region) {
            byCell[cell]!.add(region);
          }
        }
      }
    }
  }

  int visit(Set<Cell> remaining, List<Set<Cell>> partition) {
    if (remaining.isEmpty) return puzzle.solved(partition) ? 1 : 0;
    var count = 0;
    for (final candidate in byCell[remaining.first]!) {
      if (candidate.every(remaining.contains)) {
        count += visit(remaining.difference(candidate), [
          ...partition,
          candidate,
        ]);
      }
    }
    return count;
  }

  return visit(cells, []);
}
