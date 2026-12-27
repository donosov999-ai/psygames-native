import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counter/growth_grid.dart';

void main() {
  const first = [
    8,
    15,
    460,
    2379,
    10,
    7,
    2359,
    468,
    356,
    2489,
    7,
    10,
    2479,
    360,
    18,
    5,
  ];
  const second = [
    4,
    10,
    289,
    3567,
    78,
    2,
    3456,
    190,
    690,
    3578,
    1,
    24,
    1235,
    469,
    70,
    8,
  ];

  test(
    'both authored boards meet all counts and row, column and diagonal sums',
    () {
      expect(GrowthGrid.stages[0].solves(first), isTrue);
      expect(GrowthGrid.stages[1].solves(second), isTrue);
      expect(GrowthGrid.stages[0].solves(second), isFalse);
      expect(GrowthGrid.stages[0].solves([null, ...first.skip(1)]), isFalse);
    },
  );

  test('nonascending digits, duplicate digits and inner zero fail', () {
    for (final invalid in [0, 42, 122, 102, 100, 12340, -13]) {
      expect(GrowthGrid.validNumber(invalid), isFalse, reason: '$invalid');
    }
    for (final valid in [6, 12, 120, 2359, 2390]) {
      expect(GrowthGrid.validNumber(valid), isTrue, reason: '$valid');
    }
  });

  test('matching rows and columns still require matching diagonals', () {
    final firstBoard = GrowthGrid.stages[0];
    final wrongDiagonal = GrowthGrid(
      rowTotals: firstBoard.rowTotals,
      columnTotals: firstBoard.columnTotals,
      diagonalTotals: [27, 9705],
      givens: firstBoard.givens,
    );
    expect(wrongDiagonal.solves(first), isFalse);
  });
}
