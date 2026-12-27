part of 'bank.dart';

int diogenNumbersLevelCount(DiogenGame game) =>
    game == DiogenGame.circles ? 20 : 10;

final _numberCourse = <(DiogenGame, int), DiogenNumbers>{};

DiogenNumbers diogenNumbersAt(DiogenGame game, int level) {
  final original = switch (game) {
    DiogenGame.towerProduct => multipliedTowers,
    DiogenGame.circles => countingCircles,
    DiogenGame.minimax => minimaxTowers,
    DiogenGame.creasing => creasingSudoku,
    DiogenGame.stripe => stripedSudoku,
    DiogenGame.flame => flameSudoku,
    DiogenGame.pinocchio => pinocchioSudoku,
    DiogenGame.clone => cloneSudoku,
    DiogenGame.antiClone => antiCloneSudoku,
    _ => throw ArgumentError.value(game, 'game'),
  };
  if (level == 1) return original;
  return _numberCourse.putIfAbsent((
    game,
    level,
  ), () => _buildNumberLevel(game, level, original.variant));
}

List<int> _numberAnswer(int br, int bc, Random random) {
  final n = br * bc;
  List<int> axis(int groups, int within) => [
    for (final group in (List.generate(groups, (i) => i)..shuffle(random)))
      for (final offset in (List.generate(within, (i) => i)..shuffle(random)))
        group * within + offset,
  ];
  final rows = axis(bc, br), columns = axis(br, bc);
  final digits = List.generate(n, (i) => i + 1)..shuffle(random);
  return [
    for (final r in rows)
      for (final c in columns) digits[(r * bc + r ~/ br + c) % n],
  ];
}

DiogenNumbers _buildNumberLevel(DiogenGame game, int level, String variant) {
  final random = Random(73091 + game.index * 2003 + level * 311);
  final (br, bc) = switch (game) {
    DiogenGame.towerProduct || DiogenGame.minimax => (1, level < 5 ? 4 : 5),
    DiogenGame.circles when level >= 16 => (3, 3),
    DiogenGame.circles ||
    DiogenGame.creasing ||
    DiogenGame.stripe => level < 5 ? (2, 2) : (2, 3),
    _ => (3, 3),
  };
  final n = br * bc;
  var answer = _numberAnswer(br, bc, random);
  BoardGeometry? geometry;
  for (var attempt = 0; attempt < 150 && geometry == null; attempt++) {
    if (attempt != 0) answer = _numberAnswer(br, bc, random);
    geometry = _numberGeometry(game, answer, n, level, random);
  }
  if (geometry == null) throw StateError('Missing $game board $level');
  final mask = _numberBlanks[game]![level - 2];
  return DiogenNumbers(
    n: n,
    br: br,
    bc: bc,
    givens: List.unmodifiable([
      for (var i = 0; i < answer.length; i++) mask[i] == '1' ? 0 : answer[i],
    ]),
    variant: variant,
    geometry: geometry,
    authoredAnswer: List.unmodifiable(answer),
  );
}

