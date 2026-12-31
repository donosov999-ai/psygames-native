import 'package:flutter/widgets.dart' show StringCharacters;

import 'model.dart';

/// The given crossing and one more clue keep the introductory layouts unique.
/// Dot coordinates refer to the cell before the edge, in reading direction.
WordCrosswordBoard _kropki(
  String across,
  Map<int, String> down, {
  required int row,
  required Set<KropkiCrosswordDot> dots,
  required Set<CrosswordCell> given,
}) {
  final layout = WordCrosswordBoard(
    width: across.characters.length,
    height: down.values.first.characters.length,
    words: [across, ...down.values],
    dots: dots,
  );
  final letters = {
    ...layout.placement(across, (row: row, column: 0), down: false),
    for (final entry in down.entries)
      ...layout.placement(entry.value, (row: 0, column: entry.key), down: true),
  };
  return WordCrosswordBoard(
    width: layout.width,
    height: layout.height,
    words: layout.words,
    dots: dots,
    givens: {for (final cell in given) cell: letters[cell]!},
  );
}

const _p0 = (row: 0, column: 1);
const _p1 = (row: 1, column: 1);
const _dots1 = {
  (before: (row: 1, column: 0), down: false, dark: true),
  (before: _p1, down: true, dark: false),
};
const _dots2 = {
  (before: _p1, down: false, dark: false),
  (before: (row: 0, column: 2), down: true, dark: true),
};
const _dots3 = {(before: _p1, down: false, dark: true)};
const _dots4 = {
  (before: _p1, down: false, dark: false),
  (before: (row: 1, column: 3), down: true, dark: true),
  (before: _p0, down: true, dark: false),
};
const _dots5 = {
  (before: (row: 2, column: 2), down: false, dark: false),
  (before: (row: 1, column: 1), down: true, dark: false),
  (before: (row: 2, column: 5), down: true, dark: false),
};

final kropkiCrosswordBanks = <String, List<WordCrosswordBoard>>{
  'en': [
    _kropki('CAT', {1: 'BAR'}, row: 1, dots: _dots1, given: {_p0}),
    _kropki(
      'BRICK',
      {2: 'PIE'},
      row: 1,
      dots: _dots2,
      given: {(row: 0, column: 2)},
    ),
    _kropki(
      'MARKET',
      {2: 'ART'},
      row: 1,
      dots: _dots3,
      given: {(row: 0, column: 2), (row: 1, column: 5)},
    ),
    _kropki(
      'SHARK',
      {1: 'THE', 3: 'ART'},
      row: 1,
      dots: _dots4,
      given: {_p0, (row: 0, column: 3)},
    ),
    _kropki(
      'KITCHEN',
      {1: 'PRISM', 5: 'OCEAN'},
      row: 2,
      dots: _dots5,
      given: {_p0, (row: 0, column: 5)},
    ),
  ],
  'ru': [
    _kropki('КОТ', {1: 'ДОМ'}, row: 1, dots: _dots1, given: {_p0}),
    _kropki(
      'СЛИВА',
      {2: 'ЛИС'},
      row: 1,
      dots: _dots2,
      given: {(row: 0, column: 2)},
    ),
    _kropki(
      'ПАРУСА',
      {2: 'КРОТ'},
      row: 1,
      dots: _dots3,
      given: {(row: 0, column: 2), (row: 1, column: 5)},
    ),
    _kropki(
      'КОШКА',
      {1: 'ДОМ', 3: 'ОКО'},
      row: 1,
      dots: _dots4,
      given: {_p0, (row: 0, column: 3)},
    ),
    _kropki(
      'СНЕГИРИ',
      {1: 'ВЕНЕЦ', 5: 'КАРТА'},
      row: 2,
      dots: _dots5,
      given: {_p0, (row: 0, column: 5)},
    ),
  ],
};
