import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/word_crossword/x_crossword.dart';

void main() {
  for (final entry in xCrosswordBanks.entries) {
    test('X-Crossword ${entry.key} has one solution with explicit shading', () {
      for (final wordBoard in entry.value) {
        final board = wordBoard as XCrosswordBoard;
        final solutions = board.solutions().take(2).toList();
        expect(solutions, hasLength(1), reason: board.words.join(', '));
        final answer = solutions.single;
        final black = board.blanks(answer);
        expect(board.acceptsShading(answer, black), isTrue);
        expect(
          board.acceptsShading(answer, {...black}..remove(black.first)),
          isFalse,
        );
        expect(
          board.acceptsShading(
            answer,
            {...black}
              ..remove(black.first)
              ..add(answer.keys.first),
          ),
          isFalse,
        );
      }
    });
  }

  test('X counts run by rows and columns rather than total X count', () {
    final board = xCrosswordBanks['en']!.first as XCrosswordBoard;
    final answer = board.solutions().single;
    final badRows = XCrosswordBoard(
      height: board.height,
      width: board.width,
      words: board.words,
      givens: board.givens,
      targetLetter: board.targetLetter,
      rows: board.rows.reversed.toList(),
      columns: board.columns,
      shadeCount: board.shadeCount,
    );
    expect(badRows.accepts(answer), isFalse);
  });
}
