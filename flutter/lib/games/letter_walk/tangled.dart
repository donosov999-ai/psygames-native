import 'package:flutter/widgets.dart' show StringCharacters;

import 'model.dart';

enum TangledArrow {
  right(0, 1, '→'),
  down(1, 0, '↓'),
  left(0, -1, '←'),
  up(-1, 0, '↑');

  const TangledArrow(this.dy, this.dx, this.label);
  final int dy;
  final int dx;
  final String label;
}

/// The arrows constrain only the opening move. Valid paths may revisit cells,
/// and several words may share a starting cell or part of their path.
class TangledWordsBoard extends LetterWalkBoard {
  const TangledWordsBoard(
    super.rows,
    super.words, {
    required this.vowels,
    required this.circles,
    required this.arrows,
  });

  final String vowels;
  final Set<int> circles;
  final Map<int, TangledArrow> arrows;

  Map<int, String> _written(Map<int, String> entries) => {
    for (var i = 0; i < cellCount; i++)
      if (given(i) != '.') i: given(i),
    ...entries,
  };

  int? _step(int cell, TangledArrow arrow) {
    final row = cell ~/ width + arrow.dy;
    final column = cell % width + arrow.dx;
    if (row < 0 || row >= rows.length || column < 0 || column >= width) {
      return null;
    }
    return row * width + column;
  }

  Iterable<({List<int> path, Map<int, String> tiles})> _paths(
    String word,
    Map<int, String> written, {
    required bool allowNew,
  }) sync* {
    final units = word.characters.toList();
    Iterable<({List<int> path, Map<int, String> tiles})> walk(
      int cell,
      List<int> path,
      Map<int, String> tiles,
    ) sync* {
      final letter = units[path.length];
      if (circles.contains(cell) != vowels.contains(letter) ||
          (tiles[cell] != letter && (tiles.containsKey(cell) || !allowNew))) {
        return;
      }
      final nextPath = [...path, cell];
      final nextTiles = {...tiles, cell: letter};
      if (nextPath.length == units.length) {
        yield (path: nextPath, tiles: nextTiles);
        return;
      }
      final directions = path.isEmpty ? [arrows[cell]!] : TangledArrow.values;
      for (final direction in directions) {
        final next = _step(cell, direction);
        if (next != null) yield* walk(next, nextPath, nextTiles);
      }
    }

    for (final start in arrows.keys) {
      yield* walk(start, const [], written);
    }
  }

  @override
  List<int>? findWord(String word, Map<int, String> entries) =>
      _paths(word, _written(entries), allowNew: false).firstOrNull?.path;

  /// Each word takes one path. A collection of individually readable words
  /// is insufficient if every possible selection leaves a letter unused.
  Iterable<Map<int, String>> _cover(
    Map<int, String> written, {
    required bool allowNew,
  }) {
    Iterable<Map<int, String>> choose(
      int index,
      Map<int, String> tiles,
      Set<int> used,
      Set<int> starts,
    ) sync* {
      if (index == words.length) {
        if (used.containsAll(tiles.keys) &&
            used.containsAll(circles) &&
            starts.containsAll(arrows.keys)) {
          yield tiles;
        }
        return;
      }
      for (final option in _paths(words[index], tiles, allowNew: allowNew)) {
        yield* choose(
          index + 1,
          option.tiles,
          {...used, ...option.path},
          {...starts, option.path.first},
        );
      }
    }

    return choose(0, written, const {}, const {});
  }

  @override
  bool accepts(Map<int, String> entries) {
    final editable = blanks.toSet();
    return entries.keys.every(editable.contains) &&
        _cover(_written(entries), allowNew: false).isNotEmpty;
  }

  @override
  Iterable<Map<int, String>> solutions() sync* {
    final seen = <String>{};
    final editable = blanks.toList();
    for (final filled in _cover(_written(const {}), allowNew: true)) {
      final entries = {for (final cell in editable) cell: ?filled[cell]};
      final key = editable.map((cell) => entries[cell] ?? '.').join();
      if (seen.add(key)) yield entries;
    }
  }
}

const _ruVowels = 'АЕЁИОУЫЭЮЯ';
const _enVowels = 'AEIOU';

const tangledWordsBanks = {
  'ru': [
    TangledWordsBoard(
      ['ДО.', '.К.'],
      ['ДОМ', 'ДОК'],
      vowels: _ruVowels,
      circles: {1},
      arrows: {0: TangledArrow.right},
    ),
    TangledWordsBoard(
      ['..Л', '.Д.'],
      ['ЛАК', 'ЛАД'],
      vowels: _ruVowels,
      circles: {1},
      arrows: {2: TangledArrow.left},
    ),
    TangledWordsBoard(
      ['К...', '..П.', '....'],
      ['КЛОН', 'КЛОП'],
      vowels: _ruVowels,
      circles: {2},
      arrows: {0: TangledArrow.right},
    ),
    TangledWordsBoard(
      ['Л..А', '.М..', '....'],
      ['ЛУК', 'ЛУКА', 'ЛУКИ', 'МУКА'],
      vowels: _ruVowels,
      circles: {1, 3, 6},
      arrows: {0: TangledArrow.right, 5: TangledArrow.up},
    ),
    TangledWordsBoard(
      ['.....', 'Р.Б..'],
      ['КОТ', 'ТОК', 'КОТЫ', 'РЫБА'],
      vowels: _ruVowels,
      circles: {1, 3, 6, 8},
      arrows: {
        0: TangledArrow.right,
        2: TangledArrow.left,
        5: TangledArrow.right,
      },
    ),
  ],
  'en': [
    TangledWordsBoard(
      ['CA.', '.R.'],
      ['CAT', 'CAR'],
      vowels: _enVowels,
      circles: {1},
      arrows: {0: TangledArrow.right},
    ),
    TangledWordsBoard(
      ['..P', '.G.'],
      ['PIN', 'PIG'],
      vowels: _enVowels,
      circles: {1},
      arrows: {2: TangledArrow.left},
    ),
    TangledWordsBoard(
      ['C...', '.BT.', '....'],
      ['COLD', 'COLT', 'BOLD'],
      vowels: _enVowels,
      circles: {1},
      arrows: {0: TangledArrow.right, 5: TangledArrow.up},
    ),
    TangledWordsBoard(
      ['S..L', '....', '....'],
      ['SEA', 'SEAL', 'SEAT'],
      vowels: _enVowels,
      circles: {1, 2},
      arrows: {0: TangledArrow.right},
    ),
    TangledWordsBoard(
      ['.....', 'M.L..'],
      ['POT', 'TOP', 'POTS', 'STOP', 'MILK'],
      vowels: _enVowels,
      circles: {1, 6},
      arrows: {
        0: TangledArrow.right,
        2: TangledArrow.left,
        3: TangledArrow.left,
        5: TangledArrow.right,
      },
    ),
  ],
};
