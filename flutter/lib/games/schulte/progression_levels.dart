import 'model.dart' show schulteScriptById;
import 'progression.dart';
import 'progression_text.dart';

const progressionLastLevel = 58;
const progressionFirstLevel = 19;

const _arabic = 'ابتثجحخدذرزسشصضطظعغفقكلمنهوي';
const _katakana = 'アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン';
const _hangul = '가나다라마바사아자차카타파하거너더러머버서어저처커터퍼허고노도로모보소오조초코토포호';
const _latin = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
const _nativeLatin = {
  'en': _latin,
  'es': 'ABCDEFGHIJKLMNÑOPQRSTUVWXYZÁÉÍÓÚÜ',
  'de': 'ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜẞ',
  'pt': 'ABCDEFGHIJKLMNOPQRSTUVWXYZÁÂÃÀÇÉÊÍÓÔÕÚÜ',
  'fr': 'ABCDEFGHIJKLMNOPQRSTUVWXYZÀÂÆÇÉÈÊËÎÏÔŒÙÛÜŸ',
  'it': 'ABCDEFGHIJKLMNOPQRSTUVWXYZÀÈÉÌÒÙ',
};

const progressionScripts = [
  'latin',
  'cyrillic',
  'greek',
  'devanagari',
  'hiragana',
  'hanzi',
  'arabic',
  'katakana',
  'hangul',
];

String progressionAlphabet(String id) => switch (id) {
  'arabic' => _arabic,
  'katakana' => _katakana,
  'hangul' => _hangul,
  _ => schulteScriptById(id).chars,
};

Sign _glyph(Object value) => (glyph: '$value', picture: null);
Sign _picture(int index) => (glyph: '', picture: index);

SequenceRow _numbers(
  int count, {
  int step = 1,
  bool backward = false,
  RowHint hint = RowHint.target,
}) => _values(
  List.generate(count, (i) => 1 + i * step),
  backward: backward,
  hint: hint,
);

SequenceRow _values(
  Iterable<Object> values, {
  bool backward = false,
  RowHint hint = RowHint.target,
}) => SequenceRow(
  values.map(_glyph).toList(),
  direction: backward ? RowDirection.backward : RowDirection.forward,
  hint: hint,
);

SequenceRow _letters(
  String chars,
  int count, {
  RowHint hint = RowHint.target,
}) => _values(chars.runes.take(count).map(String.fromCharCode), hint: hint);
SequenceRow _pictures(int count) => SequenceRow(List.generate(count, _picture));
SequenceLevel _pair(int side, String a, {String? b}) {
  final cells = side * side;
  return SequenceLevel(side, [
    b == null ? _numbers((cells + 1) ~/ 2) : _letters(a, (cells + 1) ~/ 2),
    _letters(b ?? a, cells ~/ 2),
  ]);
}

SequenceLevel _four(
  String first,
  String second, {
  bool reverse = false,
  int shuffle = 0,
}) => SequenceLevel(
  6,
  [
    _numbers(9),
    _numbers(9, backward: true),
    _letters(progressionAlphabet(first), 9),
    SequenceRow(
      _letters(progressionAlphabet(second), 9).signs,
      direction: RowDirection.backward,
    ),
  ],
  shuffleEvery: shuffle,
  reverseRowAfterFour: reverse,
);

const _decimalForms = ['١٢٣٤٥٦٧٨٩', '一二三四五六七八九'];
const _roman = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX'];

List<String> pictureNames() =>
    SchulteProgressionText.get('schultePictureNames').split('|');

