import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/numeric_pyramid/deals.dart';
import 'package:psygames_flutter/games/numeric_pyramid/lesson.dart';
import 'package:psygames_flutter/games/numeric_pyramid/model.dart';

void main() {
  test(
    'two banks of ten have distinct valid grids and fully rendered lessons',
    () {
      for (final course in [balancedParityCourse, numericPyramidCourse]) {
        expect(course, hasLength(10));
        expect(course.last.height, 9);
        for (final puzzle in course) {
          expect(puzzle.won(puzzle.solution), isTrue);
          expect(puzzle.won(puzzle.givens), isFalse);
        }
      }
      for (final mode in NumericPyramidMode.values) {
        expect(() => numericPyramidLesson(mode), returnsNormally);
      }
    },
  );

  test('numeric pyramid requires valid operations, shadows and white dots', () {
    final p = numericPyramidCourse.first;
    final (a, b) = p.dots.first;
    final dot = p.rules.firstWhere(
      (r) => r.cells.length == 2 && r.cells.first == a && r.cells.last == b,
    );
    expect(dot.allows([1, 2]), isTrue);
    expect(dot.allows([3, 1]), isFalse);
    final operation = p.rules.firstWhere((r) => r.cells.join(',') == '0,1,2');
    expect(operation.allows([4, 2, 2]), isTrue);
    expect(operation.allows([1, 3, 2]), isTrue);
    expect(operation.allows([2, 3, 2]), isFalse);
    final shadedRow = p.shaded.first;
    final grayRule = p.rules[shadedRow];
    expect(grayRule.allows(List.filled(shadedRow + 1, 2)), isTrue);
    expect(
      grayRule.allows(List.generate(shadedRow + 1, (i) => i + 1)),
      isFalse,
    );
    expect(p.rules.last.allows([3, 1, 2]), isTrue);
  });

  test(
    'balanced parity enforces each axis, even projection and equal counts',
    () {
      final p = balancedParityCourse.first;
      final shadow = p.shaded.first;
      final evenRule = p.rules.firstWhere(
        (r) =>
            r.cells.length == 1 && r.cells.single == shadow && !r.allows([1]),
      );
      expect(evenRule.allows([2]), isTrue);
      final rows = [
        [10, 11, 12, 13, 14],
        [0, 1, 3, 6, 10],
        [0, 2, 5, 9, 14],
      ];
      for (final cells in rows) {
        final rule = p.rules.firstWhere(
          (r) => r.cells.join(',') == cells.join(','),
        );
        expect(rule.allows([1, 2, 3, 4, 5]), isTrue);
        expect(rule.allows([1, 1, 3, 4, 5]), isFalse);
      }
      final quota = p.rules.last;
      expect(quota.allows(p.solution), isTrue);
      final over = [...p.solution]..[0] = p.solution.first == 1 ? 2 : 1;
      expect(quota.allows(over), isFalse);
    },
  );
}
