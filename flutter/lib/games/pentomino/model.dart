import 'dart:math';

import 'contact_packing.dart';
import 'letter_tiles.dart';
import 'sight_packing.dart';
import 'shape_filler.dart';

typedef Cell = Point<int>;
typedef Piece = List<Cell>;

enum PlacementGoal {
  maximal,
  sieve,
  snake,
  letters,
  packing,
  sums,
  diogen,
  rhombi,
  drop,
  halves,
  alphabet,
}

String pentominoLevelKey(PlacementGoal goal) =>
    goal == PlacementGoal.maximal ? 'pentomino' : 'pentomino_${goal.name}';

class PlacementPuzzle {
  const PlacementPuzzle(
    this.width,
    this.height,
    this.pieces,
    this.goal, {
    this.target = 0,
    this.letters = const [],
    this.rowTargets = const [],
    this.columnTargets = const [],
    this.weights = const [],
    this.endpoints = const [],
    this.diagonalTargets = const [],
    this.antiDiagonalTargets = const [],
    this.halfDistances = const [],
    this.blocked = const [],
    this.contact,
    this.sight,
    this.encloseMarkedCells = false,
  });

  final int width;
  final int height;
  final List<Piece> pieces;
  final PlacementGoal goal;
  final int target;
  final List<String> letters;
  final List<int> rowTargets;
  final List<int> columnTargets;
  final List<List<int>> weights;
  final List<Cell> endpoints;
  final List<int> diagonalTargets;
  final List<int> antiDiagonalTargets;
  final List<List<int>> halfDistances;
  final List<Cell> blocked;
  final ContactPuzzle? contact;
  final SightPuzzle? sight;
  final bool encloseMarkedCells;

  bool get split => halfDistances.isNotEmpty;
  int get divider => width ~/ 2;

  bool get hex => goal == PlacementGoal.rhombi;

  bool get canMirror => contact != null || sight != null || switch (goal) {
    PlacementGoal.maximal ||
    PlacementGoal.sieve ||
    PlacementGoal.snake ||
    PlacementGoal.drop ||
    PlacementGoal.halves => true,
    _ => false,
  };

  bool get noTouch => switch (goal) {
    PlacementGoal.diogen ||
    PlacementGoal.sums ||
    PlacementGoal.letters ||
    PlacementGoal.halves => true,
    _ => false,
  };

  bool get hasProjections => rowTargets.isNotEmpty;
  bool get hasWeights => weights.isNotEmpty;
  int weight(int piece, int index) => hasWeights ? weights[piece][index] : 1;

  Iterable<Cell> get cells sync* {
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final cell = Cell(x, y);
        if (contains(cell)) yield cell;
      }
    }
  }

  bool contains(Cell cell) =>
      cell.x >= 0 &&
      cell.x < width &&
      cell.y >= 0 &&
      cell.y < height &&
      !blocked.contains(cell);
}

const _bar = [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(3, 0), Cell(4, 0)];
const _cross = [Cell(1, 0), Cell(0, 1), Cell(1, 1), Cell(2, 1), Cell(1, 2)];
const _elbow = [Cell(0, 0), Cell(0, 1), Cell(0, 2), Cell(0, 3), Cell(1, 3)];

const _upsilon = [Cell(1, 0), Cell(0, 1), Cell(1, 1), Cell(1, 2), Cell(1, 3)];

const _rhombus = [Cell(0, 0), Cell(1, 0), Cell(0, 1), Cell(1, 1)];

const _ring = [
  Cell(0, 0),
  Cell(1, 0),
  Cell(2, 0),
  Cell(0, 1),
  Cell(2, 1),
  Cell(0, 2),
  Cell(1, 2),
  Cell(2, 2),
];

const _tee = [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(1, 1), Cell(1, 2)];

