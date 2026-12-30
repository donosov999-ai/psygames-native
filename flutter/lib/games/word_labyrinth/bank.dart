import 'package:flutter/widgets.dart' show StringCharacters;

import '../word_crossword/model.dart' show CrosswordCell;
import 'model.dart';

typedef _Spiral = ({
  List<CrosswordCell> path,
  String word,
  List<int> used,
  Set<int> shown,
});

WordLabyrinthBoard _field(int width, int height, List<_Spiral> spirals) {
  final blocked = <CrosswordCell>{};
  final givens = <CrosswordCell, String>{};
  for (final spiral in spirals) {
    final word = spiral.word.characters.toList();
    for (final (index, pathIndex) in spiral.used.indexed) {
      if (spiral.shown.contains(index)) {
        givens[spiral.path[pathIndex]] = word[index];
      }
    }
    for (final (index, cell) in spiral.path.indexed) {
      if (!spiral.used.contains(index)) blocked.add(cell);
    }
  }
  return WordLabyrinthBoard(
    width: width,
    height: height,
    spirals: [for (final spiral in spirals) spiral.path],
    words: [for (final spiral in spirals) spiral.word],
    blocked: blocked,
    givens: givens,
  );
}

const _short = [0, 1, 2];
const _line = [0, 1, 2, 3, 4];
const _deep = [0, 1, 2, 3, 5, 8];
const _middle = [0, 1, 2, 3, 8];

List<WordLabyrinthBoard> _bank(List<(String, String)> words, String last) => [
  _field(4, 2, [
    (
      path: wordSpiral(0, 0, 2, 2),
      word: words[0].$1,
      used: _short,
      shown: {0, 1},
    ),
    (
      path: wordSpiral(0, 2, 2, 2),
      word: words[0].$2,
      used: _short,
      shown: {0, 2},
    ),
  ]),
  _field(5, 2, [
    (
      path: wordSpiral(0, 0, 2, 3),
      word: words[1].$1,
      used: _line,
      shown: {0, 2},
    ),
    (path: wordSpiral(0, 3, 2, 2), word: words[1].$2, used: _short, shown: {1}),
  ]),
  _field(5, 3, [
    (
      path: wordSpiral(0, 0, 3, 3),
      word: words[2].$1,
      used: _deep,
      shown: {0, 4},
    ),
    (path: wordSpiral(1, 3, 2, 2), word: words[2].$2, used: _short, shown: {2}),
  ]),
  _field(6, 3, [
    (path: wordSpiral(0, 0, 3, 3), word: words[3].$1, used: _deep, shown: {1}),
    (
      path: wordSpiral(0, 3, 3, 3),
      word: words[3].$2,
      used: words[3].$2.length == 5 ? _middle : _deep,
      shown: {2},
    ),
  ]),
  _field(6, 5, [
    (
      path: wordSpiral(0, 0, 3, 3),
      word: words[4].$1,
      used: _middle,
      shown: {3},
    ),
    (
      path: wordSpiral(0, 3, 3, 3),
      word: words[4].$2,
      used: _middle,
      shown: {1},
    ),
    (path: wordSpiral(3, 0, 2, 2), word: last, used: _short, shown: {0}),
  ]),
];

final wordLabyrinthBanks = {
  'en': _bank([
    ('CAT', 'DOG'),
    ('PLANT', 'BUG'),
    ('GARDEN', 'CUP'),
    ('PLANET', 'CRUMB'),
    ('HONEY', 'MUSIC'),
  ], 'JAB'),
  'ru': _bank([
    ('КОТ', 'ДЫМ'),
    ('СЛОНЫ', 'МАК'),
    ('ДРУЖБА', 'КОТ'),
    ('КОЛЬЦА', 'ЦВЕТОК'),
    ('ВЕТКА', 'КРУГИ'),
  ], 'МЁД'),
};
