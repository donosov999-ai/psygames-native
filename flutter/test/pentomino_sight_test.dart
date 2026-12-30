import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/placement_variants.dart';
import 'package:psygames_flutter/games/pentomino/sight_packing.dart';

void main() {
  final sight = SightPuzzle(5, 4, {const Cell(2, 2): 4});

  test('sight counts its origin once and stops at the first occupied cell', () {
    expect(sight.visibleFrom(const Cell(2, 2), {}), 8);
    expect(
      sight.visibleFrom(const Cell(2, 2), {
        const Cell(2, 1),
        const Cell(3, 2),
        const Cell(0, 2),
      }),
      3,
    );
  });

  test('a clue stays white and different pieces cannot meet at a corner', () {
    expect(
      sight.accepts({
        0: {const Cell(2, 2)},
      }),
      isFalse,
    );
    expect(
      sight.accepts({
        0: {const Cell(0, 0)},
        1: {const Cell(1, 1)},
      }),
      isFalse,
    );
    expect(
      sight.accepts({
        0: {const Cell(0, 0)},
        1: {const Cell(2, 1)},
      }),
      isTrue,
    );
    expect(
      sight.accepts({
        0: {const Cell(0, 0)},
        1: {const Cell(2, 1)},
      }, complete: true),
      isFalse,
    );
  });

  test('each sight inventory is made of distinct free polyominoes', () {
    for (final mode in [
      PlacementVariant.tetrasight,
      PlacementVariant.pentasight,
    ]) {
      for (final level in mode.levels) {
        final signatures = <String>{};
        final expectedSize = mode == PlacementVariant.tetrasight ? 4 : 5;
        for (final piece in level.puzzle.pieces) {
          expect(piece.toSet().length, expectedSize);
          final poses = [
            for (var turns = 0; turns < 4; turns++)
              for (final mirror in [false, true])
                (orient(
                  piece,
                  turns: turns,
                  mirror: mirror,
                ).map((cell) => '${cell.x},${cell.y}').toList()..sort()).join(
                  ';',
                ),
          ]..sort();
          expect(signatures.add(poses.first), isTrue);
        }
      }
    }
  });
}
