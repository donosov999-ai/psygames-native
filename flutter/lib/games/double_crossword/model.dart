import 'package:flutter/widgets.dart' show StringCharacters;

import '../word_crossword/model.dart';

class DoubleCrosswordBoard {
  DoubleCrosswordBoard({
    required this.width,
    required this.height,
    required this.words,
    required this.black,
    required this.givens,
    required this.shownLetters,
  });

  final int width;
  final int height;
  final List<String> words;
  final Set<CrosswordCell> black;
  final Map<CrosswordCell, String> givens;

  /// Every occurrence of one of these letters is supplied on the field.
  final Set<String> shownLetters;

  late final _grid = WordCrosswordBoard(
    width: width,
    height: height,
    words: words,
  );
  late final open = [
    for (var row = 0; row < height; row++)
      for (var column = 0; column < width; column++)
        if (!black.contains((row: row, column: column)))
          (row: row, column: column),
  ];

  bool _onEdge(CrosswordCell cell) =>
      cell.row == 0 ||
      cell.column == 0 ||
      cell.row == height - 1 ||
      cell.column == width - 1;

  bool _bordered(Set<CrosswordCell> region) =>
      region.isNotEmpty &&
      region.any(_onEdge) &&
      _grid.connectedFrom(region.first, region).length == region.length;

  bool _usesWords(
    Map<CrosswordCell, String> filled,
    Set<CrosswordCell> a,
    Set<CrosswordCell> b,
  ) {
    final remaining = words.toList();
    for (final region in [a, b]) {
      final runs = _grid.runs({for (final cell in region) cell: filled[cell]!});
      if (runs.isEmpty) return false;
      for (final run in runs) {
        if (!remaining.remove(run.text)) return false;
      }
    }
    return remaining.isEmpty;
  }

  bool accepts(Map<CrosswordCell, String> filled) {
    if (open.isEmpty ||
        filled.length != open.length ||
        !open.every(filled.containsKey) ||
        !givens.entries.every((given) => filled[given.key] == given.value) ||
        !filled.entries.every(
          (entry) =>
              entry.value.characters.length == 1 &&
              (!shownLetters.contains(entry.value) ||
                  givens[entry.key] == entry.value),
        )) {
      return false;
    }

    return _divisions().any(
      (regions) => _usesWords(filled, regions.$1, regions.$2),
    );
  }

  Iterable<(Set<CrosswordCell>, Set<CrosswordCell>)> _divisions() {
    Iterable<(Set<CrosswordCell>, Set<CrosswordCell>)> divide(
      int index,
      Set<CrosswordCell> a,
      Set<CrosswordCell> b,
    ) sync* {
      if (index == open.length) {
        if (a.length >= 2 && b.length >= 2 && _bordered(a) && _bordered(b)) {
          yield (a, b);
        }
        return;
      }
      final cell = open[index];
      yield* divide(index + 1, {...a, cell}, b);
      yield* divide(index + 1, a, {...b, cell});
    }

    // Orient the unlabeled halves by putting the first white cell in A.
    return open.isEmpty ? const [] : divide(1, {open.first}, const {});
  }

  Iterable<Map<CrosswordCell, String>> solutions() sync* {
    final seen = <String>{};
    for (final (a, b) in _divisions()) {
      final geometry = [
        for (final region in [a, b])
          ..._grid.runs({for (final cell in region) cell: '·'}),
      ];
      if (geometry.length != words.length) continue;
      final slots =
          [
            for (final run in geometry)
              _grid
                  .placement(run.text, run.start, down: run.down)
                  .keys
                  .toList(),
          ]..sort(
            (a, b) => b
                .where(givens.containsKey)
                .length
                .compareTo(a.where(givens.containsKey).length),
          );
      final lengths = words.map((word) => word.characters.length).toList();
      if (!slots.every((slot) => lengths.remove(slot.length))) continue;

      Iterable<Map<CrosswordCell, String>> assign(
        int index,
        Map<CrosswordCell, String> filled,
        List<String> remaining,
      ) sync* {
        if (index == slots.length) {
          if (filled.length == open.length &&
              seen.add(open.map((cell) => filled[cell]!).join())) {
            yield filled;
          }
          return;
        }
        final slot = slots[index];
        for (final word in remaining.toSet()) {
          final tiles = word.characters.toList();
          if (tiles.length != slot.length) continue;
          var compatible = true;
          for (final (i, cell) in slot.indexed) {
            final known = filled[cell];
            if (known != null
                ? known != tiles[i]
                : shownLetters.contains(tiles[i])) {
              compatible = false;
              break;
            }
          }
          if (!compatible) continue;
          yield* assign(index + 1, {
            ...filled,
            for (final (i, cell) in slot.indexed) cell: tiles[i],
          }, remaining.toList()..remove(word));
        }
      }

      yield* assign(0, givens, words);
    }
  }
}
