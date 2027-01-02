import 'dart:math';

enum ChampionshipSearchMode {
  scene('/games/visual-search?mode=hidden-scenes', 'hidden_scenes'),
  pose('/games/visual-search?mode=pose-match', 'pose_match'),
  primes('/games/visual-search?mode=prime-addresses', 'prime_addresses');

  const ChampionshipSearchMode(this.route, this.gameId);
  final String route;
  final String gameId;
}

const championshipSearchLevels = 6;

class SearchMark {
  const SearchMark(this.kind, this.variant, this.tint, {this.address});

  final int kind;
  final int variant;
  final int tint;
  final int? address;
}

class ChampionshipSearchBoard {
  const ChampionshipSearchBoard({
    required this.width,
    required this.rows,
    required this.theme,
    required this.target,
    required this.marks,
  });

  final int width;
  final int rows;
  final int theme;
  final SearchMark target;
  final List<SearchMark> marks;

  bool matches(int index) {
    final mark = marks[index];
    if (mark.address case final number?) return isPrimeAddress(number);
    return mark.kind == target.kind && mark.variant == target.variant;
  }

  Set<int> get targets => {
    for (var index = 0; index < marks.length; index++)
      if (matches(index)) index,
  };
}

ChampionshipSearchBoard championshipSearchBoard(
  ChampionshipSearchMode mode,
  int level,
) {
  if (mode == ChampionshipSearchMode.primes) return _addressBoard(level);
  final pose = mode == ChampionshipSearchMode.pose;
  final random = Random((pose ? 1723 : 927) + level * 137);
  final width = pose ? (level < 4 ? 4 : 5) : (level < 4 ? 5 : 6);
  final rows = level < 4 ? 4 : 5;
  final count = level < 3
      ? 3
      : level < 5
      ? 4
      : 5;
  final target = SearchMark((level - 1) % 6, (level + 1) % 4, 0);
  final indices = List.generate(width * rows, (index) => index)
    ..shuffle(random);
  final placed = indices.take(count).toSet();
  return ChampionshipSearchBoard(
    width: width,
    rows: rows,
    theme: (level - 1) % 3,
    target: target,
    marks: List.unmodifiable([
      for (var i = 0; i < width * rows; i++)
        if (placed.contains(i))
          SearchMark(target.kind, target.variant, 1 + random.nextInt(4))
        else if (i.isEven)
          SearchMark(
            target.kind,
            (target.variant + 1 + random.nextInt(3)) % 4,
            1 + random.nextInt(4),
          )
        else
          SearchMark(
            (target.kind + 1 + random.nextInt(5)) % 6,
            random.nextInt(4),
            1 + random.nextInt(4),
          ),
    ]),
  );
}

bool isPrimeAddress(int number) {
  if (number < 2) return false;
  for (var divisor = 2; divisor * divisor <= number; divisor++) {
    if (number % divisor == 0) return false;
  }
  return true;
}

ChampionshipSearchBoard _addressBoard(int level) {
  const primes = [
    2,
    3,
    5,
    7,
    11,
    13,
    17,
    19,
    23,
    29,
    31,
    37,
    41,
    43,
    47,
    53,
    59,
  ];
  const others = [
    1,
    4,
    6,
    8,
    9,
    10,
    12,
    14,
    15,
    16,
    18,
    20,
    21,
    22,
    24,
    25,
    26,
    27,
    28,
    32,
    33,
    34,
    35,
    36,
    39,
    45,
    49,
    51,
    55,
    57,
    63,
    65,
    77,
    91,
  ];
  final width = level < 4 ? 4 : 5;
  const rows = 4;
  final count = 3 + (level - 1) ~/ 2;
  final start = (level - 1) * 2;
  final random = Random(9409 + level * 353);
  final addresses = [
    ...primes.skip(start).take(count),
    ...others.skip(start).take(width * rows - count),
  ]..shuffle(random);
  return ChampionshipSearchBoard(
    width: width,
    rows: rows,
    theme: (level - 1) % 3,
    target: const SearchMark(0, 0, 0, address: 2),
    marks: List.unmodifiable([
      for (final number in addresses)
        SearchMark(0, 0, 1 + random.nextInt(4), address: number),
    ]),
  );
}
