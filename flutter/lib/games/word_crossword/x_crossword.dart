import 'package:flutter/widgets.dart' show StringCharacters;

import 'model.dart';
import 'shaded.dart';

class XCrosswordBoard extends ShadedCrosswordBoard {
  const XCrosswordBoard({
    required super.height,
    required super.width,
    required super.words,
    required super.givens,
    required this.targetLetter,
    required this.rows,
    required this.columns,
    required this.shadeCount,
  });

  final String targetLetter;
  final List<int> rows;
  final List<int> columns;
  final int shadeCount;

  @override
  bool accepts(Map<CrosswordCell, String> filled) {
    if (height * width - filled.length != shadeCount ||
        !super.accepts(filled)) {
      return false;
    }
    final rowHits = List<int>.filled(height, 0);
    final columnHits = List<int>.filled(width, 0);
    for (final entry in filled.entries) {
      if (entry.value != targetLetter) continue;
      rowHits[entry.key.row]++;
      columnHits[entry.key.column]++;
    }
    return rows.indexed.every((entry) => rowHits[entry.$1] == entry.$2) &&
        columns.indexed.every((entry) => columnHits[entry.$1] == entry.$2);
  }

  @override
  int get expectedShades => shadeCount;
}

XCrosswordBoard _board(
  String across,
  Map<int, String> down, {
  required int row,
  required String target,
  required Set<CrosswordCell> given,
}) {
  final width = across.characters.length;
  final height = down.values.first.characters.length;
  final entries = WordCrosswordBoard(
    height: height,
    width: width,
    words: [across, ...down.values],
  );
  final filled = {
    ...entries.placement(across, (row: row, column: 0), down: false),
    for (final word in down.entries)
      ...entries.placement(word.value, (row: 0, column: word.key), down: true),
  };
  return XCrosswordBoard(
    width: width,
    height: height,
    words: entries.words,
    givens: {for (final cell in given) cell: filled[cell]!},
    shadeCount: height * width - filled.length,
    targetLetter: target,
    rows: [
      for (var row = 0; row < height; row++)
        filled.entries
            .where((e) => e.key.row == row && e.value == target)
            .length,
    ],
    columns: [
      for (var column = 0; column < width; column++)
        filled.entries
            .where((e) => e.key.column == column && e.value == target)
            .length,
    ],
  );
}

final xCrosswordBanks = <String, List<WordCrosswordBoard>>{
  'en': [
    _board(
      'BOX',
      {1: 'FOX'},
      row: 1,
      target: 'X',
      given: {(row: 0, column: 1)},
    ),
    _board(
      'MIXER',
      {2: 'AXE'},
      row: 1,
      target: 'X',
      given: {(row: 0, column: 2)},
    ),
    _board(
      'EXTRA',
      {1: 'AXLES', 3: 'BRICK'},
      row: 1,
      target: 'X',
      given: {(row: 0, column: 1), (row: 0, column: 3)},
    ),
    _board(
      'PIXEL',
      {2: 'TAXIS', 4: 'ALLOY'},
      row: 2,
      target: 'X',
      given: {(row: 0, column: 2), (row: 0, column: 4)},
    ),
    _board(
      'EXAMPLE',
      {1: 'TAXIS', 5: 'ALLOY'},
      row: 2,
      target: 'X',
      given: {(row: 0, column: 1), (row: 0, column: 5)},
    ),
  ],
  'ru': [
    _board(
      'ЭХО',
      {1: 'УХО'},
      row: 1,
      target: 'Х',
      given: {(row: 0, column: 1)},
    ),
    _board(
      'САХАР',
      {2: 'УХО'},
      row: 1,
      target: 'Х',
      given: {(row: 0, column: 2)},
    ),
    _board(
      'ХОЛОД',
      {1: 'ВОРОН', 3: 'СОКОЛ'},
      row: 1,
      target: 'Х',
      given: {(row: 0, column: 1), (row: 0, column: 3)},
    ),
    _board(
      'ЗАХОД',
      {2: 'ПИХТА', 4: 'САДИК'},
      row: 2,
      target: 'Х',
      given: {(row: 0, column: 2), (row: 0, column: 4)},
    ),
    _board(
      'ХОЗЯЙКА',
      {1: 'СЛОВО', 5: 'ПИКЕТ'},
      row: 2,
      target: 'Х',
      given: {(row: 0, column: 1), (row: 0, column: 5)},
    ),
  ],
};
