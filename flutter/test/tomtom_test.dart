import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/tomtom/deals.dart';
import 'package:psygames_flutter/games/tomtom/model.dart';

void main() {
  test('arithmetic uses every digit, and division and subtraction start at the maximum', () {
    expect(TomTomOperation.divide.matches([2, 2, 4], 1), isTrue);
    expect(TomTomOperation.divide.matches([2, 3, 4], 1), isFalse);
    expect(TomTomOperation.subtract.matches([1, 2, 4], 1), isTrue);
    expect(TomTomOperation.subtract.matches([1, 2, 4], 2), isFalse);
    const hidden = TomTomCage([0, 1, 2], 1);
    expect(hidden.accepts([2, 2, 4]), isTrue);
    expect(hidden.accepts([2, 3, 4]), isFalse);
  });

  test('all ten authored boards have exactly one winning placement', () {
    expect(tomTomCourse, hasLength(10));
    for (final (index, puzzle) in tomTomCourse.indexed) {
      expect(puzzle.won(puzzle.solution), isTrue, reason: 'level ${index + 1}');
      expect(
        puzzle.countSolutions(puzzle.givens),
        1,
        reason: 'level ${index + 1}',
      );
    }
  });
}
