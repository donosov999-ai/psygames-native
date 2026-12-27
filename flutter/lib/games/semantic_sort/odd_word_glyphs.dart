/// Each entry lists the seven rows of a five-column game glyph.
/// The painter and the rule use these same rows rather than a system font.
const _b = [30, 17, 17, 30, 17, 17, 30];
const _c = [15, 16, 16, 16, 16, 16, 15];
const _e = [31, 16, 16, 30, 16, 16, 31];
const _h = [17, 17, 17, 31, 17, 17, 17];
const _k = [17, 18, 20, 24, 20, 18, 17];
const _o = [14, 17, 17, 17, 17, 17, 14];
const _x = [17, 17, 10, 4, 10, 17, 17];
const _a = [14, 17, 17, 31, 17, 17, 17];
const _p = [30, 17, 17, 30, 16, 16, 16];
const _m = [17, 27, 21, 21, 17, 17, 17];
const _t = [31, 4, 4, 4, 4, 4, 4];

const oddWordGlyphs = <String, List<int>>{
  'A': _a,
  'B': _b,
  'C': _c,
  'D': [30, 17, 17, 17, 17, 17, 30],
  'E': _e,
  'F': [31, 16, 16, 30, 16, 16, 16],
  'H': _h,
  'I': [31, 4, 4, 4, 4, 4, 31],
  'K': _k,
  'L': [16, 16, 16, 16, 16, 16, 31],
  'M': _m,
  'O': _o,
  'P': _p,
  'R': [30, 17, 17, 30, 20, 18, 17],
  'T': _t,
  'V': [17, 17, 17, 17, 17, 10, 4],
  'X': _x,
  'А': _a,
  'В': _b,
  'Д': [14, 10, 10, 10, 10, 31, 17],
  'Е': _e,
  'Ж': [21, 21, 14, 4, 14, 21, 21],
  'З': [30, 1, 1, 14, 1, 1, 30],
  'К': _k,
  'Л': [7, 9, 9, 9, 9, 9, 17],
  'М': _m,
  'Н': _h,
  'О': _o,
  'П': [31, 17, 17, 17, 17, 17, 17],
  'Р': _p,
  'С': _c,
  'Т': _t,
  'Х': _x,
  'Ш': [21, 21, 21, 21, 21, 21, 31],
};

bool hasHorizontalGlyphSymmetry(String word) {
  if (word.isEmpty) return false;
  for (final letter in word.split('')) {
    final rows = oddWordGlyphs[letter];
    if (rows == null) return false;
    for (var i = 0; i < rows.length ~/ 2; i++) {
      if (rows[i] != rows[rows.length - 1 - i]) return false;
    }
  }
  return true;
}

class OddWordRound {
  const OddWordRound(this.words, {this.showAxis = false});

  final List<String> words;
  final bool showAxis;

  bool accepts(String word) =>
      words.contains(word) &&
      word.split('').every(oddWordGlyphs.containsKey) &&
      !hasHorizontalGlyphSymmetry(word);
}

const oddWordBoards = [
  OddWordRound(['CODE', 'DEED', 'TOOT', 'DICE'], showAxis: true),
  OddWordRound(['BEE', 'BED', 'BIT', 'ICE'], showAxis: true),
  OddWordRound(['ECHO', 'COOK', 'TOOT', 'BOOK']),
  OddWordRound(['BIDE', 'DICE', 'HELL', 'HIDE']),
  OddWordRound(['HOOD', 'HOOK', 'KICK', 'ROCK', 'HICK']),
  OddWordRound(['CHICK', 'CHECK', 'CLICK', 'CHOICE', 'COOKIE']),
  OddWordRound(['BOX', 'FOX', 'COB', 'BOB', 'DID']),
  OddWordRound(['DECODE', 'DIODE', 'CHOICE', 'DECK', 'LEVEL']),
  OddWordRound(['BEE', 'CODE', 'CIVIC', 'DICE', 'HOOD', 'KICK']),
  OddWordRound(['COOKIE', 'CHOKE', 'BOOK', 'CHECK', 'CLOCK', 'DEED']),
];

const russianOddWordBoards = [
  OddWordRound(['СОН', 'НОС', 'ТОТ', 'ВЕК'], showAxis: true),
  OddWordRound(['СОК', 'КОК', 'ЛЕС', 'ЗОВ'], showAxis: true),
  OddWordRound(['ОКНО', 'ВОСК', 'СЕНО', 'ШАР']),
  OddWordRound(['ВЕНОК', 'СОВОК', 'ШАЛАШ', 'КЕКС']),
  OddWordRound(['НОЖ', 'КОТ', 'СОН', 'ЖЕ', 'СНЕЖОК']),
  OddWordRound(['ВОЗ', 'ЗОВ', 'ВОСК', 'ОКНО', 'ДОВОД']),
  OddWordRound(['СЕНО', 'НОС', 'ВЕК', 'РОТОР', 'СОВОК']),
  OddWordRound(['ОКО', 'СОК', 'КЕКС', 'ВЕНОК', 'КАЗАК']),
  OddWordRound(['СНЕЖОК', 'СЕНО', 'ВОСК', 'НОЖ', 'ПОТОП', 'ОКНО']),
  OddWordRound(['КЕКС', 'СОВОК', 'НОС', 'КОК', 'СОН', 'ДЕД']),
];
