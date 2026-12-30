import 'package:flutter/widgets.dart' show StringCharacters;

import 'board.dart';

typedef WordSearchPlacement = ({List<int> cells, Map<int, String> letters});

/// A straight word may share a blank with another word. The blank belongs to
/// the board and therefore has a single value throughout all placements.
class RestoreWordSearchBoard extends WordSearchBoard {
  const RestoreWordSearchBoard(super.rows, super.words) : super(stride: 1);

  Iterable<WordSearchPlacement> placements(String word) sync* {
    if (!words.contains(word)) return;
    final letters = word.characters.toList();
    for (var y = 0; y < rows.length; y++) {
      for (var x = 0; x < width; x++) {
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            final endX = x + dx * (letters.length - 1);
            final endY = y + dy * (letters.length - 1);
            if (endX < 0 || endX >= width || endY < 0 || endY >= rows.length) {
              continue;
            }
            final cells = [
              for (var i = 0; i < letters.length; i++)
                (y + dy * i) * width + x + dx * i,
            ];
            final assignments = <int, String>{};
            var matches = true;
            for (final (i, index) in cells.indexed) {
              final given = letter(index);
              if (given == '.') {
                assignments[index] = letters[i];
              } else if (given != letters[i]) {
                matches = false;
                break;
              }
            }
            if (matches) yield (cells: cells, letters: assignments);
          }
        }
      }
    }
  }

  @override
  Iterable<List<int>> pathsWith(String word, Map<int, String> filled) =>
      placements(word)
          .where(
            (option) => option.letters.entries.every(
              (letter) => filled[letter.key] == letter.value,
            ),
          )
          .map((option) => option.cells);

  /// Enumerates whole-board solutions, pruning contradictory intersecting
  /// words instead of accepting individually solvable paths.
  Iterable<Map<int, String>> solutions() {
    final options = words.map((word) => placements(word).toList()).toList()
      ..sort((a, b) => a.length.compareTo(b.length));
    return _combine(options, 0, const {});
  }

  Iterable<Map<int, String>> _combine(
    List<List<WordSearchPlacement>> options,
    int index,
    Map<int, String> letters,
  ) sync* {
    if (index == options.length) {
      yield letters;
      return;
    }
    for (final placement in options[index]) {
      if (placement.letters.entries.every(
        (letter) =>
            !letters.containsKey(letter.key) ||
            letters[letter.key] == letter.value,
      )) {
        yield* _combine(options, index + 1, {...letters, ...placement.letters});
      }
    }
  }
}

const restoreWordSearchBanks = <String, List<RestoreWordSearchBoard>>{
  'en': [
    RestoreWordSearchBoard(
      ['EKIGD', 'ZDHYC', 'SOYJH', 'EC.TE', 'GYBAR'],
      ['CAT', 'BAY'],
    ),
    RestoreWordSearchBoard(
      ['QAEFI', 'QQNZC', 'GKGWI', 'EX.NK', 'WRDRK'],
      ['DOG', 'ROW'],
    ),
    RestoreWordSearchBoard(
      ['PTSSN', 'REE.T', 'GAXAL', 'QUCTJ', 'JPOSO'],
      ['STAR', 'TREE'],
    ),
    RestoreWordSearchBoard(
      ['OOGWD', 'EK.LU', 'R.VGE', 'ELZRR', 'EWGCW'],
      ['WAVE', 'LAKE'],
    ),
    RestoreWordSearchBoard(
      ['XXDZE', 'SCUNG', 'KI.VV', 'CTLPH', '.YCEE'],
      ['STONE', 'CLOUD'],
    ),
  ],
  'ru': [
    RestoreWordSearchBoard(
      ['МАИИЗ', 'К.ТЩЧ', 'КЩДКГ', 'ДГМЮС', 'ЭТОУЗ'],
      ['КОТ', 'ДОМ'],
    ),
    RestoreWordSearchBoard(
      ['ЯРХОЩ', 'ЮУЮСМ', 'ЗЦЦ.Я', 'СЯЛЛУ', 'ГЗЭМЖ'],
      ['ЛЕС', 'МЕЛ'],
    ),
    RestoreWordSearchBoard(
      ['УЦКТЖ', 'ЕТЛСЩ', 'ЩФ.АД', 'СВВНС', 'АОККО'],
      ['ВОЛК', 'СОВА'],
    ),
    RestoreWordSearchBoard(
      ['ДШРАЩ', '.ДЕКГ', '.ЧХЛГ', 'КАЭОЗ', 'АЦАЩН'],
      ['РЕКА', 'КЕДР'],
    ),
    RestoreWordSearchBoard(
      ['ВОЛ.А', 'СМЛОА', 'ЮЖШМЭ', 'КАДИН', 'ШБЮ.Б'],
      ['ЛИМОН', 'ВОЛНА'],
    ),
  ],
};
