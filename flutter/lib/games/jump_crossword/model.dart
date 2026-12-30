import 'package:flutter/widgets.dart' show StringCharacters;

import '../word_crossword/model.dart' show CrosswordCell;

typedef JumpWord = ({String text, int span});

/// Black squares divide spans. A jump is a white square with an explicit
/// empty mark; both axes must use the same mark for a given square.
class JumpCrosswordBoard {
  const JumpCrosswordBoard({
    required this.height,
    required this.width,
    required this.walls,
    required this.words,
    this.givens = const {},
  });

  static const jump = '·';
  final int height;
  final int width;
  final Set<CrosswordCell> walls;
  final List<JumpWord> words;
  final Map<CrosswordCell, String> givens;

  Iterable<CrosswordCell> get open sync* {
    for (var row = 0; row < height; row++) {
      for (var column = 0; column < width; column++) {
        final cell = (row: row, column: column);
        if (!walls.contains(cell)) yield cell;
      }
    }
  }

  List<String> get keypad =>
      ({for (final word in words) ...word.text.characters}.toList()..sort());

  List<List<CrosswordCell>> get spans {
    final result = <List<CrosswordCell>>[];
    for (final down in [false, true]) {
      for (var first = 0; first < (down ? width : height); first++) {
        var run = <CrosswordCell>[];
        for (var second = 0; second < (down ? height : width); second++) {
          final cell = down
              ? (row: second, column: first)
              : (row: first, column: second);
          if (!walls.contains(cell)) {
            run.add(cell);
          } else {
            if (run.length >= 2) result.add(run);
            run = [];
          }
        }
        if (run.length >= 2) result.add(run);
      }
    }
    return result;
  }

  Iterable<CrosswordCell> _neighbors(CrosswordCell cell) sync* {
    yield (row: cell.row - 1, column: cell.column);
    yield (row: cell.row + 1, column: cell.column);
    yield (row: cell.row, column: cell.column - 1);
    yield (row: cell.row, column: cell.column + 1);
  }

  bool accepts(Map<CrosswordCell, String> filled) {
    final cells = open.toSet();
    if (filled.length != cells.length ||
        !filled.keys.every(cells.contains) ||
        !givens.entries.every((tile) => filled[tile.key] == tile.value) ||
        filled.entries.any(
          (entry) =>
              entry.value == jump &&
              _neighbors(entry.key).any((other) => filled[other] == jump),
        )) {
      return false;
    }
    final missing = words.toList();
    for (final span in spans) {
      final letters = span.map((cell) => filled[cell]!).where((s) => s != jump);
      if (!missing.remove((text: letters.join(), span: span.length))) {
        return false;
      }
    }
    return missing.isEmpty;
  }

  Iterable<Map<CrosswordCell, String>> solutions() {
    final runs = spans.toList()
      ..sort(
        (a, b) => b
            .where(givens.containsKey)
            .length
            .compareTo(a.where(givens.containsKey).length),
      );
    final seen = <String>{};

    Iterable<Map<CrosswordCell, String>> assign(
      int index,
      Map<CrosswordCell, String> filled,
      List<JumpWord> left,
    ) sync* {
      if (index == runs.length) {
        if (accepts(filled) &&
            seen.add(open.map((cell) => filled[cell]!).join())) {
          yield filled;
        }
        return;
      }
      final run = runs[index];
      for (final word in left.toSet()) {
        if (word.span != run.length) continue;
        final letters = word.text.characters.toList();

        Iterable<Map<CrosswordCell, String>> place(
          int position,
          int used,
          Map<CrosswordCell, String> tiles,
        ) sync* {
          if (position == run.length) {
            if (used == letters.length) yield tiles;
            return;
          }
          final cell = run[position];
          final known = tiles[cell];
          if (used < letters.length &&
              (known == null || known == letters[used])) {
            yield* place(position + 1, used + 1, {
              ...tiles,
              cell: letters[used],
            });
          }
          if (run.length - position > letters.length - used &&
              (known == null || known == jump) &&
              !_neighbors(cell).any((other) => tiles[other] == jump)) {
            yield* place(position + 1, used, {...tiles, cell: jump});
          }
        }

        final remaining = left.toList()..remove(word);
        for (final tiles in place(0, 0, filled)) {
          yield* assign(index + 1, tiles, remaining);
        }
      }
    }

    return assign(0, givens, words);
  }
}
