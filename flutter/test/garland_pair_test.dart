import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/garland.dart';
import 'package:psygames_flutter/games/pentomino/garland_course.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';

int _count(PlacementBoard board, int index, int cap) {
  if (index == board.puzzle.pieces.length) return board.solved ? 1 : 0;
  final seen = <String>{};
  var count = 0;
  for (final anchor in board.puzzle.cells) {
    for (var turn = 0; turn < 4; turn++) {
      for (final mirror in [false, true]) {
        final next = board.place(index, anchor, turns: turn, mirror: mirror);
        if (next == null) continue;
        final coordinates =
            next.placed[index]!
                .map((cell) => cell.y * board.puzzle.width + cell.x)
                .toList()
              ..sort();
        if (!seen.add(coordinates.join(','))) continue;
        count += _count(next, index + 1, cap - count);
        if (count >= cap) return count;
      }
    }
  }
  return count;
}

void main() {
  for (final (index, level) in garlandCourse.indexed) {
    test(
      'Pair ${index + 1} needs exactly one garland on the ambiguous side',
      () {
        final other = GarlandSide.values.firstWhere(
          (side) => side != level.needsGarland,
        );
        expect(_count(PlacementBoard(level.puzzle(other)), 0, 2), 1);
        expect(
          _count(PlacementBoard(level.puzzle(level.needsGarland)), 0, 2),
          2,
        );
        expect(
          level.extraClues(level.printed.keys.first - level.garland.keys.first),
          isNull,
        );
        var winners = 0;
        for (final anchor in level.puzzle(other).cells) {
          final extra = level.extraClues(anchor);
          if (extra == null) continue;
          final board = PlacementBoard(
            level.puzzle(level.needsGarland, extra: extra),
          );
          final count = _count(board, 0, 2);
          if (count != 0) expect(anchor, level.exampleAnchor);
          winners += count;
        }
        expect(winners, 1);
      },
    );
  }
}
