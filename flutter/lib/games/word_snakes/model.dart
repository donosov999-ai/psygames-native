import 'package:flutter/widgets.dart' show StringCharacters;

import '../word_crossword/model.dart';

typedef _Path = ({List<CrosswordCell> cells, bool snake});

class ScrabbleSnakesBoard {
  ScrabbleSnakesBoard({
    required this.width,
    required this.height,
    required this.words,
    required this.starts,
  });

  static const empty = '·';
  static const shade = '■';
  final int width, height;
  final List<String> words;
  final Map<CrosswordCell, String> starts;
  late final _grid = WordCrosswordBoard(
    width: width,
    height: height,
    words: words,
  );
  late final cells = [
    for (var row = 0; row < height; row++)
      for (var column = 0; column < width; column++) (row: row, column: column),
  ];

  Iterable<_Path> _paths(String word) {
    final units = word.characters.toList();

    Iterable<List<CrosswordCell>> snake(List<CrosswordCell> path) sync* {
      if (path.length == units.length) {
        yield path;
        return;
      }
      for (final next in _grid.neighbors(path.last)) {
        if (!_grid.inside(next) ||
            starts.containsKey(next) ||
            path.contains(next)) {
          continue;
        }
        final older = path.take(path.length - 1);
        if (older.any((cell) => _grid.neighbors(cell).contains(next))) continue;
        if (path.length > 2 &&
            path
                .take(path.length - 2)
                .any(
                  (cell) =>
                      (cell.row - next.row).abs() <= 1 &&
                      (cell.column - next.column).abs() <= 1,
                )) {
          continue;
        }
        yield* snake([...path, next]);
      }
    }

    return [
      for (final begin in starts.entries)
        if (begin.value == units.first) ...[
          for (final down in [false, true])
            (
              cells: _grid.placement(word, begin.key, down: down).keys.toList(),
              snake: false,
            ),
          for (final span in snake([begin.key])) (cells: span, snake: true),
        ],
    ].where((path) => path.cells.every(_grid.inside));
  }

  bool _layout({
    required Map<CrosswordCell, String> scrabble,
    required Map<CrosswordCell, String> snakes,
    required Set<CrosswordCell> black,
    required Set<CrosswordCell> blanks,
    required List<String> crosswordWords,
  }) {
    if (scrabble.isEmpty ||
        snakes.isEmpty ||
        black.isEmpty ||
        _grid
                .connectedFrom(scrabble.keys.first, scrabble.keys.toSet())
                .length !=
            scrabble.length ||
        _grid.connectedFrom(black.first, black).length != black.length) {
      return false;
    }
    for (final cell in black) {
      final right = (row: cell.row, column: cell.column + 1);
      final bottom = (row: cell.row + 1, column: cell.column);
      final corner = (row: bottom.row, column: right.column);
      if (black.contains(right) &&
          black.contains(bottom) &&
          black.contains(corner)) {
        return false;
      }
    }
    // Across the seam: a Scrabble word cell may touch a black Snakes cell.
    // Scrabble blanks or Snakes letters cannot touch the opposite region.
    if (snakes.keys.any(
          (cell) => _grid
              .neighbors(cell)
              .any(
                (other) =>
                    scrabble.containsKey(other) || blanks.contains(other),
              ),
        ) ||
        blanks.any((cell) => _grid.neighbors(cell).any(black.contains))) {
      return false;
    }
    final variants = crosswordWords.toList();
    for (final run in _grid.runs(scrabble)) {
      if (!variants.remove(run.text)) return false;
    }
    return variants.isEmpty;
  }

  Iterable<Map<CrosswordCell, String>> solutions({
    Map<CrosswordCell, String>? submitted,
  }) {
    final seen = <String>{};
    final options = [for (final word in words) _paths(word).toList()];

    Iterable<Map<CrosswordCell, String>> assign(
      int at,
      Map<CrosswordCell, String> scrabble,
      Map<CrosswordCell, String> snakes,
      List<String> crosswordWords,
      Set<CrosswordCell> usedStarts,
    ) sync* {
      if (at == words.length) {
        if (!usedStarts.containsAll(starts.keys)) return;
        final occupied = {...scrabble, ...snakes};
        if (!starts.entries.every(
          (entry) => occupied[entry.key] == entry.value,
        )) {
          return;
        }
        final unused = cells
            .where((cell) => !occupied.containsKey(cell))
            .toList();

        Iterable<Map<CrosswordCell, String>> marks(
          int at,
          Set<CrosswordCell> black,
          Set<CrosswordCell> blanks,
        ) sync* {
          if (at == unused.length) {
            if (!_layout(
              scrabble: scrabble,
              snakes: snakes,
              black: black,
              blanks: blanks,
              crosswordWords: crosswordWords,
            )) {
              return;
            }
            final complete = {
              ...occupied,
              for (final cell in black) cell: shade,
              for (final cell in blanks) cell: empty,
            };
            if (seen.add(cells.map((cell) => complete[cell]!).join())) {
              yield complete;
            }
            return;
          }
          final cell = unused[at];
          if (submitted == null || submitted[cell] == shade) {
            yield* marks(at + 1, {...black, cell}, blanks);
          }
          if (submitted == null || submitted[cell] == empty) {
            yield* marks(at + 1, black, {...blanks, cell});
          }
        }

        yield* marks(0, const {}, const {});
        return;
      }
      final word = words[at];
      final units = word.characters.toList();
      for (final path in options[at]) {
        final letters = {
          for (final (index, cell) in path.cells.indexed) cell: units[index],
        };
        if (!letters.entries.every(
          (tile) =>
              (starts[tile.key] == null || starts[tile.key] == tile.value) &&
              (submitted == null || submitted[tile.key] == tile.value) &&
              !snakes.containsKey(tile.key) &&
              (path.snake
                  ? !scrabble.containsKey(tile.key) &&
                        !_grid.neighbors(tile.key).any(snakes.containsKey)
                  : scrabble[tile.key] == null ||
                        scrabble[tile.key] == tile.value),
        )) {
          continue;
        }
        if (path.snake) {
          yield* assign(
            at + 1,
            scrabble,
            {...snakes, ...letters},
            crosswordWords,
            {...usedStarts, path.cells.first},
          );
        } else {
          yield* assign(
            at + 1,
            {...scrabble, ...letters},
            snakes,
            [...crosswordWords, word],
            {...usedStarts, path.cells.first},
          );
        }
      }
    }

    return assign(0, const {}, const {}, const [], const {});
  }

  bool accepts(Map<CrosswordCell, String> submitted) =>
      submitted.length == cells.length &&
      cells.every(submitted.containsKey) &&
      solutions(submitted: submitted).isNotEmpty;
}
