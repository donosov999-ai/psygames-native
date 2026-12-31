import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/logical_fleet/deals.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

const firstShapeSolution = {
  (row: 0, column: 0): 1,
  (row: 1, column: 3): 1,
  (row: 2, column: 1): 1,
  (row: 2, column: 2): 1,
  (row: 2, column: 3): 1,
};

const firstShapeWrongFleet = {
  (row: 0, column: 3): 1,
  (row: 1, column: 0): 1,
  (row: 2, column: 1): 1,
  (row: 2, column: 2): 1,
  (row: 2, column: 3): 1,
};

void main() {
  test('shape identity permits rotations and rejects a mirror', () {
    const shape = {
      (row: 1, column: 0),
      (row: 1, column: 1),
      (row: 1, column: 2),
      (row: 2, column: 0),
    };
    final puzzle = FleetPuzzle(
      mode: FleetMode.shapes,
      side: 5,
      authored: [FleetShip(1, shape), FleetShip.line(1, 0, 4, 1)],
    );
    final rotated = {
      for (final cell in shape) (row: cell.column + 1, column: 5 - cell.row),
    };
    expect(fleetHullShape(rotated), fleetHullShape(shape));

    const mirror = {
      (row: 0, column: 0),
      (row: 1, column: 0),
      (row: 1, column: 1),
      (row: 1, column: 2),
    };
    final reflected = {
      for (final cell in mirror) cell: 1,
      (row: 2, column: 4): 1,
    };
    expect(fleetHullShape(mirror), isNot(fleetHullShape(shape)));
    expect(puzzle.edgeTotalsMatch(reflected), isTrue);
    expect(puzzle.solved(reflected), isFalse);
    expect(
      puzzle.solved({
        for (final cell in shape) cell: 1,
        (row: 0, column: 4): 1,
      }),
      isTrue,
    );
  });

  test('a diagonal contact fails with identical edge totals and hulls', () {
    const hull = {
      (row: 2, column: 0),
      (row: 2, column: 1),
      (row: 2, column: 2),
      (row: 3, column: 2),
    };
    final puzzle = FleetPuzzle(
      mode: FleetMode.shapes,
      side: 5,
      authored: [
        FleetShip(1, hull),
        FleetShip.line(1, 0, 3, 1),
        FleetShip.line(1, 4, 0, 1),
      ],
    );
    final touching = {
      for (final cell in hull) cell: 1,
      (row: 0, column: 0): 1,
      (row: 4, column: 3): 1,
    };
    expect(puzzle.edgeTotalsMatch(touching), isTrue);
    expect(puzzle.solved(touching), isFalse);
    expect(
      puzzle.solved({
        for (final cell in hull) cell: 1,
        (row: 0, column: 3): 1,
        (row: 4, column: 0): 1,
      }),
      isTrue,
    );
  });

  test('the production boards each have exactly one winning placement', () {
    final deals = fleetDeals(FleetMode.shapes);
    expect(deals, hasLength(10));
    for (final (index, puzzle) in deals.indexed) {
      expect(_solutionCount(puzzle), 1, reason: 'level ${index + 1}');
    }
    final first = deals.first;
    expect(first.edgeTotalsMatch(firstShapeWrongFleet), isTrue);
    expect(first.solved(firstShapeWrongFleet), isFalse);
    expect(first.solved(firstShapeSolution), isTrue);
    expect(
      first.solved({...firstShapeSolution}..remove((row: 0, column: 0))),
      isFalse,
    );
    expect(HybridApp.routeOf('$fleetShapesRoute&lvl=10'), fleetShapesRoute);
    expect(HybridApp.native[fleetShapesRoute], isNotNull);
  });
}

int _solutionCount(FleetPuzzle puzzle) {
  final remaining = [
    for (var col = 0; col < puzzle.side; col++)
      puzzle.clue(col, column: true).single,
  ];
  final rowMasks = [
    for (var row = 0; row < puzzle.side; row++)
      [
        for (var mask = 0; mask < 1 << puzzle.side; mask++)
          if (_columns(mask, puzzle.side).length ==
              puzzle.clue(row, column: false).single)
            mask,
      ],
  ];
  final placement = <FleetCell, int>{};
  int visit(int row) {
    if (row == puzzle.side) return puzzle.solved(placement) ? 1 : 0;
    var count = 0;
    for (final mask in rowMasks[row]) {
      final columns = _columns(mask, puzzle.side);
      if (columns.any((col) => remaining[col] == 0)) continue;
      for (final col in columns) {
        remaining[col]--;
        placement[(row: row, column: col)] = 1;
      }
      count += visit(row + 1);
      for (final col in columns) {
        remaining[col]++;
        placement.remove((row: row, column: col));
      }
    }
    return count;
  }

  return visit(0);
}

List<int> _columns(int mask, int side) => [
  for (var col = 0; col < side; col++)
    if (mask & (1 << col) != 0) col,
];
