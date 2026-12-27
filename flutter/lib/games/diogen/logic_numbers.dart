import 'dart:math';

import 'logic_model.dart';
import 'logic_course_seeds.dart';

typedef Measure = int Function(List<int>);
typedef EdgeLine = ({
  List<int> cells,
  int Function(List<int>) measure,
  LogicPoint direction,
  bool end,
});

Iterable<int> _tutorial(int length, int moves) sync* {
  // Avoid clustering all tutorial holes in one part of the board.
  final remaining = List.generate(length, (i) => i);
  var cursor = 1;
  for (var i = 0; i < moves && remaining.isNotEmpty; i++) {
    cursor = (cursor + length ~/ 3 + i) % remaining.length;
    yield remaining.removeAt(cursor);
  }
}

LogicPuzzle _numberPuzzle({
  required LogicLayout layout,
  required List<int> solution,
  required List<int> domain,
  required List<LogicRule> rules,
  List<EdgeLine> lines = const [],
  LogicSymbols symbols = LogicSymbols.digits,
  List<List<int>> regions = const [],
  List<LogicClue> clues = const [],
  Map<int, String> labels = const {},
  Set<int> fixed = const {},
  int moves = 12,
  Random? random,
  String? authoredBlanks,
}) {
  final activeRules = [...rules];
  final visibleClues = [...clues];
  for (final line in lines) {
    final expected = line.measure([for (final i in line.cells) solution[i]]);
    final text = symbols == LogicSymbols.letters
        ? String.fromCharCode(64 + expected)
        : '$expected';
    activeRules.add(
      LogicRule.finalValues(
        line.cells,
        (values) => line.measure(values) == expected,
      ),
    );
    visibleClues.add(
      LogicClue(
        line.cells,
        text,
        LogicClueKind.edge,
        end: line.end,
        direction: line.direction,
      ),
    );
  }
  return LogicPuzzle(
    layout: layout,
    solution: solution,
    domain: domain,
    rules: activeRules,
    symbols: symbols,
    regions: regions,
    clues: visibleClues,
    cellLabels: labels,
    fixed: fixed,
    authoredBlanks: authoredBlanks,
    candidates: random == null
        ? _tutorial(solution.length, moves).toList()
        : (List.generate(
            solution.length,
            (i) => i,
          )..shuffle(random)).take(moves).toList(),
  );
}

List<LogicRule> _different(Iterable<List<int>> scopes) => [
  for (final cells in scopes) LogicRule(cells, LogicRule.distinct),
];

List<List<int>> _squareAxes(LogicLayout layout, {bool diagonals = false}) => [
  ...layout.rows,
  ...layout.columns,
  if (diagonals)
    [
      for (final (i, p) in layout.cells.indexed)
        if (p.x == p.y) i,
    ],
  if (diagonals)
    [
      for (final (i, p) in layout.cells.indexed)
        if (p.x + p.y == layout.rows.length - 1) i,
    ],
];

List<EdgeLine> _edgeLines(
  LogicLayout layout,
  Measure row,
  Measure col, {
  bool end = false,
}) => [
  for (final line in layout.rows)
    (cells: line, measure: row, direction: (x: 1, y: 0), end: end),
  for (final line in layout.columns)
    (cells: line, measure: col, direction: (x: 0, y: 1), end: end),
];

List<int> _visible(List<int> values) =>
    values.where((value) => value != 0).toList();

List<int> _cyclic(LogicLayout layout, int order, {int stride = 1}) => [
  for (final p in layout.cells) (p.x + p.y * stride) % order,
];

Iterable<LogicRule> _edges(
  LogicLayout layout,
  bool Function(int, int) accepts, {
  bool corners = false,
}) sync* {
  for (var a = 0; a < layout.cells.length; a++) {
    for (final b in layout.neighbors(a, corners: corners)) {
      if (a < b) {
        yield LogicRule.finalValues([a, b], (v) => accepts(v[0], v[1]));
      }
    }
  }
}

