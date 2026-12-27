import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/mine_variants/hex_mine_loop.dart';

Set<HexEdge> contour(Set<HexCell> region) {
  final edges = <HexEdge>{};
  for (final cell in region) {
    for (final edge in HexMineLoop.cellEdges(cell)) {
      if (!edges.remove(edge)) edges.add(edge);
    }
  }
  return edges;
}

void main() {
  test(
    'both original boards solve using one simple loop and balanced mines',
    () {
      const small = {(0, 0), (1, 0)};
      const large = {(-1, 1), (0, -1), (0, 0), (0, 1), (1, 0)};
      final first = HexMineLoop.boards[0];
      final second = HexMineLoop.boards[1];
      expect(first.enclosed(contour(small)), small);
      expect(second.enclosed(contour(large)), large);
      expect(first.solves({(-1, 1), (0, 0)}, contour(small)), isTrue);
      expect(
        second.solves({(-1, 1), (0, -2), (0, 2), (1, 0)}, contour(large)),
        isTrue,
      );
    },
  );

  test('matching mine clues cannot bypass the exact loop-edge clues', () {
    final board = HexMineLoop.boards.first;
    const mines = {(-1, 1), (0, 0)};
    final alternate = contour({(0, 0)});
    expect(board.isSingleLoop(alternate), isTrue);
    expect(board.nearbyMines((0, 1), mines), 2);
    expect(board.nearbyEdges((0, 1), alternate), 1);
    expect(board.enclosed(alternate).intersection(mines).length, 1);
    expect(board.solves(mines, alternate), isFalse);
  });

  test('open, disconnected and unbalanced contours are rejected', () {
    final board = HexMineLoop(2, {});
    final single = contour({(0, 0)});
    expect(board.solves({(0, 0), (1, 0)}, single), isTrue);
    expect(board.solves({(1, 0), (0, 1)}, single), isFalse);
    expect(board.isSingleLoop({...single}..remove(single.first)), isFalse);
    expect(
      board.isSingleLoop({
        ...single,
        ...contour({(2, 0)}),
      }),
      isFalse,
    );
    expect(board.solves({}, single), isFalse);
  });
}
