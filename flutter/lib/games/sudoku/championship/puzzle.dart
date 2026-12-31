import 'dart:math';

enum ChampionshipVariant {
  linked('sudoku-linked', 'sudokuLinked'),
  flower('sudoku-hex-flower', 'sudokuHexFlower'),
  polyomino('sudoku-parity-polyomino', 'sudokuParityPolyomino');

  const ChampionshipVariant(this.id, this.titleKey);
  final String id;
  final String titleKey;
  String get route => '/games/$id';
  String get gameId => id.replaceAll('-', '_');
  int get digits => switch (this) {
    linked => 6,
    flower => 7,
    polyomino => 9,
  };
}

typedef HexCell = ({int q, int r});

const hexNeighbors = <HexCell>[
  (q: 1, r: 0),
  (q: 0, r: 1),
  (q: -1, r: 1),
  (q: -1, r: 0),
  (q: 0, r: -1),
  (q: 1, r: -1),
];
const flowerCenters = <HexCell>[
  (q: 0, r: 0),
  (q: 2, r: -3),
  (q: 3, r: -1),
  (q: 1, r: 2),
  (q: -2, r: 3),
  (q: -3, r: 1),
  (q: -1, r: -2),
];
final flowerCells = List<HexCell>.unmodifiable([
  for (final center in flowerCenters) ...[
    center,
    for (final d in hexNeighbors) (q: center.q + d.q, r: center.r + d.r),
  ],
]);
final flowerCellIndex = {for (final (i, cell) in flowerCells.indexed) cell: i};
final flowerRegions = List<List<int>>.generate(
  7,
  (region) => List.generate(7, (cell) => region * 7 + cell),
);
final flowerLines = [
  for (final axis in <int Function(HexCell)>[
    (p) => p.r,
    (p) => p.q,
    (p) => p.r + p.q,
  ])
    for (final coordinate in flowerCells.map(axis).toSet())
      [
        for (final (i, cell) in flowerCells.indexed)
          if (axis(cell) == coordinate) i,
      ],
];

List<List<int>> squareGroups(int n, int blockRows, {int offset = 0}) {
  final blockColumns = n ~/ blockRows;
  return [
    for (var r = 0; r < n; r++)
      [for (var c = 0; c < n; c++) offset + r * n + c],
    for (var c = 0; c < n; c++)
      [for (var r = 0; r < n; r++) offset + r * n + c],
    for (var r = 0; r < n; r += blockRows)
      for (var c = 0; c < n; c += blockColumns)
        [
          for (var dr = 0; dr < blockRows; dr++)
            for (var dc = 0; dc < blockColumns; dc++)
              offset + (r + dr) * n + c + dc,
        ],
  ];
}

List<int> orthogonalNeighbors(int cell) => [
  if (cell >= 9) cell - 9,
  if (cell % 9 != 8) cell + 1,
  if (cell < 72) cell + 9,
  if (cell % 9 != 0) cell - 1,
];

List<List<int>> parityComponents(List<int> values, int size) {
  final seen = <int>{};
  final components = <List<int>>[];
  for (var cell = 0; cell < 81; cell++) {
    final value = values[cell];
    if (value == 0 || !seen.add(cell)) continue;
    final island = [cell];
    var closed = true;
    for (var cursor = 0; cursor < island.length; cursor++) {
      for (final neighbor in orthogonalNeighbors(island[cursor])) {
        final other = values[neighbor];
        if (other == 0) {
          closed = false;
        } else if (other.isOdd == value.isOdd && seen.add(neighbor)) {
          island.add(neighbor);
        }
      }
    }
    if (closed && island.length == size) components.add(island..sort());
  }
  return components;
}

typedef _Relation = ({int cell, bool Function(int, int) accepts});

class ChampionshipPuzzle {
  ChampionshipPuzzle({
    required this.variant,
    required List<int> givens,
    this.leftMask = const [],
    this.rightMask = const [],
    this.islandSize = 0,
    this.islands = const [],
  }) : givens = List.unmodifiable(givens) {
    final count = switch (variant) {
      ChampionshipVariant.linked => 108,
      ChampionshipVariant.flower => 49,
      ChampionshipVariant.polyomino => 81,
    };
    if (givens.length != count || givens.any((v) => v < 0 || v > digits)) {
      throw const FormatException('Invalid championship Sudoku clues');
    }
    final groups = switch (variant) {
      ChampionshipVariant.linked => [
        for (var grid = 0; grid < 3; grid++)
          ...squareGroups(6, 2, offset: grid * 36),
      ],
      ChampionshipVariant.flower => [...flowerRegions, ...flowerLines],
      ChampionshipVariant.polyomino => squareGroups(9, 3),
    };
    peers = List.generate(count, (_) => <int>{});
    for (final group in groups) {
      for (final cell in group) {
        peers[cell].addAll(group.where((other) => other != cell));
      }
    }
    _relations = List.generate(count, (_) => []);
    if (variant == ChampionshipVariant.linked) {
      if (leftMask.length != 36 || rightMask.length != 36) {
        throw const FormatException('Both linked masks must cover 36 cells');
      }
      for (var i = 0; i < 36; i++) {
        final left = leftMask[i];
        final right = rightMask[i];
        _connect(i, i + 36, (a, b) => (a == b - 1) == left);
        _connect(i + 72, i + 36, (a, b) => (a == b + 1) == right);
      }
    }
    if (variant == ChampionshipVariant.polyomino) {
      if (islandSize < 2 || islandSize > 5) {
        throw const FormatException('Invalid polyomino size');
      }
      final seen = <int>{};
      for (final component in islands) {
        if (component.length != islandSize ||
            component.any((i) => i < 0 || i >= 81 || !seen.add(i))) {
          throw const FormatException('Invalid marked polyomino');
        }
        final connected = {component.first};
        for (var pass = 0; pass < islandSize; pass++) {
          connected.addAll(
            connected
                .toList()
                .expand(orthogonalNeighbors)
                .where(component.contains),
          );
        }
        if (connected.length != islandSize) {
          throw const FormatException('Disconnected marked polyomino');
        }
        for (final cell in component) {
          for (final neighbor in orthogonalNeighbors(cell)) {
            final same = component.contains(neighbor);
            _connect(cell, neighbor, (a, b) => (a.isOdd == b.isOdd) == same);
          }
        }
      }
    }
    _marked = islands.map(_componentKey).toSet();
  }

