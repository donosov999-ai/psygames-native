import 'package:flutter/widgets.dart' show StringCharacters;

import 'model.dart';
import 'shaded.dart';

/// A fragment identifies every cell which has a particular completion.
/// A null entry means the key explicitly includes a shaded square.
class FragmentCrosswordBoard extends ShadedCrosswordBoard {
  const FragmentCrosswordBoard({
    required super.height,
    required super.width,
    required super.words,
    required super.givens,
    required this.fragments,
    required this.completions,
  });

  final Set<CrosswordCell> fragments;
  final Set<String?> completions;

  @override
  bool accepts(Map<CrosswordCell, String> filled) {
    if (!super.accepts(filled)) return false;
    for (var row = 0; row < height; row++) {
      for (var column = 0; column < width; column++) {
        final cell = (row: row, column: column);
        if (fragments.contains(cell) != completions.contains(filled[cell])) {
          return false;
        }
      }
    }
    return true;
  }
}

FragmentCrosswordBoard _field(
  String across,
  Map<int, String> down, {
  required int row,
  required Set<String?> matches,
  required Set<CrosswordCell> given,
}) {
  final base = WordCrosswordBoard(
    height: down.values.first.characters.length,
    width: across.characters.length,
    words: [across, ...down.values],
  );
  final letters = {
    ...base.placement(across, (row: row, column: 0), down: false),
    for (final word in down.entries)
      ...base.placement(word.value, (row: 0, column: word.key), down: true),
  };
  return FragmentCrosswordBoard(
    height: base.height,
    width: base.width,
    words: base.words,
    givens: {for (final cell in given) cell: letters[cell]!},
    completions: matches,
    fragments: {
      for (var row = 0; row < base.height; row++)
        for (var column = 0; column < base.width; column++)
          if (matches.contains(letters[(row: row, column: column)]))
            (row: row, column: column),
    },
  );
}

// The visible clue is a vertical stroke. These printed block capitals
// contain that stroke. Each field publishes its own list of completions.
final fragmentCrosswordBanks = <String, List<WordCrosswordBoard>>{
  'en': [
    _field(
      'BELL',
      {1: 'PET'},
      row: 1,
      matches: {'B', 'P', 'R'},
      given: {(row: 0, column: 1)},
    ),
    _field(
      'SHORE',
      {2: 'POT'},
      row: 1,
      matches: {'P', 'R', null},
      given: {(row: 0, column: 2)},
    ),
    _field(
      'FRAME',
      {1: 'ART', 3: 'AMP'},
      row: 1,
      matches: {'F', 'P', 'R'},
      given: {(row: 0, column: 1), (row: 0, column: 3)},
    ),
    _field(
      'PEARL',
      {1: 'SHEEP', 3: 'PERRY'},
      row: 2,
      matches: {'P', 'R', null},
      given: {(row: 0, column: 1), (row: 0, column: 3)},
    ),
    _field(
      'BRANCH',
      {1: 'SCRAP', 4: 'PECKS'},
      row: 2,
      matches: {'B', 'P', 'R', null},
      given: {(row: 0, column: 1), (row: 0, column: 4)},
    ),
  ],
  'ru': [
    _field(
      'ПАР',
      {1: 'РАК'},
      row: 1,
      matches: {'П', 'Р', 'В'},
      given: {(row: 0, column: 1)},
    ),
    _field(
      'ПОРТ',
      {1: 'РОТ'},
      row: 1,
      matches: {'П', 'Р', null},
      given: {(row: 0, column: 1)},
    ),
    _field(
      'РАМКА',
      {1: 'САД', 3: 'ОКО'},
      row: 1,
      matches: {'Р', 'К', 'В'},
      given: {(row: 0, column: 1), (row: 0, column: 3)},
    ),
    _field(
      'ПОЛКА',
      {1: 'СТОЛЫ', 3: 'СОКОЛ'},
      row: 2,
      matches: {'В', 'П', 'К', null},
      given: {(row: 0, column: 1), (row: 0, column: 3)},
    ),
    _field(
      'ВЕРБЛЮД',
      {1: 'СВЕЧА', 5: 'КЛЮЧИ'},
      row: 2,
      matches: {'В', 'Р', 'Ч', null},
      given: {(row: 0, column: 1), (row: 0, column: 5)},
    ),
  ],
};
