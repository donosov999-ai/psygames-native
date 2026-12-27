import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pattern/increasing_walk.dart';

void main() {
  test('2×2 permits revisits and reaches the proven maximum of 11 pairs', () {
    final round = IncreasingWalk(2, 11);
    for (var i = 0; i < 4; i++) {
      round.setDigit(i, i);
    }
    for (final cell in [
      0,
      0,
      0,
      1,
      1,
      0,
      1,
      1,
      1,
      3,
      2,
      0,
      2,
      2,
      2,
      3,
      3,
      1,
      3,
      2,
      3,
      3,
    ]) {
      expect(round.step(cell), isTrue);
    }
    expect(round.numbers, [0, 1, 10, 11, 13, 20, 22, 23, 31, 32, 33]);
    expect(round.solved, isTrue);
    round.undo();
    expect(round.solved, isFalse);
  });

  test('3×3 original labeling attains the proven 32-pair bound', () {
    final round = IncreasingWalk(3, 32);
    for (final (index, digit) in [3, 4, 5, 2, 0, 6, 1, 7, 8].indexed) {
      round.setDigit(index, digit);
    }
    for (final cell in [
      4,
      4,
      4,
      3,
      4,
      1,
      4,
      5,
      4,
      7,
      6,
      6,
      6,
      3,
      3,
      4,
      3,
      6,
      3,
      3,
      3,
      0,
      0,
      3,
      0,
      0,
      0,
      1,
      1,
      4,
      1,
      0,
      1,
      1,
      1,
      2,
      2,
      1,
      2,
      2,
      2,
      5,
      5,
      4,
      5,
      2,
      5,
      5,
      5,
      8,
      7,
      4,
      7,
      6,
      7,
      7,
      7,
      8,
      8,
      5,
      8,
      7,
      8,
      8,
    ]) {
      expect(round.step(cell), isTrue);
    }
    expect(round.solved, isTrue);
  });

  test('rejects diagonal steps, equal pairs and descending pairs', () {
    final round = IncreasingWalk(2, 11);
    expect(round.step(0), isFalse);
    for (var i = 0; i < 4; i++) {
      round.setDigit(i, i);
    }
    expect(round.step(3), isTrue);
    expect(round.step(0), isFalse);
    expect(round.step(3), isTrue);
    expect(round.step(3), isTrue);
    expect(round.step(3), isFalse);
    expect(round.step(2), isFalse);
    expect(round.path, [3, 3, 3]);
    round.setDigit(0, 9);
    expect(round.path, isEmpty);
  });
}