  final ChampionshipVariant variant;
  final List<int> givens;
  final List<bool> leftMask;
  final List<bool> rightMask;
  final int islandSize;
  final List<List<int>> islands;
  late final List<Set<int>> peers;
  late final List<List<_Relation>> _relations;
  late final Set<String> _marked;
  int get digits => variant.digits;

  static String _componentKey(List<int> cells) =>
      (cells.toList()..sort()).join(',');

  void _connect(int a, int b, bool Function(int, int) accepts) {
    _relations[a].add((cell: b, accepts: accepts));
    _relations[b].add((cell: a, accepts: (x, y) => accepts(y, x)));
  }

  bool allows(List<int> values, int cell, int value) =>
      peers[cell].every((other) => values[other] != value) &&
      _relations[cell].every(
        (rel) => values[rel.cell] == 0 || rel.accepts(value, values[rel.cell]),
      );

  Set<int> conflicts(List<int> values) => {
    for (final (i, value) in values.indexed)
      if (value != 0 && !allows(values, i, value)) i,
    if (variant == ChampionshipVariant.polyomino)
      for (final cells in parityComponents(values, islandSize))
        if (!_marked.contains(_componentKey(cells))) ...cells,
  };

  bool isSolved(List<int> values) =>
      values.length == givens.length &&
      values.indexed.every(
        (entry) =>
            entry.$2 >= 1 &&
            entry.$2 <= digits &&
            (givens[entry.$1] == 0 || givens[entry.$1] == entry.$2),
      ) &&
      conflicts(values).isEmpty;

  /// Enumerate the whole linked board or flower together. Closed unmarked
  /// parity islands are rejected as soon as their perimeter is known.
  List<List<int>> solve({int limit = 2, Random? random}) {
    final values = givens.toList();
    if (conflicts(values).isNotEmpty) return [];
    final found = <List<int>>[];
    void visit() {
      int? next;
      var options = <int>[];
      for (final (cell, value) in values.indexed) {
        if (value != 0) continue;
        final candidates = [
          for (var digit = 1; digit <= digits; digit++)
            if (allows(values, cell, digit)) digit,
        ];
        if (candidates.isEmpty) return;
        if (next == null || candidates.length < options.length) {
          next = cell;
          options = candidates;
        }
      }
      if (next == null) {
        if (isSolved(values)) found.add(values.toList());
        return;
      }
      if (random != null) options.shuffle(random);
      for (final digit in options) {
        values[next] = digit;
        if (variant != ChampionshipVariant.polyomino ||
            parityComponents(
              values,
              islandSize,
            ).every((cells) => _marked.contains(_componentKey(cells)))) {
          visit();
        }
        if (found.length >= limit) break;
      }
      values[next] = 0;
    }

    visit();
    return found;
  }

  ChampionshipPuzzle withGivens(List<int> clues) => ChampionshipPuzzle(
    variant: variant,
    givens: clues,
    leftMask: leftMask,
    rightMask: rightMask,
    islandSize: islandSize,
    islands: islands,
  );

  Map<String, Object> toJson() => {
    'givens': givens,
    if (variant == ChampionshipVariant.linked) ...{
      'left': leftMask,
      'right': rightMask,
    },
    if (variant == ChampionshipVariant.polyomino) ...{
      'size': islandSize,
      'islands': islands,
    },
  };

  factory ChampionshipPuzzle.fromJson(
    ChampionshipVariant variant,
    Map<String, dynamic> row,
  ) => ChampionshipPuzzle(
    variant: variant,
    givens: (row['givens'] as List).cast<int>(),
    leftMask: (row['left'] as List? ?? const []).cast<bool>(),
    rightMask: (row['right'] as List? ?? const []).cast<bool>(),
    islandSize: row['size'] as int? ?? 0,
    islands: [
      for (final group in row['islands'] as List? ?? const [])
        (group as List).cast<int>(),
    ],
  );
}
