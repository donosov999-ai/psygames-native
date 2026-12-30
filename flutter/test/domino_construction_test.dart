import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/domino_construction/deals.dart';

void main() {
  test('a tile needs exactly its outline and must honor printed halves', () {
    final board = dominoConstructionCourse.first.start();
    expect(board.remaining, hasLength(6));
    expect(board.remaining[(first: 3, second: 3)], 1);
    expect(board.slotPartner(1), 7);
    expect(board.locked(0), isTrue);
    expect(board.adjacent(1, 2), isTrue);
    expect(board.place(1, 2, (first: 2, second: 2)), isFalse);
    expect(board.place(1, 7, (first: 1, second: 2)), isFalse);
    expect(board.remaining[(first: 1, second: 2)], 1);
    expect(board.place(1, 7, (first: 1, second: 2), reverse: true), isTrue);
    expect(board.pipAt(1), 2);
    expect(board.solved, isFalse);
  });

  test('touching unlike numerals defeat an otherwise full correct tiling', () {
    final board = dominoConstructionCourse.first.start();
    for (final (a, b, x, y, flip) in [
      (1, 7, 2, 2, false),
      (2, 3, 1, 2, false),
      (4, 5, 1, 1, false),
      (10, 16, 1, 3, false),
      (12, 13, 2, 3, true),
      (22, 28, 3, 3, false),
    ]) {
      expect(board.place(a, b, (first: x, second: y), reverse: flip), isTrue);
    }
    expect(board.stockPlaced, isTrue);
    expect(board.edgeConflict(2), isTrue);
    expect(board.edgeConflict(3), isTrue);
    expect(board.solved, isFalse);
    board.remove(2);
    expect(board.place(2, 3, (first: 1, second: 2), reverse: true), isTrue);
    expect(board.edgeConflict(2), isFalse);
    expect(board.solved, isTrue);
  });
}
