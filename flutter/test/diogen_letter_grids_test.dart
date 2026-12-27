import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/model.dart';

import 'support/diogen_words_answers.dart';

void main() {
  test('linked lines need exactly one equal pair and respect their quota', () {
    const path = [(x: 0, y: 0), (x: 1, y: 0), (x: 2, y: 0), (x: 3, y: 0)];
    const mode = LetterGridMode.linked;
    Map<GridCell, String> place(String word) => {
      for (var i = 0; i < word.length; i++) path[i]: word[i],
    };
    LetterGridPuzzle line(String word) =>
        LetterGridPuzzle('test-line', [word], [path], const {});
    expect(line('BASS').accepts(place('SSAB'), mode), isTrue);
    expect(line('ABBA').accepts(place('ABBA'), mode), isFalse);
    expect(line('AAAB').accepts(place('AAAB'), mode), isFalse);
    expect(line('ABCD').accepts(place('ABCD'), mode), isFalse);
    expect(
      line('BASS').accepts({...place('BASS'), (x: 4, y: 0): 'A'}, mode),
      isFalse,
    );
  });

  test('honeycomb rejects reversal and reuse of a word', () {
    final paths = [
      [for (var x = 0; x < 6; x++) (x: x, y: 0)],
      [for (var x = 0; x < 6; x++) (x: x, y: 1)],
    ];
    const mode = LetterGridMode.honeycomb;
    final board = LetterGridPuzzle(
      'test-rings',
      const ['PLANET', 'SILVER'],
      paths,
      const {},
    );
    Map<GridCell, String> place(String first, String second) => {
      for (var i = 0; i < 6; i++) ...{
        paths[0][i]: first[i],
        paths[1][i]: second[i],
      },
    };
    expect(board.accepts(place('NETPLA', 'VERSIL'), mode), isTrue);
    expect(board.accepts(place('TENALP', 'SILVER'), mode), isFalse);
    expect(board.accepts(place('NETPLA', 'PLANET'), mode), isFalse);
  });

  test('all forty original letter grids have exactly one legal fill', () {
    for (final (mode, boards) in [
      (LetterGridMode.linked, linkedBoards),
      (LetterGridMode.linked, russianLinkedBoards),
      (LetterGridMode.honeycomb, honeycombBoards),
      (LetterGridMode.honeycomb, russianHoneycombBoards),
    ]) {
      expect(boards, hasLength(10));
      expect(boards.map((board) => board.id).toSet(), hasLength(10));
      for (final puzzle in boards) {
        final results = solutions(
          puzzle,
          mode,
          0,
          puzzle.givens,
          puzzle.words,
        ).take(2);
        expect(results, hasLength(1), reason: puzzle.id);
        final answer = results.single;
        expect(answer.keys.toSet(), puzzle.cells);
        expect(puzzle.accepts(puzzle.givens, mode), isFalse);
        final mutable = {...answer}..remove(puzzle.cells.first);
        expect(puzzle.accepts(mutable, mode), isFalse);
      }
    }
  });
}
