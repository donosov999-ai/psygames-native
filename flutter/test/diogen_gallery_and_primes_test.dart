import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counter/shooting_gallery.dart';
import 'package:psygames_flutter/games/math_slider/prime_combinations.dart';

void main() {
  test(
    'gallery distinguishes best attainable distance from a valid shot set',
    () {
      final tutorial = ShootingGallery.stages[0];
      expect(tutorial.solves({1, 7, 10, 12}), isTrue);
      expect(tutorial.solves({0, 5, 10, 15}), isFalse);
      expect(tutorial.solves({1, 7, 10}), isFalse);

      final parity = ShootingGallery.stages[1];
      expect(parity.bestDistance, 1);
      expect(parity.solves({4, 6, 12, 18, 20}), isTrue);
      expect(parity.solves({0, 6, 12, 18, 24}), isFalse);

      final full = ShootingGallery.stages[2];
      expect(full.target, 350);
      expect(full.solves({0, 8, 16, 25, 34, 38, 47}), isTrue);
    },
  );

  test('matching total cannot bypass row and column uniqueness', () {
    final board = ShootingGallery(2, 9, [3, 6, 6, 6]);
    expect(board.total({0, 1}), 9);
    expect(board.total({0, 2}), 9);
    expect(board.solves({0, 1}), isFalse);
    expect(board.solves({0, 2}), isFalse);
    expect(board.solves({0, 3}), isTrue);
    expect(board.solves({0, 4}), isFalse);
  });

  test('four inputs can attain the 12-result upper bound', () {
    expect(PrimeCombinations.generate([25, 115, 121, 133]), [
      7,
      13,
      19,
      31,
      37,
      43,
      103,
      127,
      139,
      211,
      223,
      229,
    ]);
    expect(PrimeCombinations.generate([133, 25, 121, 115]).length, 12);
  });

  test(
    'repeated results, composites and negatives do not increase the score',
    () {
      expect(PrimeCombinations.generate([2, 2, 2, 2]), [2]);
      expect(PrimeCombinations.generate([8, 8, 8, 8]), isEmpty);
      expect(PrimeCombinations.generate([-5, -5, -5, -5]), isEmpty);
      expect(PrimeCombinations.generate([2, 3, 4]), isEmpty);
    },
  );
}
