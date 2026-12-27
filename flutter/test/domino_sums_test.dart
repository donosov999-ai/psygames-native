import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/domino_sums/model.dart';

void main() {
  const solutions = [
    [
      (0, 1, 0, 1),
      (2, 3, 0, 0),
      (4, 8, 0, 0),
      (7, 11, 1, 1),
      (12, 13, 1, 1),
      (14, 15, 0, 1),
    ],
    [
      (0, 1, 1, 2),
      (2, 3, 1, 1),
      (4, 5, 0, 0),
      (6, 7, 2, 2),
      (8, 16, 2, 2),
      (11, 12, 1, 2),
      (15, 23, 0, 2),
      (19, 20, 0, 1),
      (24, 25, 0, 2),
      (26, 27, 0, 0),
      (28, 29, 1, 1),
      (30, 31, 0, 1),
    ],
  ];

  test('both boards use the full doubled set and satisfy every clue', () {
    final levels = DominoSums.levels();
    for (final (i, board) in levels.indexed) {
      for (final (a, b, x, y) in solutions[i]) {
        expect(board.place(a, b, (first: x, second: y)), isTrue);
      }
      for (final clue in board.clues.keys) {
        expect(board.whiteNeighbors(clue), hasLength(2));
      }
      expect(board.solved, isTrue);
      final (a, b, x, y) = solutions[i].first;
      board.remove(b);
      expect(board.partnerAt(a), isNull);
      expect(board.remaining[(first: x, second: y)], 1);
      expect(board.solved, isFalse);
    }
  });

  test('each pip pair has two copies and a third placement is rejected', () {
    final board = DominoSums.levels().first;
    const doubleOne = (first: 1, second: 1);
    expect(board.place(7, 11, doubleOne), isTrue);
    expect(board.place(12, 13, doubleOne), isTrue);
    expect(board.place(2, 3, doubleOne), isFalse);
  });

  test('only two orthogonal pips count, never a diagonal', () {
    final board = DominoSums.levels().first;
    expect(board.place(0, 1, (first: 0, second: 1), reverse: false), isTrue);
    expect(board.place(4, 8, (first: 0, second: 0)), isTrue);
    expect(board.place(2, 3, (first: 1, second: 1)), isTrue);
    // Around clue 5, cells 1 and 4 sum to 1; cell 2 is a diagonal with a pip.
    expect(board.whiteNeighbors(5), unorderedEquals([1, 4]));
    expect(board.clueCorrect(5), isTrue);
  });

  test('occupied, clue, diagonal and row-wrap cells cannot accept a tile', () {
    final board = DominoSums.levels().first;
    const tile = (first: 0, second: 1);
    expect(board.place(4, 5, tile), isFalse);
    expect(board.place(1, 4, tile), isFalse);
    expect(board.place(3, 4, tile), isFalse);
    expect(board.place(3, 7, tile, reverse: true), isTrue);
    expect(board.pipAt(3), 1);
    expect(board.pipAt(7), 0);
    expect(board.place(2, 3, tile), isFalse);
  });

  test(
    'covering the board with the right tiles still requires clue agreement',
    () {
      final board = DominoSums.levels().first;
      for (final (a, b, x, y) in solutions.first) {
        expect(
          board.place(a, b, (first: x, second: y), reverse: a == 0),
          isTrue,
        );
      }
      expect(board.clueCorrect(5), isFalse);
      expect(board.solved, isFalse);
    },
  );
}
