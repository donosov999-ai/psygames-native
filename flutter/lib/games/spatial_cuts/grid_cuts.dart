import 'dart:math' as math;

enum GridCutMode { fewest, ten, corners }

typedef CutEdge = (int, int);
typedef LineClue = (int, int);
typedef GridCutBoard = ({
  int width,
  int height,
  int target,
  Set<int> cells,
  List<LineClue> rows,
  List<LineClue> columns,
});

const fewestCutBoards = <GridCutBoard>[
  (
    width: 5,
    height: 4,
    target: 2,
    cells: {8, 13, 17, 18},
    rows: [],
    columns: [],
  ),
  (
    width: 5,
    height: 4,
    target: 3,
    cells: {1, 2, 4, 6, 7, 8, 9, 12, 13},
    rows: [],
    columns: [],
  ),
  (
    width: 5,
    height: 4,
    target: 3,
    cells: {3, 8, 10, 11, 12, 13, 16, 17, 18},
    rows: [],
    columns: [],
  ),
  (
    width: 5,
    height: 4,
    target: 2,
    cells: {0, 1, 6, 7, 11, 12, 16, 17},
    rows: [],
    columns: [],
  ),
  (
    width: 7,
    height: 6,
    target: 5,
    cells: {
      5,
      9,
      10,
      11,
      12,
      13,
      15,
      16,
      17,
      18,
      20,
      22,
      24,
      25,
      27,
      29,
      31,
      32,
      33,
      34,
      36,
      37,
      38,
      39,
      40,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 7,
    height: 6,
    target: 5,
    cells: {
      2,
      3,
      4,
      8,
      9,
      10,
      11,
      12,
      15,
      16,
      17,
      18,
      19,
      20,
      22,
      23,
      24,
      25,
      27,
      30,
      31,
      33,
      34,
      39,
      40,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 5,
    height: 4,
    target: 3,
    cells: {1, 6, 7, 11, 12, 13, 16, 18, 19},
    rows: [],
    columns: [],
  ),
  (
    width: 5,
    height: 4,
    target: 2,
    cells: {6, 7, 8, 11, 13, 16, 17, 18},
    rows: [],
    columns: [],
  ),
  (
    width: 7,
    height: 6,
    target: 5,
    cells: {
      3,
      4,
      5,
      6,
      10,
      12,
      14,
      15,
      18,
      19,
      21,
      22,
      23,
      24,
      25,
      26,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 7,
    height: 6,
    target: 5,
    cells: {
      1,
      2,
      3,
      7,
      8,
      9,
      10,
      11,
      14,
      16,
      17,
      18,
      19,
      23,
      24,
      25,
      26,
      29,
      30,
      32,
      33,
      35,
      36,
      38,
      39,
    },
    rows: [],
    columns: [],
  ),
];
const tenCutBoards = <GridCutBoard>[
  (
    width: 6,
    height: 6,
    target: 10,
    cells: {
      4,
      7,
      10,
      13,
      15,
      16,
      18,
      19,
      20,
      21,
      22,
      23,
      25,
      26,
      27,
      28,
      29,
      31,
      33,
      34,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 6,
    target: 10,
    cells: {
      3,
      6,
      7,
      9,
      10,
      11,
      13,
      14,
      15,
      16,
      19,
      21,
      22,
      25,
      26,
      28,
      29,
      32,
      33,
      34,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 6,
    target: 10,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      8,
      10,
      11,
      13,
      14,
      15,
      16,
      21,
      22,
      23,
      27,
      28,
      29,
      33,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 6,
    target: 10,
    cells: {
      3,
      9,
      10,
      11,
      13,
      14,
      15,
      16,
      17,
      19,
      20,
      21,
      24,
      25,
      26,
      27,
      28,
      29,
      32,
      35,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 6,
    target: 10,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      23,
      25,
      26,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 6,
    target: 10,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      7,
      8,
      9,
      10,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      26,
      27,
      28,
      29,
      30,
      33,
      34,
      35,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 6,
    target: 10,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      13,
      14,
      15,
      16,
      18,
      19,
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
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 6,
    target: 10,
    cells: {
      1,
      2,
      3,
      6,
      7,
      8,
      9,
      10,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      25,
      26,
      27,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 6,
    target: 10,
    cells: {
      1,
      2,
      3,
      4,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      35,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 6,
    target: 10,
    cells: {
      0,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      19,
      20,
      21,
      22,
      23,
      25,
      26,
      27,
      30,
      31,
      32,
      33,
      34,
      35,
    },
    rows: [],
    columns: [],
  ),
];
const cornerCutBoards = <GridCutBoard>[
  (
    width: 3,
    height: 3,
    target: 2,
    cells: {0, 1, 2, 3, 4, 5, 6, 7, 8},
    rows: [(2, 10), (1, 6), (1, 6)],
    columns: [(2, 10), (1, 6), (1, 6)],
  ),
  (
    width: 3,
    height: 3,
    target: 2,
    cells: {0, 1, 2, 3, 4, 5, 6, 7, 8},
    rows: [(2, 12), (1, 8), (1, 8)],
    columns: [(1, 8), (2, 12), (1, 8)],
  ),
  (
    width: 4,
    height: 4,
    target: 3,
    cells: {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15},
    rows: [(2, 10), (2, 14), (2, 14), (1, 8)],
    columns: [(2, 14), (2, 14), (2, 14), (2, 12)],
  ),
  (
    width: 4,
    height: 4,
    target: 3,
    cells: {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15},
    rows: [(1, 4), (2, 14), (2, 14), (1, 8)],
    columns: [(2, 12), (3, 18), (3, 18), (3, 18)],
  ),
  (
    width: 4,
    height: 4,
    target: 3,
    cells: {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15},
    rows: [(2, 14), (2, 14), (2, 14), (3, 18)],
    columns: [(1, 6), (3, 18), (2, 12), (1, 8)],
  ),
  (
    width: 5,
    height: 5,
    target: 4,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
    },
    rows: [(1, 10), (3, 30), (2, 20), (2, 20), (3, 24)],
    columns: [(3, 26), (2, 22), (3, 30), (2, 18), (2, 18)],
  ),
  (
    width: 5,
    height: 5,
    target: 4,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
    },
    rows: [(2, 16), (3, 28), (2, 22), (3, 26), (3, 26)],
    columns: [(1, 10), (3, 28), (2, 18), (2, 18), (3, 22)],
  ),
  (
    width: 5,
    height: 5,
    target: 4,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
    },
    rows: [(2, 20), (3, 30), (2, 22), (3, 26), (3, 26)],
    columns: [(2, 16), (1, 12), (2, 20), (3, 30), (2, 18)],
  ),
  (
    width: 5,
    height: 5,
    target: 4,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
    },
    rows: [(2, 18), (2, 18), (2, 18), (3, 24), (2, 10)],
    columns: [(2, 16), (2, 16), (3, 24), (2, 12), (2, 12)],
  ),
  (
    width: 5,
    height: 5,
    target: 4,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
    },
    rows: [(2, 18), (2, 22), (3, 28), (2, 14), (2, 14)],
    columns: [(2, 20), (3, 24), (3, 24), (3, 28), (2, 22)],
  ),
];

CutEdge cutEdge(int a, int b) => (math.min(a, b), math.max(a, b));

Iterable<int> cutNeighbors(GridCutBoard board, int cell) sync* {
  final x = cell % board.width;
  final y = cell ~/ board.width;
  if (x > 0) yield cell - 1;
  if (x + 1 < board.width) yield cell + 1;
  if (y > 0) yield cell - board.width;
  if (y + 1 < board.height) yield cell + board.width;
}

List<Set<int>> cutRegions(GridCutBoard board, Set<CutEdge> cuts) {
  final remain = {...board.cells};
  final result = <Set<int>>[];
  while (remain.isNotEmpty) {
    final start = remain.first;
    remain.remove(start);
    final queue = [start];
    for (var i = 0; i < queue.length; i++) {
      final from = queue[i];
      for (final to in cutNeighbors(board, from)) {
        if (!cuts.contains(cutEdge(from, to)) && remain.remove(to)) {
          queue.add(to);
        }
      }
    }
    result.add(queue.toSet());
  }
  return result;
}

String normalizedCutShape(int width, Set<int> cells) {
  final variants = <String>[];
  for (var transform = 0; transform < 8; transform++) {
    final coords = <(int, int)>[];
    for (final cell in cells) {
      var x = cell % width, y = cell ~/ width;
      if (transform & 1 != 0) (x, y) = (y, x);
      if (transform & 2 != 0) x = -x;
      if (transform & 4 != 0) y = -y;
      coords.add((x, y));
    }
    final minX = coords.map((point) => point.$1).reduce(math.min);
    final minY = coords.map((point) => point.$2).reduce(math.min);
    final key = [for (final (x, y) in coords) '${x - minX},${y - minY}']
      ..sort();
    variants.add(key.join(';'));
  }
  variants.sort();
  return variants.first;
}

int? polygonCorners(GridCutBoard board, Set<int> cells) {
  final points = {
    for (final cell in cells) (cell % board.width, cell ~/ board.width),
  };
  final vertices = {
    for (final (x, y) in points) ...[
      (x, y),
      (x + 1, y),
      (x, y + 1),
      (x + 1, y + 1),
    ],
  };
  var count = 0;
  for (final (x, y) in vertices) {
    final corners = [
      points.contains((x - 1, y - 1)),
      points.contains((x, y - 1)),
      points.contains((x, y)),
      points.contains((x - 1, y)),
    ];
    final filled = corners.where((value) => value).length;
    if (filled == 1 || filled == 3) count++;
    if (filled == 2 && corners[0] == corners[2]) return null;
  }
  final exterior = <(int, int)>[(-1, -1)];
  final visited = exterior.toSet();
  const directions = [(1, 0), (-1, 0), (0, 1), (0, -1)];
  for (var i = 0; i < exterior.length; i++) {
    final (x, y) = exterior[i];
    for (final (dx, dy) in directions) {
      final nx = x + dx, ny = y + dy;
      if (nx < -1 || ny < -1 || nx > board.width || ny > board.height) continue;
      final candidate = (nx, ny);
      if (!points.contains(candidate) && visited.add(candidate)) {
        exterior.add(candidate);
      }
    }
  }
  final filledAndOutside = exterior.length + points.length;
  return filledAndOutside == (board.width + 2) * (board.height + 2)
      ? count
      : null;
}

bool gridCutsSolved(GridCutMode mode, GridCutBoard board, Set<CutEdge> cuts) {
  if (cuts.any(
    (edge) =>
        !board.cells.contains(edge.$1) ||
        !board.cells.contains(edge.$2) ||
        edge.$1 >= edge.$2 ||
        !cutNeighbors(board, edge.$1).contains(edge.$2),
  )) {
    return false;
  }
  final regions = cutRegions(board, cuts);
  if (mode != GridCutMode.corners && regions.length != board.target) {
    return false;
  }
  final ids = <int, int>{
    for (final (i, region) in regions.indexed)
      for (final cell in region) cell: i,
  };
  // A line drawn within a connected piece is a slit, not a partition.
  if (cuts.any((edge) => ids[edge.$1] == ids[edge.$2])) return false;
  if (mode != GridCutMode.corners) {
    return regions
            .map((region) => normalizedCutShape(board.width, region))
            .toSet()
            .length ==
        1;
  }
  final counts = regions
      .map((region) => polygonCorners(board, region))
      .toList();
  if (counts.any((value) => value == null) ||
      counts.toSet().length != counts.length) {
    return false;
  }
  LineClue clue(Iterable<int?> values) {
    final distinct = values.whereType<int>().toSet();
    return (distinct.length, distinct.fold(0, (sum, i) => sum + counts[i]!));
  }

  for (var y = 0; y < board.height; y++) {
    if (clue([
          for (var x = 0; x < board.width; x++) ids[y * board.width + x],
        ]) !=
        board.rows[y]) {
      return false;
    }
  }
  for (var x = 0; x < board.width; x++) {
    if (clue([
          for (var y = 0; y < board.height; y++) ids[y * board.width + x],
        ]) !=
        board.columns[x]) {
      return false;
    }
  }
  return true;
}
