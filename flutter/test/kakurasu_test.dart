import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/games/kakurasu/deals.dart';
import 'package:psygames_flutter/games/kakurasu/model.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void main() {
  test('row uses column weight and column uses row weight', () {
    final puzzle = Kakurasu(rowTargets: [0, 3, 0], columnTargets: [0, 0, 2]);
    expect(puzzle.wins({5}), isTrue);
    expect(puzzle.wins({7}), isFalse);
    expect(puzzle.wins({5, 0}), isFalse);
    expect(puzzle.wins({5, 9}), isFalse);
  });

  test(
    'ten authored deals have one completion and unshaded cells stay blank',
    () {
      expect(kakurasuCourse.length, 10);
      for (final puzzle in kakurasuCourse) {
        expect(puzzle.countSolutions(puzzle.givens), 1);
        final shades = [
          for (final value in puzzle.solution) value == 1 ? 1 : unentered,
        ];
        expect(puzzle.won(shades), isTrue);
        expect(
          puzzle.won([...shades]..[shades.indexOf(1)] = unentered),
          isFalse,
        );
      }
    },
  );

  test('native route resolves with level and trail parameters', () {
    expect(
      HybridApp.routeOf('/games/kakurasu?lvl=2&ladderGame=counting'),
      '/games/kakurasu',
    );
  });
}