List<LogicClue> _between(LogicLayout layout, List<int> solution) => [
  for (var a = 0; a < layout.cells.length; a++)
    for (final b in layout.neighbors(a))
      if (a < b) ...[
        LogicClue(
          [a, b],
          '${(solution[a] - solution[b]).abs()}',
          LogicClueKind.gap,
        ),
      ],
];

LogicPuzzle _productSearch([int level = 1]) {
  final random = Random(3011 + level);
  final permutations = List.generate(6, (i) => i);
  if (level != 1) permutations.shuffle(random);
  final layout = LogicLayout.square(6, 6);
  final solution = List.filled(36, 0);
  const original = [2, 7, 3, 22, 4, 19, 5, 16, 6, 13, 8, 11];
  final factors = [
    if (level == 1) ...original else ...([...original]..shuffle(random)),
  ];
  for (var r = 0; r < 6; r++) {
    solution[r * 6 + permutations[r]] = factors[r * 2];
    solution[r * 6 + permutations[(r + (level >= 6 ? 1 : 2)) % 6]] =
        factors[r * 2 + 1];
  }
  int product(List<int> line) =>
      _visible(line).fold(1, (acc, value) => acc * value);
  final lines = _edgeLines(layout, product, product, end: true);
  Set<int> divisors(Iterable<List<int>> axes) => {
    for (final axis in axes)
      ..._divisors(product([for (final i in axis) solution[i]])),
  };
  final numbers = divisors(layout.rows).intersection(divisors(layout.columns));
  return _numberPuzzle(
    layout: layout,
    domain: [0, ...numbers.toList()..sort()],
    solution: solution,
    symbols: LogicSymbols.gaps,
    rules: [
      LogicRule(
        sequence(36, start: 0),
        (values) => LogicRule.distinct(values, ignoreZero: true),
      ),
      for (final line in [...layout.rows, ...layout.columns])
        LogicRule(line, (values) {
          final used = values.where((v) => v > 0).length;
          return used <= 2 && used + values.where((v) => v < 0).length >= 2;
        }),
    ],
    lines: lines,
    moves: level == 1 ? 18 : 12 + level,
    random: level == 1 ? null : random,
  );
}

Iterable<int> _divisors(int product) sync* {
  for (var i = 1; i <= product; i++) {
    if (product % i == 0) yield i;
  }
}

LogicPuzzle _crossSums([int level = 1]) {
  final n = level < 5 && level > 1
      ? 5
      : level >= 14
      ? 7
      : 6;
  final layout = LogicLayout.square(n, n);
  final random = Random(12077 + level);
  final solution = level == 1
      ? _cyclic(layout, 6, stride: 5)
      : _variedLatin(layout, n, random);
  final rules = _different(_squareAxes(layout));
  final clues = <LogicClue>[];
  for (var i = 0; i < solution.length; i++) {
    final cross = [i, ...layout.neighbors(i)];
    final sum = total(cross.map((i) => solution[i]));
    rules.add(LogicRule.finalValues(cross, (v) => total(v) == sum));
    clues.add(LogicClue([i], '$sum', LogicClueKind.center));
  }
  return _numberPuzzle(
    layout: layout,
    domain: sequence(n, start: 0),
    solution: solution,
    rules: rules,
    clues: clues,
    moves: 16,
    authoredBlanks: level == 1 ? null : crossSumBlanks[level - 2],
  );
}

