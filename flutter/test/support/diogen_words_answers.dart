import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:psygames_flutter/games/anagrams/letter_grids/model.dart';

Iterable<List<T>> permutations<T>(List<T> values) sync* {
  if (values.isEmpty) {
    yield [];
    return;
  }
  for (var i = 0; i < values.length; i++) {
    final remaining = [...values]..removeAt(i);
    for (final tail in permutations(remaining)) {
      yield [values[i], ...tail];
    }
  }
}

Iterable<List<String>> rotated(String word) sync* {
  final units = word.characters.toList();
  for (var i = 0; i < units.length; i++) {
    yield [...units.skip(i), ...units.take(i)];
  }
}

Iterable<Map<GridCell, String>> solutions(
  LetterGridPuzzle puzzle,
  LetterGridMode mode,
  int pathIndex,
  Map<GridCell, String> placed,
  List<String> remaining,
) sync* {
  final seen = <String>{};
  for (final board in _fills(puzzle, mode, pathIndex, placed, remaining)) {
    final signature = puzzle.cells.map((cell) => board[cell]).join('|');
    if (seen.add(signature)) yield board;
  }
}

Iterable<Map<GridCell, String>> _fills(
  LetterGridPuzzle puzzle,
  LetterGridMode mode,
  int pathIndex,
  Map<GridCell, String> placed,
  List<String> remaining,
) sync* {
  if (pathIndex == puzzle.paths.length) {
    if (puzzle.accepts(placed, mode)) yield placed;
    return;
  }
  final path = puzzle.paths[pathIndex];
  final tried = <String>{};
  for (final word in remaining.where(
    (word) => puzzle.tilesFor(word).length == path.length,
  )) {
    final letters = puzzle.tilesFor(word);
    final options = mode == LetterGridMode.linked
        ? [letters, letters.reversed.toList()]
        : [
            ...rotated(word),
            if (mode == LetterGridMode.hexa)
              ...rotated(letters.reversed.join()),
          ];
    for (final option in options) {
      if (!tried.add('$word:${option.join('|')}')) continue;
      final next = {...placed};
      var matches = true;
      for (var i = 0; i < path.length; i++) {
        if (next.putIfAbsent(path[i], () => option[i]) != option[i]) {
          matches = false;
          break;
        }
      }
      if (matches) {
        yield* _fills(
          puzzle,
          mode,
          pathIndex + 1,
          next,
          [...remaining]..remove(word),
        );
      }
    }
  }
}
