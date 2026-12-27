import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/number_triplets/model.dart';

int _countSolutions(NumberTriplets board) {
  final size = board.size;
  final rows = List.filled(size, 0);
  final columns = List.filled(size, 0);
  final rowSums = List.filled(size, 0);
  final columnSums = List.filled(size, 0);
  final pieces = <List<int>>[];
  final targetCells = board.rows.fold(0, (n, clue) => n + clue.occupied);
  final candidates = <List<int>>[
    for (var a = 0; a < size * size; a++)
      for (var z = 0; z < size * size; z++) ?board.triple(a, z),
  ];
  void update(List<int> piece, int delta) {
    for (final (index, cell) in piece.indexed) {
      rows[cell ~/ size] += delta;
      columns[cell % size] += delta;
      rowSums[cell ~/ size] += (index + 1) * delta;
      columnSums[cell % size] += (index + 1) * delta;
    }
  }

  bool fitsClues() {
    for (var i = 0; i < size; i++) {
      if (rows[i] > board.rows[i].occupied ||
          columns[i] > board.columns[i].occupied ||
          rowSums[i] > board.rows[i].sum ||
          columnSums[i] > board.columns[i].sum) {
        return false;
      }
    }
    return true;
  }

  int search(int start) {
    if (pieces.length * 3 == targetCells) return board.solves(pieces) ? 1 : 0;
    var count = 0;
    for (var i = start; i < candidates.length; i++) {
      final piece = candidates[i];
      if (!board.fits(pieces, piece)) continue;
      update(piece, 1);
      if (fitsClues()) {
        pieces.add(piece);
        count += search(i + 1);
        pieces.removeLast();
      }
      update(piece, -1);
      if (count > 1) return count;
    }
    return count;
  }

  return search(0);
}

void main() {
  test('each ranked board has exactly one directional solution', () {
    for (final (index, board) in NumberTriplets.boards.indexed) {
      expect(_countSolutions(board), 1, reason: 'level ${index + 1}');
    }
  });

  test('both original directional triplets boards solve', () {
    expect(
      NumberTriplets.boards[0].solves([
        [0, 1, 2],
        [17, 18, 19],
        [20, 15, 10],
      ]),
      isTrue,
    );
    expect(
      NumberTriplets.boards[1].solves([
        [33, 40, 47],
        [16, 15, 14],
        [31, 38, 45],
        [5, 12, 19],
        [28, 35, 42],
      ]),
      isTrue,
    );
  });

  test('correct occupancy without correct sums is insufficient', () {
    final board = NumberTriplets.boards[0];
    expect(
      board.solves([
        [2, 1, 0],
        [17, 18, 19],
        [20, 15, 10],
      ]),
      isFalse,
    );
    expect(
      board.solves([
        [0, 1, 2],
        [17, 18, 19],
      ]),
      isFalse,
    );
  });

  test('gaps, bends and diagonal contacts are rejected', () {
    final board = NumberTriplets.boards[0];
    expect(board.fits([], [0, 1, 7]), isFalse);
    expect(board.fits([], [0, 0, 2]), isFalse);
    expect(
      board.fits(
        [
          [0, 1, 2],
        ],
        [8, 13, 18],
      ),
      isFalse,
    );
    expect(
      board.fits(
        [
          [0, 1, 2],
        ],
        [9, 14, 19],
      ),
      isTrue,
    );
  });
}
