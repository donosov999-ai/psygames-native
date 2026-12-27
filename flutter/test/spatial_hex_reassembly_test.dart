import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_cuts/hex_reassembly.dart';

List<CutPolygon> horizontalCut(CutPolygon shape, double y) {
  final at = shape.where((p) => (p.dy - y).abs() < 1e-7).toList()
    ..sort((a, b) => a.dx.compareTo(b.dx));
  return cutPolygon(shape, [at[1], at[2]])!;
}

void main() {
  test(
    '130 all ten off-grid cut boards reassemble without overlaps or gaps',
    () {
      for (final (index, board) in hexReassemblyBoards.indexed) {
        final first = horizontalCut(hexCutSource(board), board.top);
        final upper = first.singleWhere(
          (p) => p.any((q) => q.dy < board.top - 1e-7),
        );
        final rest = first.singleWhere((p) => p != upper);
        final second = horizontalCut(rest, board.bottom);
        final middle = second.singleWhere(
          (p) => p.any((q) => q.dy < board.bottom - 1e-7),
        );
        final lower = second.singleWhere((p) => p != middle);
        final fits = [
          upper,
          placeHexPiece(middle, 0, false, Offset(-board.middleShift, 0)),
          placeHexPiece(lower, 0, false, Offset(-board.lowerShift, 0)),
        ];
        expect(fillsRegularHexagon(fits), isTrue, reason: 'board $index');
        expect(fillsRegularHexagon([upper, middle, lower]), isFalse);
        expect(
          fillsRegularHexagon([
            fits[0],
            fits[1],
            placeHexPiece(fits[2], math.pi / 7, false, Offset.zero),
          ]),
          isFalse,
        );
        expect(
          fillsRegularHexagon([
            fits[0],
            fits[1],
            ...horizontalCut(rest, board.bottom),
          ]),
          isFalse,
        );
      }
    },
  );

  test('130 accepts a bent cut with an interior vertex and rejects a segment leaving the source', () {
    const source = [Offset(0, 0), Offset(4, 0), Offset(4, 4), Offset(0, 4)];
    final split = cutPolygon(source, const [
      Offset(1, 0),
      Offset(1.4, 2),
      Offset(3, 4),
    ])!;
    expect(
      split.fold(0.0, (sum, p) => sum + polygonArea(p)),
      closeTo(16, 1e-7),
    );
    expect(split.map((p) => p.length), [5, 5]);
    expect(
      cutPolygon(source, const [Offset(1, 0), Offset(-1, 2), Offset(3, 4)]),
      isNull,
    );
  });
}
