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

Iterable<String> rotated(String word) sync* {
  for (var i = 0; i < word.length; i++) {
    yield word.substring(i) + word.substring(0, i);
  }
}

Iterable<Map<GridCell, String>> solutions(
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
  for (final word in remaining.where((word) => word.length == path.length)) {
    final options = mode == LetterGridMode.linked
        ? {word, word.split('').reversed.join()}
        : rotated(word);
    for (final option in options) {
      final next = {...placed};
      var matches = true;
      for (var i = 0; i < path.length; i++) {
        if (next.putIfAbsent(path[i], () => option[i]) != option[i]) {
          matches = false;
          break;
        }
      }
      if (matches) {
        yield* solutions(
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
