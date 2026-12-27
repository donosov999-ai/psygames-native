const digitSegments = [0x3f, 6, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 7, 0x7f, 0x6f];

int matchCount(int bits) {
  var count = 0;
  while (bits != 0) {
    bits &= bits - 1;
    count++;
  }
  return count;
}

typedef MatchSlot = ({int digit, int segment});

class MatchEquation {
  MatchEquation(List<int> numbers)
    : _original = numbers.map((n) => digitSegments[n]).toList(),
      _current = numbers.map((n) => digitSegments[n]).toList();

  static const movesNeeded = 3;
  static const deals = [
    [1, 5, 8],
    [2, 8, 7],
    [4, 9, 0],
  ];
  final List<int> _original;
  final List<int> _current;
  int moves = 0;

  bool occupied(MatchSlot slot) =>
      _current[slot.digit] & (1 << slot.segment) != 0;
  int digitAt(int i) => digitSegments.indexOf(_current[i]);

  bool move(MatchSlot from, MatchSlot to) {
    if (moves >= movesNeeded || !occupied(from) || occupied(to)) return false;
    _current[from.digit] &= ~(1 << from.segment);
    _current[to.digit] |= 1 << to.segment;
    moves++;
    return true;
  }

  bool get solved {
    final a = digitAt(0), b = digitAt(1), c = digitAt(2);
    return moves == movesNeeded && a >= 0 && b >= 0 && c >= 0 && a + b == c;
  }

  void reset() {
    _current.setAll(0, _original);
    moves = 0;
  }
}

typedef MatchStroke = (double x1, double y1, double x2, double y2);

const romanMatchStrokes = <String, List<MatchStroke>>{
  'I': [(0.5, 0, 0.5, 0.5), (0.5, 0.5, 0.5, 1)],
  'V': [
    (0, 0, 0.25, 0.5),
    (0.25, 0.5, 0.5, 1),
    (0.5, 1, 0.75, 0.5),
    (0.75, 0.5, 1, 0),
  ],
  'X': [(0, 0, 0.5, 0.5), (0.5, 0.5, 1, 1), (1, 0, 0.5, 0.5), (0.5, 0.5, 0, 1)],
  'L': [(0, 0, 0, 0.5), (0, 0.5, 0, 1), (0, 1, 1, 1)],
  'C': [(0, 0, 1, 0), (0, 0, 0, 0.5), (0, 0.5, 0, 1), (0, 1, 1, 1)],
  'D': [
    (0, 0, 0, 0.5),
    (0, 0.5, 0, 1),
    (0, 0, 1, 0.2),
    (1, 0.2, 1, 0.8),
    (1, 0.8, 0, 1),
  ],
  'M': [
    (0, 0, 0, 0.5),
    (0, 0.5, 0, 1),
    (0, 0, 0.25, 0.45),
    (0.25, 0.45, 0.5, 0.9),
    (0.5, 0.9, 0.75, 0.45),
    (0.75, 0.45, 1, 0),
    (1, 0, 1, 0.5),
    (1, 0.5, 1, 1),
  ],
};

const _segments = <MatchStroke>[
  (0, 0, 1, 0),
  (1, 0, 1, 0.5),
  (1, 0.5, 1, 1),
  (0, 1, 1, 1),
  (0, 0.5, 0, 1),
  (0, 0, 0, 0.5),
  (0, 0.5, 1, 0.5),
];

List<MatchStroke> arabicMatchStrokes(int digit) => digit == 7
    ? const [(0, 0, 1, 0), (1, 0, 0.6, 0.5), (0.6, 0.5, 0.2, 1)]
    : [
        for (final (index, segment) in _segments.indexed)
          if (digitSegments[digit] & (1 << index) != 0) segment,
      ];

const _romanParts = [
  (1000, 'M'),
  (900, 'CM'),
  (500, 'D'),
  (400, 'CD'),
  (100, 'C'),
  (90, 'XC'),
  (50, 'L'),
  (40, 'XL'),
  (10, 'X'),
  (9, 'IX'),
  (5, 'V'),
  (4, 'IV'),
  (1, 'I'),
];

String romanNumber(int value) {
  if (value < 1 || value > 3999) return '';
  final result = StringBuffer();
  for (final (amount, symbol) in _romanParts) {
    while (value >= amount) {
      result.write(symbol);
      value -= amount;
    }
  }
  return result.toString();
}

int arabicMatches(int value) => value
    .toString()
    .split('')
    .map((digit) => arabicMatchStrokes(int.parse(digit)).length)
    .fold(0, (sum, count) => sum + count);

int romanMatches(String value) => value
    .split('')
    .map((symbol) => romanMatchStrokes[symbol]!.length)
    .fold(0, (sum, count) => sum + count);

bool solvesTwentyTwo(int value) =>
    value >= 1000 &&
    value <= 3999 &&
    arabicMatches(value) == 22 &&
    romanMatches(romanNumber(value)) == 22;
