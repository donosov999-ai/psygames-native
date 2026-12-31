import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/word_crossword/kropki_bank.dart';
import 'package:psygames_flutter/games/word_crossword/model.dart';

void main() {
  for (final entry in kropkiCrosswordBanks.entries) {
    test('WW-162 ${entry.key} levels have exactly one solution', () {
      for (final (index, board) in entry.value.indexed) {
        final results = board.solutions().take(2).toList();
        expect(results, hasLength(1), reason: '${index + 1}: ${board.words}');
        expect(board.accepts(results.single), isTrue);
      }
    });
  }

  test('Kropki checks every dot and ignores unmarked eligible splits', () {
    const cells = {
      (row: 0, column: 0): 'R',
      (row: 0, column: 1): 'A',
      (row: 0, column: 2): 'B',
      (row: 0, column: 3): 'B',
      (row: 0, column: 4): 'I',
      (row: 0, column: 5): 'T',
    };
    WordCrosswordBoard board(Set<KropkiCrosswordDot> dots) =>
        WordCrosswordBoard(height: 2, width: 6, words: ['RABBIT'], dots: dots);
    const before = (row: 0, column: 1);
    expect(
      board({(before: before, down: false, dark: true)}).accepts(cells),
      isTrue,
    );
    expect(
      board({(before: before, down: false, dark: false)}).accepts(cells),
      isFalse,
    );
    expect(
      board({(before: before, down: true, dark: true)}).accepts(cells),
      isFalse,
    );
    expect(board({}).accepts(cells), isTrue);
  });
}
