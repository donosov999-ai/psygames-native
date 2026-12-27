import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/mine_variants/model.dart';

void main() {
  test('magic mines accepts a solved square and rejects broken rows', () {
    final board = MagicMines();
    for (var row = 0; row < MagicMines.side; row++) {
      for (var column = 0; column < MagicMines.side; column++) {
        if (column != row) {
          board.place(
            row * MagicMines.side + column,
            (column - row) % MagicMines.side - 1,
          );
        }
      }
    }
    expect(board.solved, isTrue);
    board.place(1, -1);
    expect(board.solved, isFalse);
  });

  test('neighbor counting includes diagonals and rejects repeated numbers', () {
    expect(mineNeighbors(4, 0), unorderedEquals([1, 4, 5]));
    final cells = List<int>.filled(16, -1);
    cells[0] = 1;
    cells[5] = 1;
    expect(NumberNeighbors.valid(cells), isTrue);
    cells[1] = 2;
    cells[0] = 2;
    cells[5] = 2;
    expect(NumberNeighbors.valid(cells), isFalse);
  });

  test('14 is an independently bounded maximum on the 4×4 board', () {
    const size = 4;
    const length = 16;
    List<int> degrees(int hole) {
      final cells = List<int>.filled(length, -1);
      for (var cell = 0; cell < length; cell++) {
        if (cell == hole) continue;
        final (r, c) = (cell ~/ size, cell % size);
        final rows = r == 0 || r == size - 1 ? 2 : 3;
        final cols = c == 0 || c == size - 1 ? 2 : 3;
        final touchesHole =
            hole >= 0 &&
            (r - hole ~/ size).abs() <= 1 &&
            (c - hole % size).abs() <= 1;
        cells[cell] = rows * cols - 1 - (touchesHole ? 1 : 0);
      }
      return cells;
    }

    for (var hole = -1; hole < length; hole++) {
      final numbers = degrees(hole);
      final axes = [
        for (var i = 0; i < size; i++) ...[
          [for (var j = 0; j < size; j++) numbers[i * size + j]],
          [for (var j = 0; j < size; j++) numbers[j * size + i]],
        ],
      ];
      expect(
        axes.any((line) {
          final occupied = line.where((value) => value >= 0).toList();
          return occupied.length != occupied.toSet().length;
        }),
        isTrue,
        reason: 'hole $hole forces a repeat with 15 or 16 cells',
      );
      expect(NumberNeighbors.valid(numbers), isFalse);
    }

    final board = NumberNeighbors();
    const optimum = [-1, 4, 5, 3, 4, 7, 8, 5, 5, 8, 7, 4, 3, 5, 4, -1];
    expect(NumberNeighbors.goal, 14);
    board.cells.setAll(0, optimum);
    expect(board.solved, isTrue);
    board.cells[1] = 5;
    expect(board.count, 14);
    expect(
      board.solved,
      isFalse,
      reason: 'maximum occupancy with a false count',
    );
  });

  test('a feasible board below the maximum is still unsolved', () {
    final board = NumberNeighbors();
    board.cells[0] = 1;
    board.cells[5] = 1;
    expect(NumberNeighbors.valid(board.cells), isTrue);
    expect(board.solved, isFalse);
  });
}
