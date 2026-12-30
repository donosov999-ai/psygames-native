import 'package:flutter/widgets.dart' show StringCharacters;

typedef CrosswordCell = ({int row, int column});
typedef CrosswordRun = ({CrosswordCell start, bool down, String text});
typedef CrosswordClue = ({CrosswordCell start, bool down, int length});
typedef KropkiCrosswordDot = ({CrosswordCell before, bool down, bool dark});

/// Maximal across and down runs are discovered from letters on the field.
/// This matters in Scrabble and diagramless variants: an unlisted two-letter
/// run makes the field invalid even when every supplied word appears somewhere.
class WordCrosswordBoard {
  const WordCrosswordBoard({
    required this.height,
    required this.width,
    required this.words,
    this.givens = const {},
    this.clues = const {},
    this.rotational = false,
    this.dots = const {},
  });

  final int height;
  final int width;
  final List<String> words;
  final Map<CrosswordCell, String> givens;
  final Set<CrosswordClue> clues;
  final bool rotational;
  final Set<KropkiCrosswordDot> dots;

  Map<CrosswordCell, int> get clueNumbers {
    final starts = clues.map((clue) => clue.start).toSet().toList()
      ..sort(
        (a, b) =>
            (a.row * width + a.column).compareTo(b.row * width + b.column),
      );
    return {for (final (index, start) in starts.indexed) start: index + 1};
  }

  bool inside(CrosswordCell cell) =>
      cell.row >= 0 &&
      cell.row < height &&
      cell.column >= 0 &&
      cell.column < width;

  Iterable<CrosswordCell> neighbors(CrosswordCell cell) sync* {
    yield (row: cell.row - 1, column: cell.column);
    yield (row: cell.row + 1, column: cell.column);
    yield (row: cell.row, column: cell.column - 1);
    yield (row: cell.row, column: cell.column + 1);
  }

  Set<CrosswordCell> connectedFrom(
    CrosswordCell first,
    Set<CrosswordCell> cells,
  ) {
    final reached = <CrosswordCell>{first};
    final frontier = [first];
    while (frontier.isNotEmpty) {
      final current = frontier.removeLast();
      for (final neighbor in neighbors(current)) {
        if (cells.contains(neighbor) && reached.add(neighbor)) {
          frontier.add(neighbor);
        }
      }
    }
    return reached;
  }

  Iterable<CrosswordRun> runs(Map<CrosswordCell, String> filled) sync* {
    for (final cell in filled.keys) {
      for (final down in [false, true]) {
        CrosswordCell offset(int distance) => (
          row: cell.row + (down ? distance : 0),
          column: cell.column + (down ? 0 : distance),
        );
        if (filled.containsKey(offset(-1)) || !filled.containsKey(offset(1))) {
          continue;
        }
        final word = StringBuffer();
        for (var i = 0; ; i++) {
          final letter = filled[offset(i)];
          if (letter == null) break;
          word.write(letter);
        }
        yield (start: cell, down: down, text: word.toString());
      }
    }
  }

  Map<CrosswordCell, String> placement(
    String word,
    CrosswordCell first, {
    required bool down,
  }) => {
    for (final (index, letter) in word.characters.indexed)
      (
        row: first.row + (down ? index : 0),
        column: first.column + (down ? 0 : index),
      ): letter,
  };

  /// Search authored geometry without enforcing a placement order or an
  /// intended intersection. Identical final letter fields count once.
  Iterable<Map<CrosswordCell, String>> solutions() {
    final seen = <String>{};
    Iterable<Map<CrosswordCell, String>> place(
      int index,
      Map<CrosswordCell, String> field,
    ) sync* {
      if (index == words.length) {
        if (!accepts(field)) return;
        final tiles = field.entries.toList()
          ..sort(
            (a, b) => (a.key.row * width + a.key.column).compareTo(
              b.key.row * width + b.key.column,
            ),
          );
        final key = tiles
            .map((tile) => '${tile.key.row},${tile.key.column}:${tile.value}')
            .join('|');
        if (seen.add(key)) yield field;
        return;
      }
      final word = words[index];
      final starts = clues.isEmpty
          ? [
              for (var row = 0; row < height; row++)
                for (var column = 0; column < width; column++)
                  for (final down in [false, true])
                    (
                      start: (row: row, column: column),
                      down: down,
                      length: word.characters.length,
                    ),
            ]
          : clues.where((clue) => clue.length == word.characters.length);
      for (final start in starts) {
        final tiles = placement(word, start.start, down: start.down);
        if (tiles.entries.every(
          (tile) =>
              inside(tile.key) &&
              (field[tile.key] == null || field[tile.key] == tile.value),
        )) {
          yield* place(index + 1, {...field, ...tiles});
        }
      }
    }

    return place(0, givens);
  }

  bool _matchesDot(KropkiCrosswordDot dot, CrosswordRun run) {
    if (dot.down != run.down) return false;
    if (dot.down
        ? dot.before.column != run.start.column
        : dot.before.row != run.start.row) {
      return false;
    }
    final first = dot.down
        ? dot.before.row - run.start.row + 1
        : dot.before.column - run.start.column + 1;
    final second = run.text.characters.length - first;
    if (first <= 0 || second <= 0) return false;
    return dot.dark
        ? first == 2 * second || second == 2 * first
        : (first - second).abs() == 1;
  }

  bool accepts(Map<CrosswordCell, String> filled) {
    if (filled.isEmpty ||
        !filled.keys.every(inside) ||
        !filled.values.every((letter) => letter.characters.length == 1) ||
        !givens.entries.every((given) => filled[given.key] == given.value)) {
      return false;
    }
    final cells = filled.keys.toSet();
    if (connectedFrom(cells.first, cells).length != cells.length) return false;
    if (rotational &&
        !cells.every(
          (cell) => cells.contains((
            row: height - cell.row - 1,
            column: width - cell.column - 1,
          )),
        )) {
      return false;
    }
    final entries = runs(filled).toList();
    final remaining = words.toList();
    for (final run in entries) {
      if (!remaining.remove(run.text)) return false;
    }
    if (remaining.isNotEmpty ||
        !dots.every((dot) => entries.any((run) => _matchesDot(dot, run)))) {
      return false;
    }
    if (clues.isNotEmpty) {
      final actual = {
        for (final run in entries)
          (
            start: run.start,
            down: run.down,
            length: run.text.characters.length,
          ),
      };
      if (actual.length != clues.length || !actual.containsAll(clues)) {
        return false;
      }
    }
    return true;
  }
}