BoardGeometry? _numberGeometry(
  DiogenGame game,
  List<int> answer,
  int n,
  int level,
  Random random,
) {
  final cells = List.generate(answer.length, (i) => i)..shuffle(random);
  final rows = square(answer, n);
  final columns = [
    for (var c = 0; c < n; c++) [for (final row in rows) row[c]],
  ];
  switch (game) {
    case DiogenGame.towerProduct:
      return BoardGeometry(
        towers: TowersMap(
          top: columns.map(visibleProduct).toList(),
          bottom: columns.map((v) => visibleProduct(v.reversed)).toList(),
          left: rows.map(visibleProduct).toList(),
          right: rows.map((v) => visibleProduct(v.reversed)).toList(),
        ),
      );
    case DiogenGame.minimax:
      int count(List<int> line, bool peak) {
        var result = 0;
        for (var i = 1; i < n - 1; i++) {
          if (peak
              ? line[i] > line[i - 1] && line[i] > line[i + 1]
              : line[i] < line[i - 1] && line[i] < line[i + 1]) {
            result++;
          }
        }
        return result;
      }
      return BoardGeometry(
        towers: TowersMap(
          top: columns.map((v) => count(v, true)).toList(),
          bottom: columns.map((v) => count(v, false)).toList(),
          left: rows.map((v) => count(v, true)).toList(),
          right: rows.map((v) => count(v, false)).toList(),
        ),
      );
    case DiogenGame.circles:
      final digits = List.generate(n, (i) => i + 1)..shuffle(random);
      return BoardGeometry(
        countingCircles: [
          for (final digit in digits.take(
            level < 5
                ? 2
                : level < 13
                ? 3
                : 4,
          ))
            ...cells.where((c) => answer[c] == digit).take(digit),
        ]..sort(),
      );
    case DiogenGame.creasing:
    case DiogenGame.stripe:
      final accepts = game == DiogenGame.creasing
          ? creaseLineOk
          : alternatingStripeOk;
      final used = <int>{};
      final lines = <List<int>>[];
      bool extend(List<int> chain, int length) {
        if (chain.length == length) return true;
        final neighbors = adjacent(chain.last, n).toList()..shuffle(random);
        for (final i in neighbors) {
          if (used.contains(i) || chain.contains(i)) continue;
          chain.add(i);
          if (accepts(chain.map((j) => answer[j]).toList()) &&
              extend(chain, length)) {
            return true;
          }
          chain.removeLast();
        }
        return false;
      }
      for (final start in cells) {
        if (used.contains(start)) continue;
        final chain = [start];
        if (!extend(chain, 3 + (level >= 7 ? level % 2 : 0))) continue;
        lines.add(chain);
        used.addAll(chain);
        if (lines.length == (n == 4 ? 2 : 4)) break;
      }
      return lines.length < 2 ? null : _neutralThermo(n, lines);
    case DiogenGame.flame:
      final digits = List.generate(n, (i) => i + 1)
        ..remove(answer.first)
        ..remove(answer.last)
        ..shuffle(random);
      for (var i = 0; i + 2 < digits.length; i++) {
        final forbidden = digits.skip(i).take(3).toSet();
        if (flamePathOk(rows, forbidden)) {
          return BoardGeometry(flameForbidden: forbidden);
        }
      }
      return null;
    case DiogenGame.pinocchio:
      final marked = cells.take(6).toList();
      final liar = marked.removeAt(random.nextInt(marked.length));
      return BoardGeometry(
        pinocchio: {
          for (final i in marked) i: answer[i],
          liar: (answer[liar] + random.nextInt(n - 1)) % n + 1,
        },
      );
    case DiogenGame.clone:
    case DiogenGame.antiClone:
      bool agrees(int a, int b) => game == DiogenGame.clone
          ? answer[a] == answer[b]
          : answer[a] + answer[b] == 10;
      final shapes = [
        const [(0, 0), (1, 0), (0, 1)],
        const [(0, 0), (0, 1), (1, 1)],
        const [(0, 0), (1, 0), (2, 0)],
      ]..shuffle(random);
      for (final a in cells) {
        for (final b in cells) {
          if (a >= b || !agrees(a, b)) continue;
          for (final shape in shapes) {
            List<int> at(int start) => [
              for (final (dx, dy) in shape)
                if (start % n + dx < n && start ~/ n + dy < n)
                  start + dx + dy * n,
            ];
            final first = at(a), second = at(b);
            if (first.length != shape.length ||
                second.length != shape.length ||
                first.any(second.contains)) {
              continue;
            }
            final pairs = [
              for (var i = 0; i < shape.length; i++) (first[i], second[i]),
            ];
            if (pairs.every((pair) => agrees(pair.$1, pair.$2))) {
              return BoardGeometry(clonePairs: pairs);
            }
          }
        }
      }
      return null;
    default:
      throw ArgumentError.value(game, 'game');
  }
}

