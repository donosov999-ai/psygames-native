import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/domino_square/deals.dart';
import 'package:psygames_flutter/games/domino_square/model.dart';

const opening = <SquarePlacement>[
  (first: 5, second: 6, firstPip: 2, secondPip: 1),
  (first: 7, second: 11, firstPip: 4, secondPip: 2),
  (first: 4, second: 8, firstPip: 3, secondPip: 4),
  (first: 14, second: 15, firstPip: 2, secondPip: 3),
];

void main() {
  test('each given is immutable and spends exactly one distinct domino', () {
    expect(dominoSquareCourse, hasLength(10));
    for (final deal in dominoSquareCourse) {
      final board = deal.start();
      final side = deal.side;
      expect(board.remaining, hasLength(side * (side - 1) ~/ 2));
      expect(
        board.remaining.values.where((count) => count == 0),
        hasLength(deal.givens.length),
      );
      for (final entry in deal.singletons.entries) {
        expect(board.locked(entry.key), isTrue);
        expect(board.pipAt(entry.key), entry.value);
        board.remove(entry.key);
        expect(board.pipAt(entry.key), entry.value);
      }
      for (final p in deal.givens) {
        expect(board.partnerAt(p.first), p.second);
        board.remove(p.first);
        board.remove(p.second);
        expect(board.partnerAt(p.first), p.second);
      }
      expect(board.solved, isFalse);
    }
  });

  test('a full supply still loses with a repeated digit', () {
    final board = dominoSquareCourse.first.start();
    final p = opening.first;
    expect(
      board.placeOriented((
        first: p.first,
        second: 15,
        firstPip: p.firstPip,
        secondPip: p.secondPip,
      )),
      isFalse,
    );
    expect(
      board.placeOriented((
        first: p.first,
        second: p.second,
        firstPip: p.secondPip,
        secondPip: p.firstPip,
      )),
      isTrue,
    );
    for (final piece in opening.skip(1)) {
      expect(board.placeOriented(piece), isTrue);
    }
    expect(board.stockPlaced, isTrue);
    expect(board.lineHasRepeat(1, vertical: true), isTrue);
    expect(board.solved, isFalse);
    board.remove(p.first);
    expect(board.partnerAt(p.first), isNull);
    expect(board.placeOriented(p), isTrue);
    expect(board.solved, isTrue);
  });
}
