import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/dice_poker/deals.dart';
import 'package:psygames_flutter/games/dice_poker/model.dart';

void main() {
  test('the eight exact classes distinguish straights and repeated faces', () {
    expect(DiceHand.of([5, 2, 4, 1, 3]), DiceHand.straight);
    expect(DiceHand.of([6, 5, 4, 3, 2]), DiceHand.straight);
    expect(DiceHand.of([1, 6, 4, 3, 2]), DiceHand.distinct);
    expect(DiceHand.of([5, 5, 5, 5, 5]), DiceHand.five);
    expect(DiceHand.of([5, 5, 6, 5, 5]), DiceHand.four);
    expect(DiceHand.of([5, 6, 5, 6, 5]), DiceHand.fullHouse);
    expect(DiceHand.of([1, 5, 6, 5, 5]), DiceHand.three);
    expect(DiceHand.of([3, 5, 6, 3, 6]), DiceHand.twoPair);
    expect(DiceHand.of([3, 5, 6, 3, 2]), DiceHand.pair);
    expect(DiceHand.straight.index, greaterThan(DiceHand.five.index));
  });

  test(
    'all ten authored grids satisfy independent row, column and diagonal clues',
    () {
      expect(dicePokerCourse, hasLength(10));
      final diagonals = DicePokerPuzzle.lines.skip(10).toList();
      for (final deal in dicePokerCourse) {
        expect(deal.won(deal.solution), isTrue);
        expect(deal.won(deal.givens), isFalse);
        for (final diagonal in diagonals) {
          expect(deal.rules.any((rule) => rule.cells == diagonal), isTrue);
        }
      }
    },
  );

  test('a correct sum cannot substitute for the required strongest hand', () {
    final deal = dicePokerCourse.first;
    final straight = deal.rules.firstWhere(
      (rule) => rule.cells == DicePokerPuzzle.lines.first,
    );
    expect(straight.allows([1, 2, 3, 4, 5]), isTrue);
    expect(straight.allows([3, 3, 3, 3, 3]), isFalse);
    expect(straight.allows([2, 3, 4, 5, 6]), isFalse);
  });
}
