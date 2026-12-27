import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/bank.dart';
import 'package:psygames_flutter/games/diogen/game.dart';
import 'package:psygames_flutter/games/diogen/logic_game.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/games/diogen/logic_pieces.dart';

void main() {
  for (final game in diogenLogicGames) {
    test('${game.slug} — unique boards, preserved opening, rejected move', () {
      final impressions = <String>{};
      expect(game.puzzleAt(1), same(game.puzzle));
      for (var level = 1; level <= game.levelCount; level++) {
        final puzzle = game.puzzleAt(level);
        final label = '${game.slug} level $level';
        expect(
          puzzle.givens.where((value) => value == unentered),
          isNotEmpty,
          reason: label,
        );
        expect(puzzle.won(puzzle.solution), isTrue, reason: label);
        expect(puzzle.countSolutions(puzzle.givens), 1, reason: label);
        final first = puzzle.givens.indexOf(unentered);
        final changed = [...puzzle.solution]
          ..[first] = puzzle.domain.firstWhere(
            (value) => value != puzzle.solution[first],
          );
        expect(puzzle.won(changed), isFalse, reason: label);
        final fingerprint = [
          puzzle.layout.cells,
          puzzle.givens.map((value) => value == unentered ? '.' : 'x').join(),
          for (final clue in puzzle.clues) [clue.cells, clue.label],
          puzzle.regions,
          if (puzzle is MagicPiecesPuzzle) ...[
            puzzle.shape,
            puzzle.printed,
            puzzle.pieces,
          ],
        ].join('/');
        expect(impressions.add(fingerprint), isTrue, reason: label);
      }
    });
  }
  for (final game in [
    DiogenGame.circles,
    DiogenGame.towerProduct,
    DiogenGame.minimax,
    DiogenGame.creasing,
    DiogenGame.stripe,
    DiogenGame.flame,
    DiogenGame.pinocchio,
    DiogenGame.clone,
    DiogenGame.antiClone,
  ]) {
    test('${game.slug} — unique authored levels and invalid answer', () {
      final impressions = <String>{};
      for (var level = 1; level <= diogenNumbersLevelCount(game); level++) {
        final board = diogenNumbersAt(game, level);
        final label = '${game.slug} level $level';
        expect(board.solutions.take(2), hasLength(1), reason: label);
        expect(board.givens.contains(0), isTrue, reason: label);
        final solved = board.solution.expand((row) => row).toList();
        expect(board.won(solved), isTrue, reason: label);
        final first = board.givens.indexOf(0);
        final changed = [...solved]..[first] = solved[first] % board.n + 1;
        expect(board.won(changed), isFalse, reason: label);
        expect(impressions.add(board.givens.join()), isTrue, reason: label);
      }
    });
  }
}
