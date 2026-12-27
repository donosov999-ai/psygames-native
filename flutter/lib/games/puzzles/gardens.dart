import 'dart:math' as math;

/// An authored Rectangles board for the square-only variant. The native
/// Rectangles engine supplies its drawing, edge editing, undo and area checks.
class GardensBoard {
  const GardensBoard(this.size, this.clues);

  final int size;
  final Map<int, int> clues;
  String get params => '${size}x$size';

  String get description {
    final out = StringBuffer();
    var blanks = 0, lastWasNumber = false;
    for (var i = 0; i <= size * size; i++) {
      final clue = clues[i];
      if (i < size * size && clue == null) {
        blanks++;
        continue;
      }
      while (blanks > 0) {
        final run = math.min(blanks, 26);
        out.writeCharCode(96 + run);
        blanks -= run;
        lastWasNumber = false;
      }
      if (clue != null) {
        if (lastWasNumber) out.write('_');
        out.write(clue);
        lastWasNumber = true;
      }
    }
    return out.toString();
  }

  String get snapshot =>
      {
            'SAVEFILE': "Simon Tatham's Portable Puzzle Collection",
            'VERSION': '1',
            'GAME': 'Rectangles',
            'PARAMS': params,
            'CPARAMS': params,
            'DESC': description,
            'NSTATES': '1',
            'STATEPOS': '1',
          }.entries
          .map((e) => '${e.key.padRight(8)}:${e.value.length}:${e.value}\n')
          .join();

  bool matchesSnapshot(String snapshot) {
    final record = 'DESC    :${description.length}:$description';
    return snapshot.split('\n').contains(record);
  }

  /// Tatham first checks the areas and exactly one clue in every rectangle.
  /// This additionally checks the shape of each region at the current undo
  /// position, even if the player drew it edge by edge.
  bool acceptsFinished(String? snapshot) {
    if (snapshot == null) return false;
    final records = <({String key, String data})>[];
    final pattern = RegExp(r'^([A-Z ]{8}):(\d+):(.*)$');
    for (final line in snapshot.split('\n')) {
      final match = pattern.firstMatch(line);
      if (match != null && match[3]!.length == int.parse(match[2]!)) {
        records.add((key: match[1]!.trim(), data: match[3]!));
      }
    }
    if (!records.contains((key: 'DESC', data: description))) return false;
    final position = int.tryParse(
      records.where((v) => v.key == 'STATEPOS').firstOrNull?.data ?? '',
    );
    if (position == null || position < 1) return false;

    final horizontal = <(int, int)>{}, vertical = <(int, int)>{};
    final moves = records.where(
      (v) => const {'MOVE', 'RESTART', 'SOLVE'}.contains(v.key),
    );
    if (moves.length < position - 1) return false;
    for (final record in moves.take(position - 1)) {
      if (record.key == 'RESTART') {
        horizontal.clear();
        vertical.clear();
        continue;
      }
      if (record.key != 'MOVE' || record.data.isEmpty) return false;
      final kind = record.data[0];
      final numbers = record.data
          .substring(1)
          .split(',')
          .map(int.tryParse)
          .toList();
      if (numbers.any((v) => v == null || v < 0 || v > size)) return false;
      final p = numbers.cast<int>();
      if ((kind == 'H' || kind == 'V') && p.length == 2) {
        final edge = (p[0], p[1]);
        final set = kind == 'H' ? horizontal : vertical;
        if (!set.remove(edge)) set.add(edge);
      } else if ((kind == 'R' || kind == 'E') && p.length == 4) {
        final x1 = p[0], y1 = p[1], x2 = x1 + p[2], y2 = y1 + p[3];
        if (x2 > size || y2 > size || p[2] == 0 || p[3] == 0) return false;
        for (var y = y1; y <= y2; y++) {
          for (var x = x1; x < x2; x++) {
            if (y == y1 || y == y2) {
              if (kind == 'R') horizontal.add((x, y));
            } else {
              horizontal.remove((x, y));
            }
          }
        }
        for (var x = x1; x <= x2; x++) {
          for (var y = y1; y < y2; y++) {
            if (x == x1 || x == x2) {
              if (kind == 'R') vertical.add((x, y));
            } else {
              vertical.remove((x, y));
            }
          }
        }
      } else {
        return false;
      }
    }

    final unseen = {for (var i = 0; i < size * size; i++) i};
    while (unseen.isNotEmpty) {
      final first = unseen.first;
      final region = [first];
      unseen.remove(first);
      for (var k = 0; k < region.length; k++) {
        final i = region[k], x = i % size, y = i ~/ size;
        final neighbors = [
          if (x > 0 && !vertical.contains((x, y))) i - 1,
          if (x < size - 1 && !vertical.contains((x + 1, y))) i + 1,
          if (y > 0 && !horizontal.contains((x, y))) i - size,
          if (y < size - 1 && !horizontal.contains((x, y + 1))) i + size,
        ];
        region.addAll(neighbors.where(unseen.remove));
      }
      final xs = region.map((i) => i % size), ys = region.map((i) => i ~/ size);
      final width = xs.reduce(math.max) - xs.reduce(math.min) + 1;
      final height = ys.reduce(math.max) - ys.reduce(math.min) + 1;
      final regionClues = region.where(clues.containsKey).toList();
      if (width != height ||
          width * height != region.length ||
          regionClues.length != 1 ||
          clues[regionClues.single] != region.length) {
        return false;
      }
    }
    return true;
  }
}

