import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/segment_multiplication.dart';

List<List<int>> digits(List<int> values) => [
  for (final value in values)
    [for (final digit in '$value'.split('')) int.parse(digit)],
];

void main() {
  test('all original stages restore every partial product and total', () {
    final puzzles = SegmentMultiplication.puzzles;
    expect(puzzles[0].solves(digits([28, 9, 252, 252])), isTrue);
    expect(puzzles[1].solves(digits([14, 79, 126, 98, 1106])), isTrue);
    expect(
      puzzles[2].solves(digits([260, 151, 260, 1300, 260, 39260])),
      isTrue,
    );
  });

  test('correct multiplication cannot bypass the required segments', () {
    expect(
      SegmentMultiplication.puzzles[0].solves(digits([28, 8, 224, 224])),
      isFalse,
    );
    expect(
      SegmentMultiplication.puzzles[1].solves(digits([14, 79, 98, 126, 1106])),
      isFalse,
    );
  });

  test('matching visible masks and total cannot bypass partial arithmetic', () {
    const loose = SegmentMultiplication([
      [0],
      [0],
      [0],
      [0],
    ]);
    expect(loose.solves(digits([2, 3, 5, 6])), isFalse);
    expect(loose.solves(digits([2, 3, 6, 5])), isFalse);
    expect(loose.solves(digits([2, 3, 6, 6])), isTrue);
  });
}
