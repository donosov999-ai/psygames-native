import 'package:flutter/widgets.dart' show StringCharacters;

/// WW-054 and WW-167 both allow returning to a cell after leaving it.
/// Every individual step moves to one of the eight different neighbours.
class LetterWalkBoard {
  const LetterWalkBoard(this.rows, this.words);

  final List<String> rows;
  final List<String> words;

  int get width => rows.first.characters.length;
  int get cellCount => width * rows.length;

  String given(int index) =>
      rows[index ~/ width].characters.elementAt(index % width);

  Iterable<int> get blanks =>
      Iterable<int>.generate(cellCount).where((index) => given(index) == '.');

  List<String> get options =>
      {for (final word in words) ...word.characters}.toList()..sort();

  List<int>? findWord(String word, Map<int, String> entries) {
    final letters = word.characters.toList();
    if (letters.isEmpty) return null;
    final cells = [
      for (var index = 0; index < cellCount; index++)
        entries[index] ?? given(index),
    ];
    final misses = <(int, int)>{};

    List<int>? walk(int cell, int position) {
      if (cells[cell] != letters[position]) return null;
      if (position == letters.length - 1) return [cell];
      if (!misses.add((cell, position))) return null;
      final x = cell % width;
      final y = cell ~/ width;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx;
          final ny = y + dy;
          if ((dy == 0 && dx == 0) ||
              nx < 0 ||
              nx >= width ||
              ny < 0 ||
              ny >= rows.length) {
            continue;
          }
          final suffix = walk(ny * width + nx, position + 1);
          if (suffix != null) return [cell, ...suffix];
        }
      }
      return null;
    }

    for (var start = 0; start < cellCount; start++) {
      final path = walk(start, 0);
      if (path != null) return path;
    }
    return null;
  }

  bool accepts(Map<int, String> entries) {
    final empty = blanks.toSet();
    if (entries.length != empty.length ||
        !entries.keys.every(empty.contains) ||
        !entries.values.every(options.contains)) {
      return false;
    }
    return words.every((word) => findWord(word, entries) != null);
  }

  Iterable<Map<int, String>> solutions() {
    final cells = blanks.toList();
    final letters = options;
    Iterable<Map<int, String>> fill(int index, Map<int, String> entries) sync* {
      if (index == cells.length) {
        if (accepts(entries)) yield entries;
        return;
      }
      for (final letter in letters) {
        yield* fill(index + 1, {...entries, cells[index]: letter});
      }
    }

    return fill(0, const {});
  }
}

const letterWalkBanks = <String, Map<String, List<LetterWalkBoard>>>{
  'boggle': {
    'ru': [
      LetterWalkBoard(['ТЦБ', 'ПВА', 'РА.'], ['МАМА', 'МАМ']),
      LetterWalkBoard(['А.Н', 'АКА', 'ЮЖЩ'], ['АННА', 'АН']),
      LetterWalkBoard(['Т..', 'ТУК', 'ЭЩЮ'], ['КОТ', 'ТОК', 'КРОТ']),
      LetterWalkBoard(['..ОТ', 'МШОШ', 'ТТОР', 'ВМЯМ'], ['ТОРТ', 'РОТ', 'ТОР']),
      LetterWalkBoard(
        ['ЭАЛА', 'АЛЛ.', 'МЕД.', 'ЗХ.Т'],
        ['ЛАМА', 'МАЛ', 'ЛАМПА'],
      ),
    ],
    'en': [
      LetterWalkBoard(['P.M', 'MMQ', 'EVY'], ['MAMA', 'AM']),
      LetterWalkBoard(['A.Z', 'BLA', 'AAB'], ['BALL', 'LAB']),
      LetterWalkBoard(['TX.', 'AC.', 'RRA'], ['STAR', 'ART', 'TAR']),
      LetterWalkBoard(
        ['YATN', 'MTIS', 'BIIE', 'CT..'],
        ['MINT', 'TIN', 'TIME'],
      ),
      LetterWalkBoard(
        ['BORF', 'PPLH', '.P.B', '.LAD'],
        ['LOOP', 'POOL', 'POLL'],
      ),
    ],
  },
  'cocktail': {
    'ru': [
      LetterWalkBoard(['.ОП', 'УЗД', 'РЯЮ'], ['ДОМ', 'ДОМУ']),
      LetterWalkBoard(['ОРС', 'ССА', 'А.З'], ['КАССА', 'АС']),
      LetterWalkBoard(['СИС', '.И.', 'АНП'], ['ЛИСА', 'ЛИС', 'СИЛА']),
      LetterWalkBoard(
        ['ДИ.Е', 'ЮКРА', 'НКРТ', '.РКС'],
        ['ПАРК', 'КРАП', 'РАК'],
      ),
      LetterWalkBoard(
        ['ЖА.Л', '.БМА', 'ЧНМХ', 'УМ.Х'],
        ['ВАННА', 'ВАМ', 'МАМА'],
      ),
    ],
    'en': [
      LetterWalkBoard(['CAU', 'R.O', 'ACA'], ['CAT', 'ACT']),
      LetterWalkBoard(['AJA', 'S.P', 'AYI'], ['PAPA', 'APP']),
      LetterWalkBoard(['.NG', 'RN.', 'IRC'], ['RING', 'GRIN', 'RIG']),
      LetterWalkBoard(
        ['RRF.', 'POOP', 'SDOH', 'HKE.'],
        ['ROPE', 'PORE', 'PRO'],
      ),
      LetterWalkBoard(
        ['..D.', 'VQEN', 'OVEI', 'VTDC'],
        ['SEED', 'DEED', 'SEES'],
      ),
    ],
  },
};
