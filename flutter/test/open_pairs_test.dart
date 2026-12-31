import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/open_pairs/deals.dart';
import 'package:psygames_flutter/games/open_pairs/model.dart';
import 'package:psygames_flutter/games/open_pairs/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void main() {
  test('the same shape reflected or rotated is an incorrect pair', () {
    final puzzle = OpenPairsPuzzle(
      side: 2,
      pictures: [
        '1020',
        '2100',
        '0102',
        '1020',
        '1000',
        '1000',
        '2021',
        '2021',
      ],
    );
    expect(puzzle.matches(0, 3), isTrue);
    expect(puzzle.matches(0, 1), isFalse);
    expect(puzzle.matches(0, 2), isFalse);
    expect(puzzle.matches(0, 0), isFalse);
    expect(puzzle.validFound({0, 1}), isFalse);
    expect(puzzle.solved({0, 3, 4, 5, 6, 7}), isTrue);
  });

  test('each level has precisely three separate match pairs', () {
    expect(openPairsCourse, hasLength(10));
    for (final puzzle in openPairsCourse) {
      final found = <int>{};
      for (var left = 0; left < puzzle.pictures.length; left++) {
        for (var right = left + 1; right < puzzle.pictures.length; right++) {
          if (puzzle.matches(left, right)) {
            expect(found.add(left), isTrue);
            expect(found.add(right), isTrue);
          }
        }
      }
      expect(puzzle.solved(found), isTrue);
      expect(puzzle.solved({...found}..remove(found.first)), isFalse);
    }
    expect(HybridApp.native[openPairsRoute], isNotNull);
  });
}
