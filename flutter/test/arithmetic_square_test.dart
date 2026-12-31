import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/arithmetic_square/deals.dart';
import 'package:psygames_flutter/games/arithmetic_square/model.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void main() {
  test('square computes in written order with exact intermediate division', () {
    expect(arithmeticSquareTotal([5, 4, 3], '+*'), 27);
    expect(arithmeticSquareTotal([1, 2, 4], '/*'), 2);
    expect(arithmeticSquareTotal([4, 9, 3], '/+'), isNull);
  });

  test('eight author boards solve uniquely using the production rules', () {
    expect(arithmeticSquareCourse.length, 8);
    for (final board in arithmeticSquareCourse) {
      expect(board.countSolutions(board.givens), 1);
      expect(board.won(board.solution), isTrue);
      final duplicate = [...board.solution]..[0] = board.solution[1];
      expect(board.won(duplicate), isFalse);
    }
  });

  test('square has its own native route', () {
    expect(HybridApp.native['/games/arithmetic-square'], isNotNull);
  });
}