LogicPuzzle _visibleSums({required bool opposite, int level = 1}) {
  final n = opposite
      ? (level > 1 && level < 5 ? 6 : 7)
      : (level > 1 && level < 5 ? 5 : 6);
  final random = Random((opposite ? 11319 : 15007) + level);
  final layout = LogicLayout.square(n, n);
  int firstTwo(List<int> values) => total(_visible(values).take(2));
  int ends(List<int> values) {
    final items = _visible(values);
    return items.first + items.last;
  }

  int innerEnds(List<int> values) {
    final items = _visible(values);
    return items[1] + items[items.length - 2];
  }

  return _numberPuzzle(
    layout: layout,
    domain: sequence(n, start: 0),
    solution: level == 1
        ? _cyclic(layout, n, stride: opposite ? 2 : 5)
        : _variedLatin(layout, n, random),
    symbols: LogicSymbols.gaps,
    rules: _different(_squareAxes(layout)),
    lines: opposite
        ? [
            for (final axis in layout.rows) ...[
              (
                cells: axis,
                measure: innerEnds,
                direction: (x: 1, y: 0),
                end: false,
              ),
              (cells: axis, measure: ends, direction: (x: 1, y: 0), end: true),
            ],
            for (final axis in layout.columns) ...[
              (cells: axis, measure: ends, direction: (x: 0, y: 1), end: false),
              (
                cells: axis,
                measure: innerEnds,
                direction: (x: 0, y: 1),
                end: true,
              ),
            ],
          ]
        : [
            ..._edgeLines(layout, firstTwo, firstTwo),
            ..._edgeLines(
              layout,
              (v) => firstTwo(v.reversed.toList()),
              (v) => firstTwo(v.reversed.toList()),
              end: true,
            ),
          ],
    moves: level == 1 ? 20 : 14 + level * 2,
    random: level == 1 ? null : random,
  );
}

LogicPuzzle _magicSums([int level = 1]) {
  final random = Random(29089 + level);
  final layout = LogicLayout.square(9, 9);
  final axes = _squareAxes(layout, diagonals: true);
  // Addition in F3² with a rotated column vector. Both r + c and r − c
  // are bijective with this rotation, including on the main diagonals.
  final digits = sequence(9);
  if (level != 1) digits.shuffle(random);
  final solution = [
    for (final p in layout.cells)
      digits[(p.y ~/ 3 + 3 - p.x % 3) % 3 * 3 + (p.y % 3 + p.x ~/ 3) % 3],
  ];
  int first(List<int> v) => total(v.take(3));
  int last(List<int> v) => total(v.reversed.take(3));
  return _numberPuzzle(
    layout: layout,
    domain: sequence(9),
    solution: solution,
    rules: _different(axes),
    lines: [
      ..._edgeLines(layout, first, first),
      ..._edgeLines(layout, last, last, end: true),
      for (var i = 0; i < 2; i++)
        for (final end in [false, true])
          (
            cells: axes[axes.length - 2 + i],
            measure: end ? last : first,
            direction: (x: i == 0 ? 1 : -1, y: 1),
            end: end,
          ),
    ],
    moves: level == 1 ? 26 : 18 + level * 3,
    random: level == 1 ? null : random,
  );
}

LogicPuzzle _exactDifferences([int level = 1]) {
  final n = level > 1 && level < 5 ? 4 : 5;
  final layout = LogicLayout.square(n, n);
  final random = Random(50101 + level);
  const original = [
    2,
    23,
    15,
    9,
    12,
    16,
    19,
    8,
    14,
    6,
    25,
    7,
    4,
    18,
    21,
    11,
    17,
    20,
    3,
    22,
    10,
    1,
    24,
    13,
    5,
  ];
  final solution = level == 1 ? original : (sequence(n * n)..shuffle(random));
  if (level != 1) {
    for (final next in layout.neighbors(0)) {
      if (solution[0] > solution[next]) {
        final value = solution[0];
        solution[0] = solution[next];
        solution[next] = value;
      }
    }
  }
  final rules = [
    ..._different([sequence(solution.length, start: 0)]),
    for (final next in layout.neighbors(0))
      LogicRule.finalValues([0, next], (v) => v[0] < v[1]),
  ];
  for (var a = 0; a < solution.length; a++) {
    for (final b in layout.neighbors(a)) {
      if (a >= b) continue;
      final difference = (solution[a] - solution[b]).abs();
      rules.add(
        LogicRule.finalValues([a, b], (v) => (v[0] - v[1]).abs() == difference),
      );
    }
  }
  return _numberPuzzle(
    layout: layout,
    domain: sequence(solution.length),
    solution: solution,
    rules: rules,
    clues: _between(layout, solution),
    labels: {0: '★'},
    moves: level == 1 ? 13 : 8 + level * 2,
    random: level == 1 ? null : random,
  );
}

