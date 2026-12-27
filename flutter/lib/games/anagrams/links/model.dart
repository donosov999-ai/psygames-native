/// Authored exercises, independent of the external competition bank.
enum WordLink { anagram, substitution }

class WordLinkPuzzle {
  const WordLinkPuzzle(this.id, this.words, {this.clueCount = 1});
  final String id;
  final int clueCount;

  /// Leading words are fixed clues. Edges alternate between the two rules.
  final List<String> words;

  bool accepts(List<String?> placed) {
    if (placed.length != words.length ||
        placed.toSet().length != words.length ||
        !placed.every(words.contains)) {
      return false;
    }
    for (var i = 0; i < clueCount; i++) {
      if (placed[i] != words[i]) return false;
    }
    for (var i = 1; i < placed.length; i++) {
      if (!wordLinkMatches(
        placed[i - 1]!,
        placed[i]!,
        i.isOdd ? WordLink.anagram : WordLink.substitution,
      )) {
        return false;
      }
    }
    return true;
  }
}

bool wordLinkMatches(String a, String b, WordLink link) {
  if (a.length != b.length || a == b) return false;
  if (link == WordLink.substitution) {
    return List.generate(
          a.length,
          (i) => a[i] != b[i],
        ).where((x) => x).length ==
        1;
  }
  final first = a.split('')..sort();
  final second = b.split('')..sort();
  return first.join() == second.join();
}

const wordLinkPuzzles = <WordLinkPuzzle>[
  WordLinkPuzzle('word-links-v1-care', [
    'CARE',
    'RACE',
    'RICE',
    'ICER',
  ], clueCount: 2),
  WordLinkPuzzle('word-links-v1-late', [
    'LATE',
    'TALE',
    'TAME',
    'MATE',
  ], clueCount: 2),
  WordLinkPuzzle('word-links-v1-stop', ['STOP', 'POTS', 'PATS', 'PAST']),
  WordLinkPuzzle('word-links-v1-fire', ['FIRE', 'RIFE', 'RIDE', 'DIRE']),
  WordLinkPuzzle('word-links-v1-tone', ['TONE', 'NOTE', 'NOSE', 'ONES']),
  WordLinkPuzzle('word-links-v1-save', ['SAVE', 'VASE', 'CASE', 'ACES']),
  WordLinkPuzzle('word-links-v1-stone', ['STONE', 'NOTES', 'VOTES', 'STOVE']),
  WordLinkPuzzle('word-links-v1-silent', [
    'SILENT',
    'LISTEN',
    'LISTED',
    'TILDES',
  ]),
  WordLinkPuzzle('word-links-v1-mile', [
    'MILE',
    'LIME',
    'LINE',
    'LIEN',
    'LION',
    'LOIN',
  ]),
  WordLinkPuzzle('word-links-v1-east', [
    'EAST',
    'SEAT',
    'MEAT',
    'TEAM',
    'TEAL',
    'LATE',
  ]),
];

const russianWordLinkPuzzles = <WordLinkPuzzle>[
  WordLinkPuzzle('word-links-v1-ru-vino', [
    'ВОИН',
    'ВИНО',
    'КИНО',
    'ИНОК',
  ], clueCount: 2),
  WordLinkPuzzle('word-links-v1-ru-vhod', [
    'ВДОХ',
    'ВХОД',
    'УХОД',
    'ХУДО',
  ], clueCount: 2),
  WordLinkPuzzle('word-links-v1-ru-arfa', ['АРФА', 'ФАРА', 'ФУРА', 'ФРАУ']),
  WordLinkPuzzle('word-links-v1-ru-avtor', [
    'АВТОР',
    'ТОВАР',
    'ПОВАР',
    'ПРАВО',
  ]),
  WordLinkPuzzle('word-links-v1-ru-bachok', [
    'БАЧОК',
    'БОЧКА',
    'НОЧКА',
    'КОЧАН',
  ]),
  WordLinkPuzzle('word-links-v1-ru-rubka', [
    'БУРАК',
    'РУБКА',
    'РЫБКА',
    'РЫБАК',
  ]),
  WordLinkPuzzle('word-links-v1-ru-grom', ['МОРГ', 'ГРОМ', 'ГРОТ', 'ТОРГ']),
  WordLinkPuzzle('word-links-v1-ru-kot', ['АКТ', 'ТАК', 'ТОК', 'КОТ']),
  WordLinkPuzzle('word-links-v1-ru-chasok', [
    'БОЧКА',
    'БАЧОК',
    'САЧОК',
    'ЧАСОК',
  ]),
  WordLinkPuzzle('word-links-v1-ru-kaban', [
    'КАБАН',
    'БАНКА',
    'РАНКА',
    'АРКАН',
    'АРГАН',
    'АНГАР',
  ]),
];
