import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/math_slider/equal_expression_strips.dart';
import 'package:psygames_flutter/games/math_slider/optic_glasses.dart';

void main() {
  test('both expression boards attain floor(cells / 3) strips', () {
    expect(
      EqualExpressionStrips.boards[0].solves(
        [
          [0, 1, 2],
          [3, 4, 5],
          [6, 7, 8],
        ],
        {1: '+', 4: '-', 7: '*'},
      ),
      isTrue,
    );
    expect(
      EqualExpressionStrips.boards[1].solves(
        [
          [0, 1, 2],
          [3, 8, 13],
          [4, 9, 14],
          [5, 6, 7],
          [10, 15, 20],
          [11, 16, 21],
          [17, 18, 19],
          [22, 23, 24],
        ],
        {1: '+', 8: '-', 9: '*', 6: '-', 15: '-', 16: '+', 18: '+', 23: '/'},
      ),
      isTrue,
    );
  });

  test('strip permutations, overlapping bands and different results fail', () {
    const board = EqualExpressionStrips(5, '1020320301000000000000000');
    final two = [
      [0, 1, 2, 3, 4],
      [5, 6, 7, 8, 9],
    ];
    expect(board.commonResult(two, {1: '+', 3: '*', 6: '*', 8: '+'}), isNull);
    expect(
      EqualExpressionStrips.signature('1+2*3'),
      EqualExpressionStrips.signature('3*2+1'),
    );
    expect(
      EqualExpressionStrips.signature('2-3'),
      isNot(EqualExpressionStrips.signature('3-2')),
    );
    expect(
      board.commonResult(
        [
          [0, 1, 2],
          [0, 5, 10],
        ],
        {1: '+', 5: '+'},
      ),
      isNull,
    );
    expect(
      EqualExpressionStrips.boards[0].solves(
        [
          [0, 1, 2],
          [3, 4, 5],
          [6, 7, 8],
        ],
        {1: '+', 4: '-', 7: '+'},
      ),
      isFalse,
    );
    expect(board.band(0, 6), isNull);
  });

  test('both optics boards use each signed prescription and dark pair', () {
    final small = OpticGlasses.boards[0];
    final full = OpticGlasses.boards[1];
    const smallPairs = {
      (0, 3),
      (7, 11),
      (4, 8),
      (1, 2),
      (5, 9),
      (6, 10),
      (13, 14),
      (16, 17),
      (12, 15),
    };
    const fullPairs = {
      (0, 1),
      (2, 6),
      (3, 7),
      (8, 14),
      (20, 26),
      (4, 9),
      (5, 11),
      (10, 16),
      (15, 21),
      (12, 13),
      (17, 22),
      (19, 25),
      (18, 24),
      (23, 29),
      (27, 28),
      (32, 33),
      (34, 35),
      (30, 31),
    };
    expect(small.solves('1-2++3+42-3+-ss4-1'.split(''), smallPairs), isTrue);
    expect(
      full.solves('4-825s-+--3s+121-6754--+-++6+8ss7++3'.split(''), fullPairs),
      isTrue,
    );
    final bad = '1-2++3+42-3+-ss4-1'.split('')..[10] = '4';
    expect(small.solves(bad, smallPairs), isFalse);
    expect(
      small.solves(
        '1-2++3+42-3+-ss4-1'.split(''),
        {...smallPairs}..remove((16, 17)),
      ),
      isFalse,
    );
  });

  test(
    'optics rejects leading signs and consecutive signs even with dark lenses',
    () {
      final board = OpticGlasses.boards[0];
      expect(
        board.rayValue(const OpticRay([0, 1, 2], 0), ['-', '1', '2']),
        isNull,
      );
      expect(
        board.rayValue(const OpticRay([0, 1, 2, 3, 4], 0), [
          '1',
          '+',
          's',
          '-',
          '2',
        ]),
        isNull,
      );
      expect(
        board.rayValue(const OpticRay([0, 1, 2, 3], 3), [
          '1',
          '+',
          's',
          '2',
        ]).toString(),
        '3',
      );
    },
  );
}
