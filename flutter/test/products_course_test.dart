import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/games/products/deals.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void main() {
  test('Products counts each digit once, with two factors on both axes', () {
    expect(productsCourse.length, 10);
    for (final puzzle in productsCourse) {
      expect(puzzle.countSolutions(puzzle.givens), 1);
      final attempt = [
        for (final value in puzzle.solution)
          if (value == 0) unentered else value,
      ];
      expect(puzzle.won(attempt), isTrue);
      final active = [
        for (final (index, value) in attempt.indexed)
          if (value > 0) index,
      ];
      expect(puzzle.won([...attempt]..[active[0]] = unentered), isFalse);
      expect(
        puzzle.won([...attempt]..[active[1]] = attempt[active[0]]),
        isFalse,
      );
      expect(
        puzzle.won(
          [...attempt]
            ..[active[0]] = attempt[active[1]]
            ..[active[1]] = attempt[active[0]],
        ),
        isFalse,
      );
    }
  });

  test('Products has a dedicated native route in the sum family', () {
    expect(HybridApp.native['/games/products'], isNotNull);
  });
}
