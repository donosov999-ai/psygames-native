/// A shared number key encodes every singular/plural pair on this board.
class WordConnectionsPuzzle {
  const WordConnectionsPuzzle(
    this.id,
    this.roots,
    this.alphabet,
    this.suffix,
    this.clues,
  );

  final String id;
  final List<String> roots;

  /// Index plus one is the code for a letter.
  final String alphabet;

  List<int> code(String word) =>
      word.split('').map((letter) => alphabet.indexOf(letter) + 1).toList();

  final String suffix;
  final Map<int, String> clues;

  String plural(String root) => root + suffix;

  bool accepts(Map<int, String> key) {
    if (key.length != alphabet.length) return false;
    return List.generate(
      alphabet.length,
      (i) => i,
    ).every((i) => key[i + 1] == alphabet[i]);
  }
}

const wordConnectionsPuzzles = [
  WordConnectionsPuzzle(
    'connections-v1-pets',
    ['CAT', 'DOG'],
    'OSATGCD',
    'S',
    {1: 'O', 2: 'S', 3: 'A'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-objects',
    ['BOOK', 'CUP'],
    'UKSPOBC',
    'S',
    {1: 'U', 2: 'K'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-fruits',
    ['PEAR', 'PLUM'],
    'RLSEAPUM',
    'S',
    {1: 'R', 2: 'L'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-en-04',
    ['BELL', 'DRUM'],
    'EDRLMBUS',
    'S',
    {1: 'E', 2: 'D'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-en-05',
    ['KITE', 'LAMP'],
    'TPMIESKAL',
    'S',
    {1: 'T'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-en-06',
    ['BAT', 'FROG', 'DUCK'],
    'UCROTFBKADGS',
    'S',
    {1: 'U'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-en-07',
    ['BOAT', 'TRAIN', 'PLANE'],
    'EPBNILSOATR',
    'S',
    {1: 'E'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-en-08',
    ['STAR', 'PLANET', 'MOON'],
    'TEOSNARPML',
    'S',
    {1: 'T'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-en-09',
    ['CRAB', 'LOBSTER', 'SHRIMP'],
    'MSORLTIPCEAHB',
    'S',
    {1: 'M'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-en-10',
    ['CLOUD', 'RAINBOW', 'MOUNTAIN', 'RIVER'],
    'ILWSURMETVDNBCOA',
    'S',
    {1: 'I'},
  ),
];

const russianWordConnectionsPuzzles = [
  WordConnectionsPuzzle(
    'connections-v1-ru-01',
    ['КОТ', 'СЛОН'],
    'КНСЫОТЛ',
    'Ы',
    {1: 'К', 2: 'Н', 3: 'С'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-ru-02',
    ['КИТ', 'САД'],
    'АДКТЫСИ',
    'Ы',
    {1: 'А', 2: 'Д'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-ru-03',
    ['СТОЛ', 'ШКАФ'],
    'СЛАФШЫКТО',
    'Ы',
    {1: 'С', 2: 'Л'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-ru-04',
    ['ЗОНТ', 'БАНТ'],
    'ЫБЗАНТО',
    'Ы',
    {1: 'Ы', 2: 'Б'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-ru-05',
    ['МОСТ', 'ЛИСТ'],
    'ЫЛСТОИМ',
    'Ы',
    {2: 'Л'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-ru-06',
    ['БАРС', 'ЖИРАФ', 'БАНАН'],
    'БЖНФАЫСИР',
    'Ы',
    {1: 'Б'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-ru-07',
    ['СЫР', 'БАНАН', 'ЛИМОН'],
    'МИБНРЛОАЫС',
    'Ы',
    {1: 'М'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-ru-08',
    ['РОБОТ', 'ПОЕЗД', 'ТРАКТОР'],
    'ЫАРКПТЗБОЕД',
    'Ы',
    {1: 'Ы'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-ru-09',
    ['ПОРТ', 'БОРТ', 'СТАРТ'],
    'ПСТРЫАОБ',
    'Ы',
    {1: 'П'},
  ),
  WordConnectionsPuzzle(
    'connections-v1-ru-10',
    ['ШАР', 'ПОЕЗД', 'СТАРТ', 'ТРАКТОР'],
    'ПОСРШЫКЗДЕТА',
    'Ы',
    {1: 'П'},
  ),
];