LogicPuzzle _jigsawLatin([int level = 1]) {
  final random = Random(60217 + level);
  final layout = LogicLayout.square(10, 10);
  const regionRows = [
    '0000011111',
    '0000031111',
    '4222233331',
    '4222253333',
    '4444255553',
    '4444275555',
    '8666677775',
    '8666697777',
    '8888699997',
    '8888699999',
  ];
  final regionIds = regionRows.join().split('').map(int.parse).toList();
  final plain = [
    for (final p in layout.cells) (p.x + (p.y % 2) * 5 + p.y ~/ 2) % 10,
  ];
  List<int> members(int id) => [
    for (final (i, g) in regionIds.indexed)
      if (g == id) i,
  ];
  if (level != 1) {
    final candidates = sequence(100, start: 0)..shuffle(random);
    var edits = 0;
    for (final a in candidates) {
      for (final b in candidates) {
        final left = regionIds[a], right = regionIds[b];
        if (left == right || plain[a] != plain[b]) continue;
        if (!layout.neighbors(a).any((i) => regionIds[i] == right) ||
            !layout.neighbors(b).any((i) => regionIds[i] == left)) {
          continue;
        }
        regionIds[a] = right;
        regionIds[b] = left;
        if (components(layout, members(left)).length == 1 &&
            components(layout, members(right)).length == 1) {
          edits++;
          break;
        }
        regionIds[a] = left;
        regionIds[b] = right;
      }
      if (edits >= level + 1) break;
    }
  }
  final digits = sequence(10, start: 0);
  if (level != 1) digits.shuffle(random);
  final regions = [
    for (var j = 0; j < 10; j++)
      [
        for (final (i, g) in regionIds.indexed)
          if (g == j) i,
      ],
  ];
  return _numberPuzzle(
    layout: layout,
    domain: sequence(10, start: 0),
    solution: [for (final v in plain) digits[v]],
    rules: _different([..._squareAxes(layout), ...regions]),
    regions: regions,
    moves: level == 1 ? 35 : 26 + level * 4,
    random: level == 1 ? null : random,
  );
}

LogicPuzzle _abc({bool diagonal = false, bool hex = false, int level = 1}) {
  final random = Random(
    (hex
            ? 83077
            : diagonal
            ? 27041
            : 4011) +
        level,
  );
  final layout = hex ? LogicLayout.hexagon(3) : LogicLayout.square(7, 7);
  final lines = [
    ..._squareAxes(layout, diagonals: diagonal),
    if (hex) ...layout.diagonals,
  ];
  final alphabet = hex ? 4 : 6;
  final original = hex
      ? [
          1,
          3,
          4,
          2,
          3,
          4,
          2,
          0,
          1,
          2,
          0,
          0,
          1,
          3,
          4,
          4,
          1,
          0,
          0,
          0,
          2,
          3,
          2,
          3,
          4,
          0,
          0,
          1,
          1,
          0,
          2,
          3,
          4,
          3,
          4,
          1,
          2,
        ]
      : _cyclic(layout, 7, stride: 2);
  final solution = level == 1
      ? original
      : hex
      ? abcHexThemes[level - 2]
      : diagonal
      ? abcDiagonalThemes[level - 2]
      : _variedLatin(layout, 7, random);
  int read(List<int> values) => _visible(values)[diagonal ? 0 : 1];
  return _numberPuzzle(
    layout: layout,
    domain: sequence(alphabet + 1, start: 0),
    solution: solution,
    symbols: hex ? LogicSymbols.gaps : LogicSymbols.letters,
    rules: [
      for (final cells in lines)
        LogicRule(
          cells,
          (v) =>
              LogicRule.distinct(v, ignoreZero: hex) &&
              v.where((item) => item > 0).length +
                      v.where((item) => item < 0).length >=
                  alphabet &&
              v.where((item) => item > 0).length <= alphabet,
        ),
      if (diagonal) ..._edges(layout, (a, b) => a != b, corners: true),
      if (hex) ..._edges(layout, (a, b) => a == 0 || a != b),
    ],
    lines: [
      ..._edgeLines(layout, read, read),
      ..._edgeLines(
        layout,
        (v) => read(v.reversed.toList()),
        (v) => read(v.reversed.toList()),
        end: true,
      ),
      if (hex)
        for (final axis in layout.diagonals)
          (
            cells: axis,
            measure: (v) => read(v.reversed.toList()),
            direction: (x: -1, y: 1),
            end: true,
          ),
    ],
    moves: level == 1 ? 22 : 16 + level * 2,
    random: level == 1 ? null : random,
  );
}

