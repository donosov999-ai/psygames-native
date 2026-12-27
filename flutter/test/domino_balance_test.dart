import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/domino_balance/model.dart';

void main() {
  test('top domino hides pips and balances every visible line in one move', () {
    for (final transpose in [false, true]) {
      final board = DominoBalance(transpose: transpose);
      expect(board.solved, isFalse);
      expect(board.relocate(5, transpose ? 8 : 2, vertical: transpose), isTrue);
      expect(board.lineTotals.toSet(), {transpose ? 4 : 2});
      expect(board.solved, isTrue);
      expect(board.relocate(4, 0, vertical: false), isFalse);
      board.reset();
      expect(board.solved, isFalse);
    }
  });

  test(
    'equal total pips cannot substitute for equality of all eight lines',
    () {
      final board = DominoBalance();
      expect(board.relocate(5, 4, vertical: true), isTrue);
      expect(board.lineTotals.length, 8);
      expect(board.lineTotals.toSet().length, greaterThan(1));
      expect(board.solved, isFalse);
      expect(
        board.relocate(4, 2, vertical: true),
        isFalse,
        reason: 'an attempted second distinct tile is illegal',
      );
    },
  );

  test('a move may not cross a board edge', () {
    final board = DominoBalance();
    expect(board.relocate(0, 3, vertical: false), isFalse);
    expect(board.relocate(1, 12, vertical: true), isFalse);
    expect(board.moved, isNull);
  });
}