const _placementLessons = {
  PlacementGoal.maximal: PlacementPuzzle(
    5,
    3,
    [_bar, _cross, _elbow],
    PlacementGoal.maximal,
    target: 1,
  ),
  PlacementGoal.sieve: PlacementPuzzle(
    3,
    3,
    [_cross],
    PlacementGoal.sieve,
    target: 4,
  ),
  PlacementGoal.snake: PlacementPuzzle(
    6,
    5,
    [_bar, _elbow],
    PlacementGoal.snake,
    rowTargets: [5, 1, 1, 1, 2],
    columnTargets: [1, 1, 1, 1, 5, 1],
    endpoints: [Cell(0, 0), Cell(5, 4)],
  ),
  PlacementGoal.packing: PlacementPuzzle(
    6,
    3,
    [_elbow, _elbow],
    PlacementGoal.packing,
    target: 10,
  ),
  PlacementGoal.sums: PlacementPuzzle(
    4,
    3,
    [_tee],
    PlacementGoal.sums,
    rowTargets: [6, 4, 5],
    columnTargets: [0, 1, 11, 3],
    diagonalTargets: [0, 1, 2, 7, 5, 0],
    antiDiagonalTargets: [0, 0, 5, 5, 2, 3],
    weights: [
      [1, 2, 3, 4, 5],
    ],
  ),
  PlacementGoal.diogen: PlacementPuzzle(
    6,
    5,
    [_bar, _ring],
    PlacementGoal.diogen,
    rowTargets: [4, 3, 4, 1, 1],
    columnTargets: [5, 0, 0, 3, 2, 3],
  ),
  PlacementGoal.rhombi: PlacementPuzzle(
    4,
    3,
    [_rhombus, _rhombus],
    PlacementGoal.rhombi,
    rowTargets: [2, 4, 2],
    columnTargets: [2, 2, 2, 2],
    diagonalTargets: [1, 2, 1, 1, 2, 1],
  ),
  PlacementGoal.drop: PlacementPuzzle(
    4,
    4,
    [_upsilon, _cross, _upsilon],
    PlacementGoal.drop,
    target: 1,
  ),
  PlacementGoal.halves: PlacementPuzzle(
    7,
    3,
    [_cross, _tee],
    PlacementGoal.halves,
    halfDistances: [
      [1, 0, 1],
      [1, 1, 2],
      [3, 0, 3],
      [1, 1, 2],
    ],
  ),
};

const _directions = [Cell(0, 1), Cell(1, 0), Cell(0, -1), Cell(-1, 0)];
Map<PlacementGoal, PlacementPuzzle> get placementLessons => {
  ..._placementLessons,
  if (PentominoLetterTiles.data case final tiles?)
    PlacementGoal.letters: PlacementPuzzle(
      5, 3, const [_cross], PlacementGoal.letters, target: 5, letters: tiles.opening,
    ),
};
const _neighbors = [
  ..._directions,
  Cell(1, 1),
  Cell(1, -1),
  Cell(-1, 1),
  Cell(-1, -1),
];

Piece orient(
  Piece piece, {
  int turns = 0,
  bool mirror = false,
  bool hex = false,
}) {
  var offsets = [
    for (final cell in piece) Cell(mirror ? -cell.x : cell.x, cell.y),
  ];
  for (var turn = 0; turn < turns % (hex ? 6 : 4); turn++) {
    offsets = [
      for (final cell in offsets) Cell(-cell.y, hex ? cell.x + cell.y : cell.x),
    ];
  }
  final x = offsets.map((cell) => cell.x).reduce(min);
  final y = offsets.map((cell) => cell.y).reduce(min);
  return [for (final cell in offsets) cell - Cell(x, y)];
}

class PlacementBoard {
  const PlacementBoard(this.puzzle, [this.placed = const {}]);

  final PlacementPuzzle puzzle;
  final Map<int, Set<Cell>> placed;

  Set<Cell> get occupied => {for (final piece in placed.values) ...piece};
  bool get allPlaced => placed.length == puzzle.pieces.length;

  PlacementBoard? place(
    int piece,
    Cell origin, {
    int turns = 0,
    bool mirror = false,
  }) {
    if ((mirror && !puzzle.canMirror) ||
        piece < 0 ||
        piece >= puzzle.pieces.length ||
        placed.containsKey(piece)) {
      return null;
    }
    final gravity = puzzle.goal == PlacementGoal.drop;
    if (gravity && piece != placed.length) return null;
    final offset = gravity ? Cell(origin.x, 0) : origin;
    var cells = {
      for (final cell in orient(
        puzzle.pieces[piece],
        turns: turns,
        mirror: mirror,
        hex: puzzle.hex,
      ))
        offset + cell,
    };
    final filled = occupied;
    bool fits(Set<Cell> cells) =>
        cells.every(puzzle.contains) && !cells.any(filled.contains);
    if (!fits(cells)) return null;
    while (gravity) {
      final below = {for (final cell in cells) cell + const Cell(0, 1)};
      if (!fits(below)) break;
      cells = below;
    }
    if (puzzle.split) {
      final split = puzzle.divider;
      final sameHalf =
          cells.every((cell) => cell.x < split) ||
          cells.every((cell) => cell.x > split);
      if (!sameHalf) return null;
    }
    if (puzzle.noTouch &&
        filled.any(
          (cell) => _neighbors.any((step) => cells.contains(cell + step)),
        )) {
      return null;
    }
    final next = {...placed, piece: Set<Cell>.unmodifiable(cells)};
    if (puzzle.contact?.accepts(next) == false ||
        puzzle.sight?.accepts(next) == false) {
      return null;
    }
    return PlacementBoard(puzzle, Map.unmodifiable(next));
  }

