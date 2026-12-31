import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/course.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/placement_variants.dart';

int _countSolutions(PlacementBoard board, int index) {
  if (index == board.puzzle.pieces.length) return board.solved ? 1 : 0;
  final seen = <String>{};
  var count = 0;
  for (var y = 0; y < board.puzzle.height; y++) {
    for (var x = 0; x < board.puzzle.width; x++) {
      for (final mirror in [false, true]) {
        for (var turns = 0; turns < 4; turns++) {
          final next = board.place(
            index,
            Cell(x, y),
            turns: turns,
            mirror: mirror,
          );
          if (next == null) continue;
          final signature =
              next.placed[index]!
                  .map((c) => c.y * board.puzzle.width + c.x)
                  .toList()
                ..sort();
          if (!seen.add(signature.join(','))) continue;
          count += _countSolutions(next, index + 1);
          if (count > 1) return count;
        }
      }
    }
  }
  return count;
}

PlacementBoard _replay(PlacementLevel level) {
  var board = PlacementBoard(level.puzzle);
  for (final (i, move) in level.solution.indexed) {
    expect(board.solved, isFalse);
    board = board.place(i, move.cell, turns: move.turns, mirror: move.mirror)!;
  }
  return board;
}

void main() {
  for (final mode in PlacementVariant.values) {
    for (final (i, level) in mode.levels.indexed) {
      test('${mode.slug} ${i + 1} has exactly one geometric solution', () {
        expect(_replay(level).solved, isTrue);
        expect(_countSolutions(PlacementBoard(level.puzzle), 0), 1);
      });
    }
  }
}
