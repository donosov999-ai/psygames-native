import 'package:flutter/widgets.dart' show StringCharacters;

typedef SharedLettersClue = ({int from, int to, int count});

int sharedLetterCount(String first, String second) {
  final remaining = <String, int>{};
  for (final letter in first.characters) {
    remaining.update(letter, (count) => count + 1, ifAbsent: () => 1);
  }
  var total = 0;
  for (final letter in second.characters) {
    final count = remaining[letter] ?? 0;
    if (count == 0) continue;
    remaining[letter] = count - 1;
    total++;
  }
  return total;
}

class CommonLettersBoard {
  const CommonLettersBoard(this.words, this.clues);

  final List<String> words;
  final List<SharedLettersClue> clues;

  bool matches(SharedLettersClue clue, Map<int, String> entries) {
    final first = entries[clue.from];
    final second = entries[clue.to];
    return first == null ||
        second == null ||
        sharedLetterCount(first, second) == clue.count;
  }

  bool accepts(Map<int, String> entries) =>
      entries.length == words.length &&
      entries.keys.every((index) => index >= 0 && index < words.length) &&
      entries.values.every(words.contains) &&
      entries.values.toSet().length == words.length &&
      clues.every((clue) => matches(clue, entries));

  Iterable<Map<int, String>> solutions() => _fill(0, const {});

  Iterable<Map<int, String>> _fill(int index, Map<int, String> entries) sync* {
    if (index == words.length) {
      if (accepts(entries)) yield entries;
      return;
    }
    for (final word in words) {
      if (entries.containsValue(word)) continue;
      final next = {...entries, index: word};
      if (clues.every((clue) => matches(clue, next))) {
        yield* _fill(index + 1, next);
      }
    }
  }
}

const commonLettersBanks = <String, List<CommonLettersBoard>>{
  'ru': [
    CommonLettersBoard(
      ['КАРКАС', 'КРОМКА', 'ПАРУС'],
      [
        (from: 0, to: 1, count: 2),
        (from: 1, to: 2, count: 4),
        (from: 2, to: 0, count: 3),
      ],
    ),
    CommonLettersBoard(
      ['КАРНАВАЛ', 'РАКЕТА', 'ТОК'],
      [
        (from: 0, to: 1, count: 1),
        (from: 1, to: 2, count: 2),
        (from: 2, to: 0, count: 4),
      ],
    ),
    CommonLettersBoard(
      ['БАНКА', 'БАРХАН', 'ВОКЗАЛ', 'КАРЕТА'],
      [
        (from: 0, to: 1, count: 4),
        (from: 1, to: 2, count: 3),
        (from: 2, to: 3, count: 2),
        (from: 3, to: 0, count: 1),
        (from: 0, to: 2, count: 3),
      ],
    ),
    CommonLettersBoard(
      ['КАТЕР', 'КИТ', 'МАЙКА', 'РАМА'],
      [
        (from: 0, to: 1, count: 2),
        (from: 1, to: 2, count: 1),
        (from: 2, to: 3, count: 3),
        (from: 3, to: 0, count: 2),
        (from: 0, to: 2, count: 2),
      ],
    ),
    CommonLettersBoard(
      ['БАЛКА', 'КАНАТ', 'КОРКА', 'ЛИПА'],
      [
        (from: 0, to: 1, count: 2),
        (from: 1, to: 2, count: 3),
        (from: 2, to: 3, count: 2),
        (from: 3, to: 0, count: 1),
        (from: 0, to: 2, count: 1),
      ],
    ),
  ],
  'en': [
    CommonLettersBoard(
      ['ARROW', 'BEARD', 'MEDAL'],
      [
        (from: 0, to: 1, count: 3),
        (from: 1, to: 2, count: 2),
        (from: 2, to: 0, count: 1),
      ],
    ),
    CommonLettersBoard(
      ['BALLOON', 'MAPS', 'PANEL'],
      [
        (from: 0, to: 1, count: 3),
        (from: 1, to: 2, count: 1),
        (from: 2, to: 0, count: 2),
      ],
    ),
    CommonLettersBoard(
      ['CAR', 'PALACE', 'PLANE', 'RAIL'],
      [
        (from: 0, to: 1, count: 1),
        (from: 1, to: 2, count: 2),
        (from: 2, to: 3, count: 2),
        (from: 3, to: 0, count: 4),
        (from: 0, to: 2, count: 2),
      ],
    ),
    CommonLettersBoard(
      ['BATTLE', 'CAST', 'MONDAY', 'RAINBOW'],
      [
        (from: 0, to: 1, count: 1),
        (from: 1, to: 2, count: 3),
        (from: 2, to: 3, count: 1),
        (from: 3, to: 0, count: 2),
        (from: 0, to: 2, count: 2),
      ],
    ),
    CommonLettersBoard(
      ['BOTTLE', 'BRAIN', 'STARE', 'TEACH'],
      [
        (from: 0, to: 1, count: 2),
        (from: 1, to: 2, count: 1),
        (from: 2, to: 3, count: 2),
        (from: 3, to: 0, count: 3),
        (from: 0, to: 2, count: 2),
      ],
    ),
  ],
};