// Validated givens for the numbered course. A one represents a playable cell.
const _numberBlanks = <DiogenGame, List<String>>{
  DiogenGame.circles: [
    '0001101110000110',
    '1100000110101010',
    '0100001110111010',
    '000111110001101110100111011000101101',
    '101110011011100011100010110110011011',
    '101110011101011001111111110101010001',
    '101110110101010111111101100110101011',
    '100110101110111101101111101000111111',
    '100101101111010011111011111101111111',
    '111111111110011101011010111011110101',
    '111011111110011000111111111111101011',
    '111100110100111111111111101101111011',
    '110111001111101111101111111111011001',
    '110111111110111101111111110101010111',
    '111001000001001010100011100000110110111100010111110001100110101101011010100001101',
    '011101001111100100001001011110000110010000010011111100111100001011110100101011001',
    '111001101101100001000110111000100011011111110001011111001011010010000110001010011',
    '000101101011011011101100111011010110111010011110010110000110000100010011100110001',
    '100100110100011100001010011100001100111100001011010110110011011101010111110110101',
  ],
  DiogenGame.towerProduct: [
    '1011100100000101',
    '1110001010001100',
    '0011001001111010',
    '1101100000110101111111000',
    '0111000100001111011110111',
    '1011101111011010011100110',
    '1101111100100101010111111',
    '0111111000111111111110010',
    '0101111101101011111110111',
  ],
  DiogenGame.minimax: [
    '0100110110001001',
    '1011110001000001',
    '0001101011111000',
    '1001101110101101000011110',
    '0110011001001101111100111',
    '0110000100111111011111110',
    '0101111111110110010110011',
    '0111010011100011111111111',
    '1001110110111111111110101',
  ],
  DiogenGame.creasing: [
    '0000010101110110',
    '0010010101000111',
    '1010010001010111',
    '001100100111010010110101011110110101',
    '111111010011111001011100101010100010',
    '011111011111111000110101001010111001',
    '111010100011101110101011101111011101',
    '011001110111101011010111111111101001',
    '101110110011111010111111100101111111',
  ],
  DiogenGame.stripe: [
    '0111000111000001',
    '1000101011010100',
    '1001011011000101',
    '111101100101100011101000111101110000',
    '101000110000110011011111111000111101',
    '100011011111111110101101011101001010',
    '001110100100111111110111101010111011',
    '101010111111101111110000111110011110',
    '011111011010111100111111010110110111',
  ],
  DiogenGame.flame: [
    '111001100111000011001111101001110001011100000000001000101000100100101001110100010',
    '110110001101100100000000010101111100000011010001101001000010111010001101111101011',
    '000111110000110101111100111110110110111100011000010110001111000111000001110001000',
    '011010001110111010110000101100111111110011110001111011110001001000110001101110001',
    '010000011110001011001011001111111011111010100010101111011011101100001101110111110',
    '101110111110001101001011110100011010011110011110011101101001110011101111110110101',
    '110011010110111011101101110011111000111000110111111111111011100111111111101000001',
    '111101101110011001010111111110100111011111101011010111100100110011111111111100111',
    '110001111111111100010101111010001101111111111110110111111110101111001100100001110',
  ],
  DiogenGame.pinocchio: [
    '011110100000001001111000000111011010000111011100000100100100001101110100010111000',
    '100100010000010000110101000011111111101010111001000110001000011111111000101001010',
    '100001011000011100111010110001011001111011001001000110000011001111111011010101011',
    '010101101000000100001111011010010111011010110110111111101100001000101111011111010',
    '110110100001001111000111111010011111111100111010000111010100101111001100011001111',
    '001111110111011111011101011001011101011001111110111010000101001111010011001011110',
    '011110001110111111111101001100010111111101101011110110110101001011110011111101110',
    '110011101001111110111100110111110001001111101110111110111011111111011111011110010',
    '111111111111011111110110000011110011101011101111110111110111111011101111011101100',
  ],
  DiogenGame.clone: [
    '100000100010011001100110110111100000111010001011010000100011011101100011000010010',
    '001000000111001011101011000010001101110000001101101100000101101001111101001010111',
    '110111100011000100011010111010111110100100110011110011000100001001000011110011101',
    '101010011001101101111110011110100100110111011100000111010011010101000111000110101',
    '110011011101111101011010100001011111010001110101100010001111111101110100010110011',
    '010010011101101010111011011101010111010001111011110101111101100101110111011011100',
    '011101101111001110101111101101111010000011111001110111000011011111111100111111110',
    '111101101111111011101100011110101101100111110111111011101010010111111011110001111',
    '011101011110001111111110111101101011011111010111110101111101110111111001011110110',
  ],
  DiogenGame.antiClone: [
    '000010001111100100001011000001101110001000011000000010101110001010100111011101110',
    '111010101011001010001001101011110101100000100111001000110000101101001001110000110',
    '111111110011100111011100100101001010100001011101000100100001101011100000001111110',
    '010010001111011100111001111000111101101110000010100111100000111111001111001010011',
    '011100110100001001111011111011101111111110111001001011100101001001000010110011111',
    '001011111110001010101110100011000011011010111110011100100111111111001111111101110',
    '111110010001001110101110011111111111000111111111010101101101101011011110000111111',
    '011011111011111100100011111100111111001111110011111011101111010100111111001111110',
    '100110001110111111111101010011111110011111101001010111111111111011111101111101111',
  ],
};