LogicPuzzle _minimumDifferences(
  LogicLayout layout,
  List<int> solution, {
  bool corners = false,
  Random? random,
  int? moves,
}) => _numberPuzzle(
  layout: layout,
  domain: sequence(solution.length),
  solution: solution,
  rules: [
    ..._different([sequence(solution.length, start: 0)]),
    ..._edges(layout, (a, b) => (a - b).abs() >= 3, corners: corners),
  ],
  moves: moves ?? (solution.length - 3),
  random: random,
);

LogicPuzzle _letterSums([int level = 1]) {
  final random = Random(93011 + level);
  const shapes = [
    ['xxx', 'x.x', '.xx', '.x.'],
    ['.xx', 'xx.', '.xx', '.xx'],
    ['xx.', 'xxx', '.x.', '.xx'],
    ['xxx', 'x..', 'xx.', '.xx'],
    ['.x.', 'xxx', '.xx', '.xx'],
    ['.xx', '.xx', 'xxx', 'x..'],
  ];
  final first = shapes[level - 1];
  final second = shapes[level];

  LogicLayout make(List<String> rows, int shift) => LogicLayout([
    for (final (y, row) in rows.indexed)
      for (var x = 0; x < row.length; x++)
        if (row[x] == 'x') (x: x + shift, y: y),
  ]);
  final left = make(first, 0);
  final right = make(second, 5);
  final layout = LogicLayout([...left.cells, ...right.cells]);
  final firstAnswer = level == 1
      ? const [3, 1, 4, 0, 7, 6, 8, 2]
      : (sequence(10, start: 0)..shuffle(random)).take(8).toList();
  final secondAnswer = level == 1
      ? const [9, 4, 1, 3, 6, 0, 5, 8]
      : (sequence(10, start: 0)..shuffle(random)).take(8).toList();
  final offset = left.cells.length;
  final links = firstAnswer
      .toSet()
      .intersection(secondAnswer.toSet())
      .take(3)
      .toList();
  final labels = level == 1
      ? {
          0: 'A',
          offset + 3: 'A',
          2: 'B',
          offset + 1: 'B',
          5: 'C',
          offset + 4: 'C',
        }
      : {
          for (final (i, answer) in links.indexed) ...{
            firstAnswer.indexOf(answer): String.fromCharCode(65 + i),
            offset + secondAnswer.indexOf(answer): String.fromCharCode(65 + i),
          },
        };
  final rules = [
    ..._different([
      sequence(offset, start: 0),
      sequence(right.cells.length, start: offset),
    ]),
    for (final letter in labels.values.toSet())
      LogicRule([
        for (final (i, label) in labels.entries.map((e) => (e.key, e.value)))
          if (label == letter) i,
      ], (v) => v.where((item) => item != unentered).toSet().length <= 1),
  ];
  return _numberPuzzle(
    layout: layout,
    domain: sequence(10, start: 0),
    solution: [...firstAnswer, ...secondAnswer],
    rules: rules,
    lines: [
      ..._edgeLines(left, total, total),
      for (final l in _edgeLines(right, total, total))
        (
          cells: l.cells.map((x) => x + offset).toList(),
          measure: l.measure,
          direction: l.direction,
          end: false,
        ),
    ],
    labels: labels,
    moves: level == 1 ? 14 : 8 + level,
    random: level == 1 ? null : random,
  );
}

