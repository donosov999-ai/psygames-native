import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counter/number_groups.dart';

void main() {
  test('both original honeycombs use six distinct surrounding digits', () {
    final boards = NumberGroups.honeycombs;
    for (final board in boards) {
      expect(board.groups.every((group) => group.cells.length == 6), isTrue);
    }
    expect(boards[0].solves([9, 5, 7, 6, 6, 2, 3, 3, 7, 4, 8]), isTrue);
    expect(
      boards[1].solves([
        2,
        8,
        4,
        8,
        1,
        7,
        5,
        5,
        9,
        6,
        3,
        8,
        8,
        7,
        4,
        4,
        1,
        6,
        5,
      ]),
      isTrue,
    );
  });

  test('original polygons validate shared corners and all target sums', () {
    final boards = NumberGroups.polygons;
    expect(boards[0].solves([2, 5, 3, 7, 6, 7]), isTrue);
    expect(boards[1].solves([7, 3, 2, 4, 5, 8, 3, 6, 9]), isTrue);
    expect(boards[0].solves([2, 6, 3, 7, 5, 7]), isFalse);
    expect(boards[0].solves([2, 5, 3, 7, 6, null]), isFalse);
  });

  test('duplicates and out-of-range numbers do not pass matching sums', () {
    expect(
      const NumberGroup([0, 1, 2, 3, 4, 5], 21).matches([1, 1, 4, 4, 5, 6]),
      isFalse,
    );
    expect(const NumberGroup([0, 1, 2], 15).matches([5, 5, 5]), isFalse);
    expect(const NumberGroup([0, 1, 2], 15).matches([1, 4, 10]), isFalse);
  });
}