const gardensBoard = GardensBoard(5, {
  0: 4,
  2: 9,
  10: 1,
  11: 1,
  17: 4,
  19: 1,
  20: 4,
  24: 1,
});
const gardensGameId = 'puzzles_gardens';

const gardensCourse = [
  gardensBoard,
  GardensBoard(4, {
    2: 1,
    3: 1,
    5: 4,
    6: 1,
    7: 1,
    8: 1,
    9: 1,
    12: 1,
    13: 1,
    14: 4,
  }),
  GardensBoard(5, {
    0: 1,
    1: 1,
    4: 1,
    5: 1,
    6: 1,
    7: 4,
    9: 1,
    10: 1,
    11: 1,
    12: 1,
    14: 4,
    15: 4,
    17: 1,
    22: 1,
    23: 1,
    24: 1,
  }),
  GardensBoard(5, {
    3: 1,
    4: 1,
    6: 9,
    8: 1,
    9: 1,
    14: 4,
    15: 1,
    20: 1,
    21: 4,
    23: 1,
    24: 1,
  }),
  GardensBoard(6, {
    0: 1,
    1: 1,
    2: 1,
    6: 1,
    7: 4,
    12: 1,
    17: 9,
    18: 1,
    19: 1,
    20: 1,
    21: 1,
    22: 1,
    23: 1,
    26: 4,
    28: 1,
    29: 1,
    30: 4,
    34: 1,
    35: 1,
  }),
  GardensBoard(6, {
    3: 1,
    6: 9,
    9: 1,
    10: 4,
    18: 1,
    19: 1,
    20: 1,
    24: 1,
    25: 1,
    26: 1,
    29: 9,
    30: 1,
    31: 1,
    32: 1,
    33: 1,
    34: 1,
    35: 1,
  }),
  GardensBoard(6, {
    0: 1,
    1: 9,
    4: 4,
    6: 1,
    12: 1,
    16: 4,
    18: 1,
    19: 1,
    20: 1,
    21: 1,
    24: 1,
    29: 1,
    30: 1,
    31: 4,
    34: 4,
    35: 1,
  }),
  GardensBoard(7, {
    0: 4,
    2: 1,
    3: 1,
    4: 1,
    5: 1,
    6: 1,
    9: 1,
    10: 1,
    11: 1,
    13: 4,
    17: 1,
    18: 1,
    24: 1,
    28: 9,
    31: 1,
    35: 1,
    36: 1,
    40: 9,
    42: 1,
    43: 1,
    45: 4,
    46: 1,
    47: 1,
    48: 1,
  }),
  GardensBoard(7, {
    6: 1,
    9: 9,
    10: 9,
    13: 1,
    20: 1,
    21: 1,
    22: 1,
    25: 9,
    26: 1,
    27: 1,
    29: 4,
    40: 4,
    42: 1,
    43: 1,
    44: 1,
    45: 1,
    46: 1,
    47: 1,
    48: 1,
  }),
  GardensBoard(7, {
    0: 1,
    1: 1,
    2: 1,
    3: 1,
    6: 9,
    15: 4,
    16: 4,
    21: 1,
    25: 4,
    27: 1,
    28: 1,
    34: 1,
    35: 1,
    38: 9,
    41: 1,
    42: 1,
    43: 1,
    44: 1,
    45: 1,
    47: 4,
    48: 1,
  }),
];