  bool get anyFits {
    for (var piece = 0; piece < puzzle.pieces.length; piece++) {
      if (placed.containsKey(piece)) continue;
      for (final cell in puzzle.cells) {
        for (var turn = 0; turn < (puzzle.hex ? 6 : 4); turn++) {
          if (place(piece, cell, turns: turn) != null ||
              place(piece, cell, turns: turn, mirror: true) != null) {
            return true;
          }
        }
      }
    }
    return false;
  }

  int get score {
    final filled = occupied;
    if (filled.isEmpty) return 0;
    return switch (puzzle.goal) {
      PlacementGoal.alphabet => 0,
      PlacementGoal.maximal ||
      PlacementGoal.snake ||
      PlacementGoal.sums ||
      PlacementGoal.diogen ||
      PlacementGoal.rhombi ||
      PlacementGoal.halves => placed.length,
      PlacementGoal.drop =>
        List.generate(puzzle.height, (y) => y)
            .where(
              (y) => filled.where((cell) => cell.y == y).length == puzzle.width,
            )
            .length,
      PlacementGoal.sieve => _isolatedHoles,
      PlacementGoal.letters => coveredLetterScore(
        filled.map((cell) => puzzle.letters[cell.y][cell.x]),
      ),
      PlacementGoal.packing =>
        (1 +
                filled.map((c) => c.x).reduce(max) -
                filled.map((c) => c.x).reduce(min)) *
            (1 +
                filled.map((c) => c.y).reduce(max) -
                filled.map((c) => c.y).reduce(min)),
    };
  }

  ({int left, int top, int right, int bottom})? get occupiedRectangle {
    final cells = occupied;
    if (cells.isEmpty) return null;
    return (
      left: cells.map((cell) => cell.x).reduce(min),
      top: cells.map((cell) => cell.y).reduce(min),
      right: cells.map((cell) => cell.x).reduce(max),
      bottom: cells.map((cell) => cell.y).reduce(max),
    );
  }

  Set<Cell> get sieveHoles {
    final rectangle = occupiedRectangle;
    if (rectangle == null) return {};
    final filled = occupied;
    return {
      for (var y = rectangle.top; y <= rectangle.bottom; y++)
        for (var x = rectangle.left; x <= rectangle.right; x++)
          if (!filled.contains(Cell(x, y))) Cell(x, y),
    };
  }

  int get _isolatedHoles {
    final holes = sieveHoles;
    return holes
        .where(
          (cell) => _neighbors.every((step) => !holes.contains(cell + step)),
        )
        .length;
  }

  /// Shared glyphs can score once in each alphabet, provided each credit
  /// is backed by a different covered cell.
  static int coveredLetterScore(Iterable<String> letters) {
    final aliases = PentominoLetterTiles.data!.sharedGlyphs;
    final common = aliases.values.toSet();
    final counts = <String, int>{};
    for (final letter in letters) {
      final glyph = aliases[letter] ?? letter;
      final maximum = common.contains(glyph) ? 2 : 1;
      counts[glyph] = min(maximum, (counts[glyph] ?? 0) + 1);
    }
    return counts.values.fold(0, (sum, count) => sum + count);
  }

  bool get solved {
    if (placed.isEmpty) return false;
    if (puzzle.contact case final contact?) {
      return allPlaced && contact.accepts(placed, complete: true);
    }
    if (puzzle.sight case final sight?) {
      return allPlaced && sight.accepts(placed, complete: true);
    }
    if (puzzle.encloseMarkedCells) {
      return allPlaced &&
          enclosesExactly(puzzle.width, puzzle.height, occupied, puzzle.blocked.toSet());
    }
    return switch (puzzle.goal) {
      PlacementGoal.alphabet => false,
      PlacementGoal.halves =>
        allPlaced &&
            placed.values
                        .where((cells) => cells.first.x < puzzle.divider)
                        .length *
                    2 ==
                placed.length &&
            _distancesMatch,
      PlacementGoal.drop => score >= puzzle.target,
      PlacementGoal.maximal => placed.length <= puzzle.target && !anyFits,
      PlacementGoal.sieve =>
        allPlaced && score == sieveHoles.length && score >= puzzle.target,
      PlacementGoal.letters => score >= puzzle.target,
      PlacementGoal.snake =>
        allPlaced && _projectionsMatch && _isPath(occupied),
      PlacementGoal.packing => allPlaced && score <= puzzle.target,
      PlacementGoal.sums ||
      PlacementGoal.diogen ||
      PlacementGoal.rhombi => allPlaced && _projectionsMatch,
    };
  }

