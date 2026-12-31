import 'package:flutter/widgets.dart' show StringCharacters;

/// WW-169 assigns one distinct value per letter. Every occurrence contributes
/// its value, including repeated letters inside a word.
class LetterWeightBoard {
  const LetterWeightBoard({
    required this.minValue,
    required this.maxValue,
    required this.totals,
  });

  final int minValue;
  final int maxValue;
  final Map<String, int> totals;

  Set<String> get letters => {
    for (final word in totals.keys) ...word.characters,
  };

  int? sum(String word, Map<String, int> values) {
    var total = 0;
    for (final letter in word.characters) {
      final value = values[letter];
      if (value == null) return null;
      total += value;
    }
    return total;
  }

  bool accepts(Map<String, int> values) =>
      values.keys.toSet().containsAll(letters) &&
      values.length == letters.length &&
      values.values.every((value) => value >= minValue && value <= maxValue) &&
      values.values.toSet().length == values.length &&
      totals.entries.every((clue) => sum(clue.key, values) == clue.value);

  Iterable<Map<String, int>> solutions() {
    final symbols = letters.toList();

    Iterable<Map<String, int>> fill(int index, Map<String, int> values) sync* {
      if (index == symbols.length) {
        if (accepts(values)) yield values;
        return;
      }

      for (var value = minValue; value <= maxValue; value++) {
        if (values.containsValue(value)) continue;
        final next = {...values, symbols[index]: value};
        final possible = totals.entries.every((clue) {
          final shown = sum(clue.key, next);
          return shown == null || shown == clue.value;
        });
        if (possible) yield* fill(index + 1, next);
      }
    }

    return fill(0, const {});
  }
}

const letterWeightBanks = <String, List<LetterWeightBoard>>{
  'ru': [
    LetterWeightBoard(
      minValue: 1,
      maxValue: 3,
      totals: {'КОК': 7, 'КОТ': 6, 'ТОТ': 5, 'ОКО': 5},
    ),
    LetterWeightBoard(
      minValue: 1,
      maxValue: 4,
      totals: {'ЛЕС': 9, 'ЛЕВ': 8, 'ВЕСЕЛ': 13, 'ВЕС': 6},
    ),
    LetterWeightBoard(
      minValue: 1,
      maxValue: 3,
      totals: {'МАК': 6, 'МАМА': 10, 'КАК': 4},
    ),
    LetterWeightBoard(
      minValue: 1,
      maxValue: 4,
      totals: {'КОТ': 9, 'ОКО': 11, 'КРОТ': 10},
    ),
    LetterWeightBoard(
      minValue: 1,
      maxValue: 5,
      totals: {'СТАРТ': 16, 'ТАРА': 12, 'ТРАКТ': 13},
    ),
  ],
  'en': [
    LetterWeightBoard(
      minValue: 1,
      maxValue: 3,
      totals: {'EYE': 4, 'TEE': 5, 'YET': 6},
    ),
    LetterWeightBoard(
      minValue: 1,
      maxValue: 4,
      totals: {'STAR': 10, 'TART': 13, 'START': 14, 'RAT': 9, 'TAT': 10},
    ),
    LetterWeightBoard(
      minValue: 1,
      maxValue: 3,
      totals: {'MOM': 4, 'MOO': 5, 'MOON': 8},
    ),
    LetterWeightBoard(
      minValue: 1,
      maxValue: 4,
      totals: {'BALL': 11, 'BALLS': 12, 'ALL': 7},
    ),
    LetterWeightBoard(
      minValue: 1,
      maxValue: 5,
      totals: {'PAPER': 12, 'PEEP': 12, 'APPLE': 16},
    ),
  ],
};
