import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/jump_crossword/bank.dart';
import 'package:psygames_flutter/games/jump_crossword/model.dart';

void main() {
  for (final entry in jumpingCrosswordBanks.entries) {
    test('WW-151 ${entry.key} has a unique fill and one set of jumps', () {
      for (final (index, board) in entry.value.indexed) {
        final result = board.solutions().take(2).toList();
        expect(result, hasLength(1), reason: '${entry.key} ${index + 1}');
        final solution = result.single;
        expect(board.accepts(solution), isTrue);
        final gap = solution.entries
            .firstWhere((cell) => cell.value == JumpCrosswordBoard.jump)
            .key;
        final neighbor = board.open.firstWhere(
          (cell) =>
              (cell.row - gap.row).abs() + (cell.column - gap.column).abs() ==
              1,
        );
        expect(
          board.accepts({...solution, neighbor: JumpCrosswordBoard.jump}),
          isFalse,
        );
        expect(board.accepts({...solution}..remove(gap)), isFalse);
      }
    });
  }
}