  Map<Cell, int> get values => {
    for (final entry in placed.entries)
      for (final (index, cell) in entry.value.indexed)
        cell: puzzle.weight(entry.key, index),
  };

  ({
    List<int> rows,
    List<int> columns,
    List<int> diagonals,
    List<int> antiDiagonals,
  })
  get projections {
    final rows = List.filled(puzzle.height, 0);
    final columns = List.filled(puzzle.width, 0);
    final diagonals = List.filled(puzzle.width + puzzle.height - 1, 0);
    final antiDiagonals = List.filled(diagonals.length, 0);
    for (final entry in values.entries) {
      rows[entry.key.y] += entry.value;
      columns[entry.key.x] += entry.value;
      diagonals[entry.key.x + entry.key.y] += entry.value;
      antiDiagonals[entry.key.x - entry.key.y + puzzle.height - 1] +=
          entry.value;
    }
    return (
      rows: rows,
      columns: columns,
      diagonals: diagonals,
      antiDiagonals: antiDiagonals,
    );
  }

  bool get _projectionsMatch {
    final (:rows, :columns, :diagonals, :antiDiagonals) = projections;
    return rows.indexed.every(
          (entry) => entry.$2 == puzzle.rowTargets[entry.$1],
        ) &&
        columns.indexed.every(
          (entry) => entry.$2 == puzzle.columnTargets[entry.$1],
        ) &&
        puzzle.diagonalTargets.indexed.every(
          (entry) => diagonals[entry.$1] == entry.$2,
        ) &&
        puzzle.antiDiagonalTargets.indexed.every(
          (entry) => antiDiagonals[entry.$1] == entry.$2,
        );
  }

  List<List<int>>? get edgeDistances {
    final size = puzzle.divider;
    final filled = occupied;
    List<int>? edge(int side, int length) {
      final sums = <int>[];
      for (var line = 0; line < length; line++) {
        var sum = 0;
        for (final origin in [0, size + 1]) {
          int? distance;
          final vertical = side.isEven;
          final depth = vertical ? puzzle.height : size;
          for (var d = 0; d < depth; d++) {
            final cell = switch (side) {
              0 => Cell(origin + line, d),
              1 => Cell(origin + size - 1 - d, line),
              2 => Cell(origin + line, puzzle.height - 1 - d),
              _ => Cell(origin + d, line),
            };
            if (filled.contains(cell)) {
              distance = d;
              break;
            }
          }
          if (distance == null) return null;
          sum += distance;
        }
        sums.add(sum);
      }
      return sums;
    }

    final sides = <List<int>>[];
    for (var side = 0; side < 4; side++) {
      final sums = edge(side, side.isEven ? size : puzzle.height);
      if (sums == null) return null;
      sides.add(sums);
    }
    return sides;
  }

  bool get _distancesMatch {
    final sums = edgeDistances;
    return sums != null &&
        puzzle.halfDistances.indexed.every(
          (side) => side.$2.indexed.every(
            (item) => sums[side.$1][item.$1] == item.$2,
          ),
        );
  }

  bool _isPath(Set<Cell> cells) {
    final adjacent = {
      for (final cell in cells)
        cell: [
          for (final step in _directions)
            if (cells.contains(cell + step) &&
                !(puzzle.endpoints.contains(cell) &&
                    puzzle.endpoints.contains(cell + step)))
              cell + step,
        ],
    };
    final ends = cells.where((cell) => adjacent[cell]!.length == 1).toList();
    if (ends.length != 2 ||
        !ends.every(puzzle.endpoints.contains) ||
        adjacent.values.any((neighbors) => neighbors.length > 2)) {
      return false;
    }
    final path = <Cell>[ends.first];
    while (path.last != ends.last) {
      final options = adjacent[path.last]!.where(
        (cell) => !path.contains(cell),
      );
      if (options.isEmpty) return false;
      path.add(options.first);
    }
    if (path.length != cells.length) return false;
    for (var i = 0; i < path.length; i++) {
      for (var j = i + 3; j < path.length; j++) {
        if (_neighbors.contains(path[j] - path[i]) &&
            !(i == 0 && j == path.length - 1)) {
          return false;
        }
      }
    }
    return true;
  }
}
