import 'dart:math' as math;

enum TriangleCutMode { areas, similar }

typedef LatticePoint = (int, int);
typedef LatticeEdge = (LatticePoint, LatticePoint);
typedef StraightCut = (int, int);
typedef TriangleCutBoard = ({int width, int height, Set<int> cells});

const arithmeticTriangleBoards = <TriangleCutBoard>[
  (
    width: 3,
    height: 3,
    cells: {0, 1, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 15, 16, 17},
  ),
  (
    width: 3,
    height: 3,
    cells: {0, 1, 3, 4, 5, 6, 7, 10, 11, 12, 13, 14, 15, 16, 17},
  ),
  (
    width: 4,
    height: 3,
    cells: {
      0,
      1,
      2,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      14,
      15,
      16,
      17,
      19,
      20,
      21,
      22,
      23,
    },
  ),
  (
    width: 4,
    height: 3,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      10,
      11,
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
    },
  ),
  (
    width: 4,
    height: 3,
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
      14,
      15,
      16,
      17,
      19,
      20,
      21,
      22,
      23,
    },
  ),
  (
    width: 4,
    height: 4,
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
      16,
      17,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
    },
  ),
  (
    width: 4,
    height: 4,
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
      22,
      23,
      27,
      28,
      29,
      30,
      31,
    },
  ),
  (
    width: 4,
    height: 4,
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
      11,
      13,
      14,
      15,
      16,
      18,
      19,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
    },
  ),
  (
    width: 5,
    height: 4,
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
      25,
      26,
      27,
      28,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      38,
    },
  ),
  (
    width: 5,
    height: 4,
    cells: {
      0,
      1,
      2,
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
      32,
      33,
      35,
      36,
      37,
      38,
      39,
    },
  ),
];
const similarTriangleBoards = <TriangleCutBoard>[
  (
    width: 3,
    height: 5,
    cells: {5, 9, 10, 11, 13, 14, 15, 16, 17, 18, 19, 20, 24},
  ),
  (
    width: 3,
    height: 5,
    cells: {5, 9, 10, 11, 13, 14, 15, 16, 17, 20, 21, 22, 26},
  ),
  (
    width: 4,
    height: 6,
    cells: {
      7,
      13,
      14,
      15,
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
      34,
      35,
      36,
      42,
    },
  ),
  (
    width: 4,
    height: 6,
    cells: {
      7,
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
      24,
      25,
      26,
      27,
      28,
      32,
      33,
      34,
      40,
    },
  ),
  (
    width: 4,
    height: 7,
    cells: {
      7,
      13,
      14,
      15,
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
      34,
      35,
      36,
      37,
      38,
      42,
      43,
      44,
      50,
    },
  ),
  (
    width: 5,
    height: 7,
    cells: {
      9,
      17,
      18,
      19,
      25,
      26,
      27,
      28,
      29,
      33,
      34,
      35,
      36,
      37,
      38,
      39,
      41,
      42,
      43,
      44,
      45,
      46,
      47,
      48,
      49,
      54,
      55,
      56,
      64,
    },
  ),
  (
    width: 5,
    height: 8,
    cells: {
      7,
      15,
      16,
      17,
      23,
      24,
      25,
      26,
      27,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      38,
      40,
      41,
      42,
      43,
      44,
      45,
      46,
      50,
      51,
      52,
      53,
      54,
      60,
      61,
      62,
      70,
    },
  ),
  (
    width: 5,
    height: 8,
    cells: {
      9,
      17,
      18,
      19,
      25,
      26,
      27,
      28,
      29,
      33,
      34,
      35,
      36,
      37,
      38,
      39,
      41,
      42,
      43,
      44,
      45,
      46,
      47,
      48,
      49,
      54,
      55,
      56,
      57,
      58,
      64,
      65,
      66,
      74,
    },
  ),
  (
    width: 5,
    height: 9,
    cells: {
      7,
      15,
      16,
      17,
      23,
      24,
      25,
      26,
      27,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      40,
      41,
      42,
      43,
      44,
      45,
      46,
      47,
      48,
      50,
      51,
      52,
      53,
      54,
      55,
      56,
      60,
      61,
      62,
      63,
      64,
      70,
      71,
      72,
      80,
    },
  ),
  (
    width: 5,
    height: 9,
    cells: {
      9,
      17,
      18,
      19,
      25,
      26,
      27,
      28,
      29,
      33,
      34,
      35,
      36,
      37,
      38,
      39,
      41,
      42,
      43,
      44,
      45,
      46,
      47,
      48,
      49,
      52,
      53,
      54,
      55,
      56,
      57,
      58,
      62,
      63,
      64,
      65,
      66,
      72,
      73,
      74,
      82,
    },
  ),
];

List<LatticePoint> triangleVertices(TriangleCutBoard board, int cell) {
  final x = cell ~/ 2 % board.width;
  final y = cell ~/ 2 ~/ board.width;
  return cell.isEven
      ? [(x, y), (x + 1, y), (x, y + 1)]
      : [(x + 1, y), (x, y + 1), (x + 1, y + 1)];
}

int _pointOrder(LatticePoint a, LatticePoint b) =>
    a.$1 == b.$1 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1);

LatticeEdge _edge(LatticePoint a, LatticePoint b) =>
    _pointOrder(a, b) < 0 ? (a, b) : (b, a);

Iterable<LatticeEdge> triangleEdges(TriangleCutBoard board, int cell) sync* {
  final points = triangleVertices(board, cell);
  for (var i = 0; i < points.length; i++) {
    yield _edge(points[i], points[(i + 1) % points.length]);
  }
}

int latticeAxis(int dir, LatticePoint p) => switch (dir) {
  0 => p.$2,
  1 => p.$1,
  _ => p.$1 + p.$2,
};

