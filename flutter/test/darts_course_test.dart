import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/darts/deals.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void main() {
  test('ten boards require the exact points and number of different hits', () {
    expect(dartsCourse, hasLength(10));
    for (final puzzle in dartsCourse) {
      final marks = [...puzzle.solution];
      expect(puzzle.won(marks), isTrue);
      expect(puzzle.countSolutions(puzzle.givens), 1);
      final good = marks.indexOf(1);
      final other = marks.indexOf(0);
      expect(puzzle.canToggle(marks, good), isTrue);
      expect(puzzle.canToggle(marks, other), isFalse);
      marks[good] = unentered;
      expect(puzzle.won(marks), isFalse);
      marks[other] = 1;
      expect(puzzle.hits(marks), puzzle.throws);
      expect(puzzle.won(marks), isFalse);
    }
  });

  test('darts has an independent native entrance', () {
    expect(HybridApp.native['/games/darts'], isNotNull);
  });
}