LogicPuzzle _hexKakuro([int level = 1]) {
  final random = Random(135007 + level);
  final whole = LogicLayout.hexagon(2);
  final holes = level == 1
      ? [2, 9, 12, 17]
      : (List.generate(19, (i) => i)..shuffle(random)).take(5 - level ~/ 3);
  final layout = LogicLayout([
    for (final (i, p) in whole.cells.indexed)
      if (!holes.contains(i)) p,
  ], hex: true);
  const directions = [(x: 1, y: 0), (x: 0, y: 1), (x: -1, y: 1)];
  final runs = <EdgeLine>[];
  for (final d in directions) {
    for (final p in layout.cells) {
      if (layout.index.containsKey((x: p.x - d.x, y: p.y - d.y))) continue;
      final cells = <int>[];
      var x = p.x, y = p.y;
      while (true) {
        final i = layout.index[(x: x, y: y)];
        if (i == null) break;
        cells.add(i);
        x += d.x;
        y += d.y;
      }
      if (cells.length > 1) {
        runs.add((cells: cells, measure: total, direction: d, end: false));
      }
    }
  }
  final digits = sequence(9);
  if (level != 1) digits.shuffle(random);
  return _numberPuzzle(
    layout: layout,
    domain: sequence(9),
    solution: [for (final p in layout.cells) digits[(p.x + 2 * p.y) % 9]],
    rules: _different(runs.map((line) => line.cells)),
    lines: runs,
    moves: level == 1 ? 12 : 7 + level,
    random: level == 1 ? null : random,
  );
}

final productSearch = _productSearch();
final crossSums = _crossSums();
final numberLocation = _visibleSums(opposite: false);
final easySums = _visibleSums(opposite: true);
final magicSums = _magicSums();
final exactDifferences = _exactDifferences();
final jigsawLatin = _jigsawLatin();
final abcSecond = _abc();
final abcDiagonal = _abc(diagonal: true);
final abcHexagon = _abc(hex: true);
final letterSums = _letterSums();
final hexKakuro = _hexKakuro();
final honeycomb = _minimumDifferences(
  LogicLayout([
    for (final (y, width) in [3, 4, 3, 3].indexed)
      for (var i = 0; i < width; i++) (x: i - y, y: y),
  ], hex: true),
  [3, 6, 13, 8, 12, 9, 4, 11, 5, 2, 7, 1, 10],
);
final figureDifferences = _minimumDifferences(
  LogicLayout([
    for (final (y, row) in ['.xx.', 'xxxx', '.xxx', 'xxx.', '.x..'].indexed)
      for (var x = 0; x < row.length; x++)
        if (row[x] == 'x') (x: x, y: y),
  ]),
  [5, 11, 13, 10, 6, 9, 7, 1, 4, 2, 12, 8, 3],
);
final squareDifferences = _minimumDifferences(LogicLayout.square(4, 4), [
  4,
  7,
  16,
  3,
  1,
  10,
  13,
  9,
  15,
  5,
  2,
  6,
  12,
  8,
  14,
  11,
], corners: true);

List<int> _variedLatin(LogicLayout layout, int n, Random random) {
  final rows = sequence(n, start: 0)..shuffle(random);
  final columns = sequence(n, start: 0)..shuffle(random);
  final digits = sequence(n, start: 0)..shuffle(random);
  return [for (final p in layout.cells) digits[(rows[p.y] + columns[p.x]) % n]];
}

LogicPuzzle numberedLogicAt(String id, int level) => switch (id) {
  '001' || '046' || '058' => _variedMinimum(id, level),
  '003' => _productSearch(level),
  '004' => _abc(level: level),
  '012' => _crossSums(level),
  '015' => _visibleSums(opposite: false, level: level),
  '027' => _abc(diagonal: true, level: level),
  '029' => _magicSums(level),
  '050' => _exactDifferences(level),
  '060' => _jigsawLatin(level),
  '083' => _abc(hex: true, level: level),
  '093' => _letterSums(level),
  '113' => _visibleSums(opposite: true, level: level),
  '135' => _hexKakuro(level),
  _ => throw ArgumentError.value(id, 'id'),
};

LogicPuzzle _variedMinimum(String id, int level) {
  final (layout, values) = differenceThemes[id]![level - 2];
  return _minimumDifferences(
    LogicLayout([
      for (final (y, row) in layout.indexed)
        for (var x = 0; x < row.length; x++)
          if (row[x] == 'x') (x: id == '001' ? x - y : x, y: y),
    ], hex: id == '001'),
    values,
    corners: id == '046',
    random: Random(46111 + level),
    moves: 4 + level,
  );
}
