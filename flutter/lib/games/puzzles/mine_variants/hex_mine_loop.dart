typedef HexCell = (int, int);
typedef HexVertex = (int, int);
typedef HexEdge = (HexVertex, HexVertex);

class HexMineLoop {
  HexMineLoop(int radius, Map<HexCell, int> clues)
    : clues = Map.unmodifiable(clues),
      cells = Set.unmodifiable({
        for (var r = -radius; r <= radius; r++)
          for (var q = -radius; q <= radius; q++)
            if ((q + r).abs() <= radius) (q, r),
      });

  static const _directions = [
    (1, 0),
    (1, -1),
    (0, -1),
    (-1, 0),
    (-1, 1),
    (0, 1),
  ];
  static const _corners = [(1, 1), (0, 2), (-1, 1), (-1, -1), (0, -2), (1, -1)];

  final Set<HexCell> cells;
  final Map<HexCell, int> clues;

  late final Map<HexEdge, List<HexCell>> edges = _edgeOwners();

  static HexVertex center(HexCell cell) => (2 * cell.$1 + cell.$2, 3 * cell.$2);

  static List<HexVertex> vertices(HexCell cell) {
    final (x, y) = center(cell);
    return [for (final (dx, dy) in _corners) (x + dx, y + dy)];
  }

  static List<HexEdge> cellEdges(HexCell cell) {
    final corners = vertices(cell);
    return [
      for (var i = 0; i < corners.length; i++)
        _sortEdge(corners[i], corners[(i + 1) % corners.length]),
    ];
  }

  static HexEdge _sortEdge(HexVertex a, HexVertex b) =>
      a.$1 < b.$1 || (a.$1 == b.$1 && a.$2 < b.$2) ? (a, b) : (b, a);

  Map<HexEdge, List<HexCell>> _edgeOwners() {
    final owners = <HexEdge, List<HexCell>>{};
    for (final cell in cells) {
      for (final edge in cellEdges(cell)) {
        owners.putIfAbsent(edge, () => []).add(cell);
      }
    }
    return owners;
  }

  int nearbyMines(HexCell cell, Set<HexCell> mines) {
    final (q, r) = cell;
    return _directions
        .where((d) => mines.contains((q + d.$1, r + d.$2)))
        .length;
  }

  int nearbyEdges(HexCell cell, Set<HexEdge> loop) =>
      cellEdges(cell).where(loop.contains).length;

  bool isSingleLoop(Set<HexEdge> selected) {
    if (selected.isEmpty || !selected.every(edges.containsKey)) return false;
    final neighbors = <HexVertex, Set<HexVertex>>{};
    for (final (a, b) in selected) {
      neighbors.putIfAbsent(a, () => {}).add(b);
      neighbors.putIfAbsent(b, () => {}).add(a);
    }
    if (neighbors.values.any((adjacent) => adjacent.length != 2)) return false;
    final seen = <HexVertex>{};
    final pending = [neighbors.keys.first];
    while (pending.isNotEmpty) {
      final at = pending.removeLast();
      if (seen.add(at)) pending.addAll(neighbors[at]!);
    }
    return seen.length == neighbors.length;
  }

  Set<HexCell> enclosed(Set<HexEdge> loop) {
    final outside = <HexCell>{};
    final pending = [
      for (final edge in edges.entries)
        if (edge.value.length == 1 && !loop.contains(edge.key))
          edge.value.single,
    ];
    while (pending.isNotEmpty) {
      final cell = pending.removeLast();
      if (!outside.add(cell)) continue;
      for (final edge in cellEdges(cell)) {
        if (loop.contains(edge)) continue;
        pending.addAll(edges[edge]!.where((other) => !outside.contains(other)));
      }
    }
    return cells.difference(outside);
  }

  bool solves(Set<HexCell> mines, Set<HexEdge> loop) {
    if (mines.isEmpty ||
        !mines.every(
          (cell) => cells.contains(cell) && !clues.containsKey(cell),
        ) ||
        !isSingleLoop(loop)) {
      return false;
    }
    if (clues.entries.any(
      (clue) =>
          nearbyMines(clue.key, mines) != clue.value ||
          nearbyEdges(clue.key, loop) != clue.value,
    )) {
      return false;
    }
    return mines.intersection(enclosed(loop)).length * 2 == mines.length;
  }

  static final boards = [
    HexMineLoop(1, {(0, -1): 1, (0, 1): 2}),
    HexMineLoop(2, {
      (-2, 0): 0,
      (-2, 1): 1,
      (-2, 2): 1,
      (-1, -1): 1,
      (-1, 2): 2,
      (0, 0): 2,
      (0, 1): 3,
      (1, -2): 1,
      (1, 1): 2,
      (2, -2): 0,
      (2, -1): 1,
      (2, 0): 1,
    }),
  ];
}
