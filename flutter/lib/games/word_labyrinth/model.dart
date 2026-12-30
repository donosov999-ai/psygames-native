import 'package:flutter/widgets.dart' show StringCharacters;

import '../word_crossword/model.dart' show CrosswordCell;

class WordLabyrinthBoard {
  const WordLabyrinthBoard({
    required this.width,
    required this.height,
    required this.spirals,
    required this.words,
    required this.blocked,
    required this.givens,
  });

  final int width;
  final int height;
  final List<List<CrosswordCell>> spirals;
  final List<String> words;
  final Set<CrosswordCell> blocked;
  final Map<CrosswordCell, String> givens;

  Set<CrosswordCell> get visibleCells => spirals.expand((path) => path).toSet();

  bool _noRepeat(Map<CrosswordCell, String> letters) {
    final rows = <(int, String)>{};
    final columns = <(int, String)>{};
    return letters.entries.every(
      (entry) =>
          rows.add((entry.key.row, entry.value)) &&
          columns.add((entry.key.column, entry.value)),
    );
  }

  bool accepts(Map<CrosswordCell, String> letters) {
    final cells = visibleCells;
    if (!letters.keys.every(
          (cell) => cells.contains(cell) && !blocked.contains(cell),
        ) ||
        !givens.entries.every((given) => letters[given.key] == given.value) ||
        !_noRepeat(letters)) {
      return false;
    }
    final remaining = words.toList();
    for (final path in spirals) {
      if (!remaining.remove(path.map((cell) => letters[cell] ?? '').join())) {
        return false;
      }
    }
    return remaining.isEmpty;
  }

  Iterable<Map<CrosswordCell, String>> solutions() {
    final seen = <String>{};
    final cells = visibleCells.toList()
      ..sort(
        (a, b) =>
            (a.row * width + a.column).compareTo(b.row * width + b.column),
      );

    Iterable<Map<CrosswordCell, String>> fill(
      int next,
      Map<CrosswordCell, String> existing,
      List<String> remaining,
    ) sync* {
      if (next == spirals.length) {
        if (accepts(existing) &&
            seen.add(cells.map((c) => existing[c] ?? '.').join())) {
          yield existing;
        }
        return;
      }
      final path = spirals[next]
          .where((cell) => !blocked.contains(cell))
          .toList();
      for (final word in remaining.toSet()) {
        final units = word.characters.toList();

        Iterable<Map<CrosswordCell, String>> place(
          int position,
          int letter,
          Map<CrosswordCell, String> placed,
        ) sync* {
          if (position == path.length) {
            if (letter == units.length) yield placed;
            return;
          }
          final cell = path[position];
          final known = placed[cell];
          if (letter < units.length &&
              (known == null || known == units[letter])) {
            final nextField = {...placed, cell: units[letter]};
            if (_noRepeat(nextField)) {
              yield* place(position + 1, letter + 1, nextField);
            }
          }
          if (known == null && path.length - position > units.length - letter) {
            yield* place(position + 1, letter, placed);
          }
        }

        for (final letters in place(0, 0, existing)) {
          yield* fill(next + 1, letters, remaining.toList()..remove(word));
        }
      }
    }

    return fill(0, givens, words);
  }
}

/// Clockwise traversal from the upper left into the innermost remaining cell.
List<CrosswordCell> wordSpiral(int row, int column, int height, int width) {
  var top = row;
  var bottom = row + height - 1;
  var left = column;
  var right = column + width - 1;
  final path = <CrosswordCell>[];
  while (top <= bottom && left <= right) {
    for (var x = left; x <= right; x++) {
      path.add((row: top, column: x));
    }
    top++;
    for (var y = top; y <= bottom; y++) {
      path.add((row: y, column: right));
    }
    right--;
    if (top <= bottom) {
      for (var x = right; x >= left; x--) {
        path.add((row: bottom, column: x));
      }
      bottom--;
    }
    if (left <= right) {
      for (var y = bottom; y >= top; y--) {
        path.add((row: y, column: left));
      }
      left++;
    }
  }
  return path;
}
