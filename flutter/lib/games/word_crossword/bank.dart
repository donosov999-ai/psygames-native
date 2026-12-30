import 'package:flutter/widgets.dart' show StringCharacters;

import 'model.dart';

typedef _CrosswordWord = ({String text, int row, int column, bool down});

Map<CrosswordCell, String> _filled(List<_CrosswordWord> layout) => {
  for (final entry in layout)
    for (final (i, letter) in entry.text.characters.indexed)
      (
        row: entry.row + (entry.down ? i : 0),
        column: entry.column + (entry.down ? 0 : i),
      ): letter,
};

WordCrosswordBoard _diagram(String across, Map<int, String> down) {
  final height = down.values.first.characters.length;
  final width = across.characters.length;
  final mid = height ~/ 2;
  final words = [
    (text: across, row: mid, column: 0, down: false),
    for (final entry in down.entries)
      (text: entry.value, row: 0, column: entry.key, down: true),
  ];
  return WordCrosswordBoard(
    height: height,
    width: width,
    words: [for (final word in words) word.text],
    rotational: true,
    clues: {
      for (final word in words)
        (
          start: (row: word.row, column: word.column),
          down: word.down,
          length: word.text.characters.length,
        ),
    },
  );
}

WordCrosswordBoard _scrabble(
  int width,
  int height,
  List<_CrosswordWord> layout,
  Set<CrosswordCell> hidden,
) {
  return WordCrosswordBoard(
    height: height,
    width: width,
    words: [for (final word in layout) word.text],
    givens: _filled(layout)..removeWhere((cell, _) => hidden.contains(cell)),
  );
}

final diagramlessBanks = <String, List<WordCrosswordBoard>>{
  'ru': [
    _diagram('СОКОЛ', {2: 'ОКО'}),
    _diagram('ПОЕЗД', {2: 'ЛЕС'}),
    _diagram('ЛИМОН', {1: 'ЛИС', 3: 'СОН'}),
    _diagram('БЕЛКА', {1: 'МЕЛ', 3: 'АКТ'}),
    _diagram('ВОКЗАЛЫ', {1: 'ДРОЗД', 5: 'ПОЛКА'}),
  ],
  'en': [
    _diagram('PLANT', {2: 'CAT'}),
    _diagram('CLOUD', {2: 'BOX'}),
    _diagram('TIGER', {1: 'PIN', 3: 'BED'}),
    _diagram('SNAKE', {1: 'ANT', 3: 'SKY'}),
    _diagram('FLOWERS', {1: 'ALLEY', 5: 'ARRAY'}),
  ],
};

WordCrosswordBoard _cross(
  String across,
  Map<int, String> down,
  Set<CrosswordCell> hidden,
) {
  final width = across.characters.length;
  final height = down.values.first.characters.length;
  final row = height ~/ 2;
  return _scrabble(width, height, [
    (text: across, row: row, column: 0, down: false),
    for (final entry in down.entries)
      (text: entry.value, row: 0, column: entry.key, down: true),
  ], hidden);
}

final scrabbleBanks = <String, List<WordCrosswordBoard>>{
  'ru': [
    _cross('ГОЛОС', {1: 'ДОМ'}, {(row: 1, column: 1)}),
    _cross('ПЕСОК', {2: 'УСЫ'}, {(row: 1, column: 2), (row: 2, column: 2)}),
    _cross(
      'МЕЧТА',
      {1: 'ЛЕВ', 3: 'ЭТА'},
      {(row: 0, column: 1), (row: 1, column: 3)},
    ),
    _cross(
      'ПЛИТА',
      {1: 'ЗЛО', 3: 'ЭТА'},
      {(row: 1, column: 1), (row: 1, column: 3)},
    ),
    _cross(
      'СТРЕКОЗА',
      {1: 'СЕТКА', 5: 'ДРОЗД'},
      {(row: 2, column: 1), (row: 2, column: 5), (row: 3, column: 5)},
    ),
  ],
  'en': [
    _cross('CANDY', {1: 'RAT'}, {(row: 1, column: 1)}),
    _cross('SHELL', {2: 'PET'}, {(row: 1, column: 2), (row: 2, column: 2)}),
    _cross(
      'GRAPE',
      {1: 'ART', 3: 'SPA'},
      {(row: 0, column: 1), (row: 1, column: 3)},
    ),
    _cross(
      'WATER',
      {1: 'CAN', 3: 'HEN'},
      {(row: 1, column: 1), (row: 1, column: 3)},
    ),
    _cross(
      'MORNING',
      {1: 'BROOM', 5: 'DUNES'},
      {(row: 2, column: 1), (row: 2, column: 5), (row: 3, column: 5)},
    ),
  ],
};