bool _hasCut(Set<StraightCut> cuts, LatticeEdge edge) {
  for (var dir = 0; dir < 3; dir++) {
    final axis = latticeAxis(dir, edge.$1);
    if (axis == latticeAxis(dir, edge.$2) && cuts.contains((dir, axis))) {
      return true;
    }
  }
  return false;
}

Set<StraightCut> triangleCutOptions(TriangleCutBoard board) {
  final encountered = <LatticeEdge>{};
  final available = <StraightCut>{};
  for (final cell in board.cells) {
    for (final edge in triangleEdges(board, cell)) {
      if (encountered.add(edge)) continue;
      for (var dir = 0; dir < 3; dir++) {
        final axis = latticeAxis(dir, edge.$1);
        if (axis == latticeAxis(dir, edge.$2)) available.add((dir, axis));
      }
    }
  }
  return available;
}

List<Set<int>> triangleCutRegions(
  TriangleCutBoard board,
  Set<StraightCut> cuts,
) {
  final edgeOwner = <LatticeEdge, int>{};
  final neighbors = {for (final cell in board.cells) cell: <int>[]};
  for (final cell in board.cells) {
    for (final edge in triangleEdges(board, cell)) {
      final other = edgeOwner[edge];
      if (other == null) {
        edgeOwner[edge] = cell;
      } else if (!_hasCut(cuts, edge)) {
        neighbors[cell]!.add(other);
        neighbors[other]!.add(cell);
      }
    }
  }
  final remain = {...board.cells};
  final regions = <Set<int>>[];
  while (remain.isNotEmpty) {
    final first = remain.first;
    final queue = [first];
    remain.remove(first);
    for (var i = 0; i < queue.length; i++) {
      for (final next in neighbors[queue[i]]!) {
        if (remain.remove(next)) queue.add(next);
      }
    }
    regions.add(queue.toSet());
  }
  return regions;
}

int _cross(LatticePoint a, LatticePoint b, LatticePoint c) =>
    (b.$1 - a.$1) * (c.$2 - a.$2) - (b.$2 - a.$2) * (c.$1 - a.$1);

Set<LatticeEdge> _outline(TriangleCutBoard board, Set<int> cells) {
  final edges = <LatticeEdge>{};
  for (final c in cells) {
    for (final edge in triangleEdges(board, c)) {
      if (!edges.remove(edge)) edges.add(edge);
    }
  }
  final connections = <LatticePoint, Set<LatticePoint>>{};
  for (final (a, b) in edges) {
    connections.putIfAbsent(a, () => {}).add(b);
    connections.putIfAbsent(b, () => {}).add(a);
  }
  // Fuse straight boundary segments before reducing to a scale-free shape.
  for (final vertex in connections.keys.toList()) {
    final next = connections[vertex]!;
    if (next.length != 2) continue;
    final a = next.first, b = next.last;
    if (_cross(a, vertex, b) != 0) continue;
    connections[a]!
      ..remove(vertex)
      ..add(b);
    connections[b]!
      ..remove(vertex)
      ..add(a);
    connections.remove(vertex);
  }
  return {
    for (final entry in connections.entries)
      for (final next in entry.value) _edge(entry.key, next),
  };
}

LatticePoint _rotate(LatticePoint vertex, int turn, bool reflect) {
  var (x, y) = reflect ? (vertex.$2, vertex.$1) : vertex;
  for (var i = 0; i < turn; i++) {
    (x, y) = (-y, x + y);
  }
  return (x, y);
}

String similarTriangleShape(TriangleCutBoard board, Set<int> cells) {
  final edges = _outline(board, cells);
  final signatures = <String>[];
  for (final reflect in [false, true]) {
    for (var turn = 0; turn < 6; turn++) {
      final shape = [
        for (final (a, b) in edges)
          (_rotate(a, turn, reflect), _rotate(b, turn, reflect)),
      ];
      final points = [
        for (final (a, b) in shape) ...[a, b],
      ];
      final x = points.map((p) => p.$1).reduce(math.min);
      final y = points.map((p) => p.$2).reduce(math.min);
      var scale = 0;
      for (final p in points) {
        scale = scale.gcd(p.$1 - x).gcd(p.$2 - y);
      }
      LatticePoint normalize(LatticePoint vertex) =>
          ((vertex.$1 - x) ~/ scale, (vertex.$2 - y) ~/ scale);
      final key = [
        for (final (a, b) in shape)
          _edge(normalize(a), normalize(b)).toString(),
      ]..sort();
      signatures.add(key.join(';'));
    }
  }
  signatures.sort();
  return signatures.first;
}

bool triangularCutsSolved(
  TriangleCutMode mode,
  TriangleCutBoard board,
  Set<StraightCut> cuts,
) {
  if (cuts.isEmpty || !cuts.every(triangleCutOptions(board).contains)) {
    return false;
  }
  final parts = triangleCutRegions(board, cuts);
  final areas = parts.map((p) => p.length).toList()..sort();
  if (mode == TriangleCutMode.areas) {
    if (cuts.length != 3 ||
        cuts.map((cut) => cut.$1).toSet().length != 3 ||
        areas.length < 3) {
      return false;
    }
    if (cuts.any(
      (cut) =>
          triangleCutRegions(board, {...cuts}..remove(cut)).length ==
          parts.length,
    )) {
      return false;
    }
    final delta = areas[1] - areas[0];
    if (delta <= 0) return false;
    for (var i = 2; i < areas.length; i++) {
      if (areas[i] - areas[i - 1] != delta) return false;
    }
    return true;
  }
  return areas.length >= 2 &&
      areas.toSet().length == areas.length &&
      parts.map((p) => similarTriangleShape(board, p)).toSet().length == 1;
}
