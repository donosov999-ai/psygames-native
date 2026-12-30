import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/placement_variants.dart';
import 'package:psygames_flutter/games/pentomino/shape_filler.dart';

void main() {
  const whiteSpace = Cell(1, 1);
  final ring = {
    const Cell(0, 1),
    const Cell(1, 0),
    const Cell(1, 2),
    const Cell(2, 1),
  };

  test('marked cells must be cut off orthogonally with no extra holes', () {
    expect(enclosesExactly(3, 3, ring, {whiteSpace}), isTrue);
    expect(enclosesExactly(3, 3, ring, {}), isFalse);
    expect(
      enclosesExactly(3, 3, {...ring}..remove(const Cell(0, 1)), {whiteSpace}),
      isFalse,
    );
  });

  test('Shape Filler rejects the reflected form of a piece', () {
    final level = PlacementVariant.shapeFiller.levels[1];
    final board = PlacementBoard(level.puzzle);
    final move = level.solution.first;
    expect(board.place(0, move.cell, turns: move.turns, mirror: true), isNull);
    expect(board.place(0, move.cell, turns: move.turns), isNotNull);
  });
}