SequenceLevel? progressionLevel(
  int level, {
  String locale = 'en',
  String first = 'latin',
  String second = 'cyrillic',
  List<String>? localizedPictures,
}) {
  if (level < progressionFirstLevel || level > progressionLastLevel) {
    return null;
  }
  final latin = _nativeLatin[locale] ?? _latin;
  if (level <= 24) {
    final side = 8 + (level - 19) % 3;
    return SequenceLevel(side, [_numbers(side * side, backward: level >= 22)]);
  }
  if (level <= 30) {
    const cyrillic = 'cyrillic', greek = 'greek';
    final ru = progressionAlphabet(cyrillic);
    return switch (level) {
      25 => _pair(5, ru, b: latin),
      26 => _pair(6, ru, b: latin),
      27 => SequenceLevel(5, [
        _numbers(9),
        _letters(ru, 8),
        _letters(latin, 8),
      ]),
      28 => SequenceLevel(6, [
        _numbers(12),
        _letters(ru, 12),
        _letters(latin, 12),
      ]),
      29 => SequenceLevel(5, [
        _numbers(9),
        _letters(latin, 8),
        _letters(progressionAlphabet(greek), 8),
      ]),
      _ => SequenceLevel(6, [
        _numbers(9),
        _letters(ru, 9),
        _letters(latin, 9),
        _letters(progressionAlphabet(greek), 9),
      ]),
    };
  }
  if (level <= 36) {
    const sides = [6, 6, 7, 8, 9, 10];
    const intervals = [5, 2, 2, 1, 1, 1];
    final side = sides[level - 31];
    return SequenceLevel(side, [
      _numbers(side * side),
    ], shuffleEvery: intervals[level - 31]);
  }
  if (level <= 46) {
    final chars = [
      _arabic,
      progressionAlphabet('hiragana'),
      progressionAlphabet('hanzi'),
      progressionAlphabet('devanagari'),
      _hangul,
    ][(level - 37) ~/ 2];
    if (level.isOdd) return SequenceLevel(5, [_letters(chars, 25)]);
    if (level == 40) {
      return SequenceLevel(6, [
        _numbers(12),
        _letters(chars, 12),
        _letters(_katakana, 12),
      ]);
    }
    return _pair(6, chars);
  }
  if (level <= 48) {
    final marks = latin.runes
        .where((rune) => rune > 127)
        .map(String.fromCharCode)
        .toList();
    if (marks.isEmpty) {
      marks.addAll(['Á', 'Ä', 'Ç', 'É', 'Ñ', 'Ö', 'Ü']);
    }
    final selected = level == 47
        ? _latin
        : <String>[
            ...marks,
            ..._latin.runes.map(String.fromCharCode),
          ].take(25).join();
    return SequenceLevel(5, [_letters(selected, 25)]);
  }
  return switch (level) {
    49 => SequenceLevel(5, [_pictures(25)]),
    50 => SequenceLevel(6, [
      _numbers(9),
      _letters(progressionAlphabet('cyrillic'), 9),
      _letters(latin, 9),
      _pictures(9),
    ]),
    51 => _four(first, second),
    52 => SequenceLevel(6, [
      _numbers(9),
      for (final form in _decimalForms)
        _letters(form, 9, hint: RowHint.equivalent),
      _values(_roman, hint: RowHint.equivalent),
    ]),
    53 => _pictureLetters(localizedPictures ?? pictureNames()),
    54 => _four(first, second, reverse: true),
    55 => _four(first, second, shuffle: 4),
    _ => _sums(level),
  };
}

SequenceLevel _pictureLetters(List<String> names) {
  final initials = <String, int>{};
  for (var i = 0; i < names.length && initials.length < 12; i++) {
    final initial = String.fromCharCode(names[i].runes.first).toUpperCase();
    initials.putIfAbsent(initial, () => i);
  }
  return SequenceLevel(6, [
    _numbers(12),
    _values(initials.keys),
    SequenceRow(initials.values.map(_picture).toList(), hint: RowHint.initial),
  ]);
}

SequenceLevel _sums(int level) {
  final first = List.generate(9, (i) => 1 + i * (level == 56 ? 1 : 2));
  final second = switch (level) {
    56 => [2, 3, 1, 5, 6, 4, 8, 9, 7],
    57 => List.generate(9, (i) => i + 1),
    _ => List.generate(9, (i) => 1 << i),
  };
  return SequenceLevel(6, [
    _values(first, hint: level == 56 ? RowHint.target : RowHint.stepTwo),
    _values(
      second,
      hint: level == 56
          ? RowHint.target
          : level == 57
          ? RowHint.stepOne
          : RowHint.doubleValue,
    ),
    _values(List.generate(9, (i) => first[i] + second[i]), hint: RowHint.sum),
    _pictures(9),
  ]);
}
