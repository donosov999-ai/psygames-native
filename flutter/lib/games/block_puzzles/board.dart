import 'dart:math';

typedef BlockCell = Point<int>;

enum BlockMode {
  classic(8),
  squares(9),
  challenge(8),
  daily(8),
  wide(10),
  rotate(8);

  const BlockMode(this.size);
  final int size;
  String get gameId => 'block_puzzles_$name';
  String get route => this == classic
      ? '/games/block-puzzles'
      : '/games/block-puzzles?mode=$name';
  bool get ranked => this == challenge || this == rotate;
  bool get authored => ranked || this == daily;
  static const scoreGoals = [20, 35, 55, 80, 115, 150, 200, 260, 335, 425];
  int scoreGoal(int level) => scoreGoals[level.clamp(1, scoreGoals.length) - 1];
}

const blockShapes = <List<BlockCell>>[
  [Point(0, 0)],
  [Point(0, 0), Point(1, 0)],
  [Point(0, 0), Point(0, 1)],
  [Point(0, 0), Point(1, 0), Point(2, 0)],
  [Point(0, 0), Point(0, 1), Point(0, 2)],
  [Point(0, 0), Point(1, 0), Point(0, 1), Point(1, 1)],
  [Point(0, 0), Point(0, 1), Point(1, 1)],
  [Point(0, 0), Point(1, 0), Point(2, 0), Point(1, 1)],
  [Point(0, 0), Point(1, 0), Point(2, 0), Point(3, 0)],
  [Point(0, 0), Point(0, 1), Point(0, 2), Point(0, 3)],
  [Point(0, 0), Point(1, 0), Point(2, 0), Point(1, 1), Point(1, 2)],
  [Point(0, 0), Point(1, 0), Point(2, 0), Point(3, 0), Point(4, 0)],
  [Point(0, 0), Point(0, 1), Point(0, 2), Point(0, 3), Point(0, 4)],
  [
    Point(0, 0),
    Point(1, 0),
    Point(2, 0),
    Point(0, 1),
    Point(1, 1),
    Point(2, 1),
  ],
  [
    Point(0, 0),
    Point(1, 0),
    Point(0, 1),
    Point(1, 1),
    Point(0, 2),
    Point(1, 2),
  ],
  [Point(1, 0), Point(2, 0), Point(0, 1), Point(1, 1)],
  [
    Point(0, 0),
    Point(1, 0),
    Point(2, 0),
    Point(0, 1),
    Point(1, 1),
    Point(2, 1),
    Point(0, 2),
    Point(1, 2),
    Point(2, 2),
  ],
];

const classicBlockColorCount = 6;
const _classicShapeGroups = [
  [0, 1, 2, 3, 4, 8, 9, 11, 12],
  [6, 7, 10, 15],
  [5, 13, 14, 16],
];

// Retain the existing draw pools for the other modes and older Classic drafts.
const _wideShapes = [0, 1, 2, 3, 4, 5, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14];

final _orientations = [
  for (final shape in blockShapes) _uniqueOrientations(shape),
];

List<List<BlockCell>> _uniqueOrientations(List<BlockCell> shape) {
  final result = [shape];
  var rotated = shape;
  for (var turn = 1; turn < 4; turn++) {
    final height = rotated.map((cell) => cell.y).reduce(max);
    rotated = [for (final cell in rotated) Point(height - cell.y, cell.x)];
    if (!result.any((other) => other.every(rotated.contains))) {
      result.add(rotated);
    }
  }
  return result;
}

List<BlockCell> blockOrientation(int id, int orientation) =>
    _orientations[id][orientation];
int blockOrientationCount(int id) => _orientations[id].length;

typedef Clear = ({int groups, Set<BlockCell> cells});
typedef BlockMove = ({int slot, BlockCell anchor});

class BlockBoard {
  BlockBoard({
    required this.mode,
    required Set<BlockCell> occupied,
    required List<int?> tray,
    required this.seed,
    this.score = 0,
    this.series = 0,
    this.cleared = 0,
    this.moves = 0,
    this.maxGroups = 0,
    this.bestSeries = 0,
    this.rotations = 0,
    this.variedClassic = false,
    Map<BlockCell, int> painted = const {},
    Set<BlockCell> obstacles = const {},
    Set<BlockCell> marks = const {},
  }) : occupied = Set.unmodifiable(occupied),
       painted = Map.unmodifiable(painted),
       tray = List.unmodifiable(tray),
       marks = Set.unmodifiable(marks),
       obstacles = Set.unmodifiable(obstacles);

  final BlockMode mode;
  final Set<BlockCell> occupied, marks, obstacles;
  final List<int?> tray;
  final bool variedClassic;
  final Map<BlockCell, int> painted;
  int colorForSlot(int slot) =>
      ((seed >> 16) + slot * 2) % classicBlockColorCount;
  final int seed,
      score,
      series,
      cleared,
      moves,
      maxGroups,
      bestSeries,
      rotations;
  int get size => mode.size;

  static BlockBoard endless(BlockMode mode, int seed) => BlockBoard(
    mode: mode,
    occupied: {},
    tray: [],
    seed: seed,
    variedClassic: mode == BlockMode.classic,
  )._deal();

  bool inside(BlockCell c) => c.x >= 0 && c.y >= 0 && c.x < size && c.y < size;

  Set<BlockCell>? footprint(int slot, BlockCell anchor, {int orientation = 0}) {
    final id = tray[slot];
    if (id == null ||
        orientation < 0 ||
        orientation >= blockOrientationCount(id) ||
        (orientation != 0 && (mode != BlockMode.rotate || rotations == 0))) {
      return null;
    }
    final cells = {
      for (final offset in blockOrientation(id, orientation)) anchor + offset,
    };
    return cells.any(
          (c) => !inside(c) || occupied.contains(c) || obstacles.contains(c),
        )
        ? null
        : cells;
  }

  bool get hasMove {
    for (final (slot, id) in tray.indexed) {
      if (id == null) continue;
      final count = mode == BlockMode.rotate && rotations > 0
          ? blockOrientationCount(id)
          : 1;
      for (var orientation = 0; orientation < count; orientation++) {
        for (var y = 0; y < size; y++) {
          for (var x = 0; x < size; x++) {
            if (footprint(slot, Point(x, y), orientation: orientation) !=
                null) {
              return true;
            }
          }
        }
      }
    }
    return false;
  }

  Clear clearing(Set<BlockCell> placed) {
    final cells = {...occupied, ...placed};
    final groups = <Set<BlockCell>>[
      for (var y = 0; y < size; y++)
        {for (var x = 0; x < size; x++) Point(x, y)},
      for (var x = 0; x < size; x++)
        {for (var y = 0; y < size; y++) Point(x, y)},
      if (mode == BlockMode.squares)
        for (var y = 0; y < size; y += 3)
          for (var x = 0; x < size; x += 3)
            {for (var i = 0; i < 9; i++) Point(x + i % 3, y + i ~/ 3)},
    ].where(cells.containsAll).toList();
    return (
      groups: groups.length,
      cells: {for (final group in groups) ...group},
    );
  }

  BlockBoard? play(
    int slot,
    BlockCell anchor, {
    List<int?>? refill,
    int orientation = 0,
  }) {
    final placed = footprint(slot, anchor, orientation: orientation);
    if (placed == null) return null;
    final clear = clearing(placed);
    final nextSeries = clear.groups == 0 ? 0 : series + 1;
    final remaining = [...tray]..[slot] = null;
    final empty = remaining.every((piece) => piece == null);
    final next = BlockBoard(
      mode: mode,
      occupied: {...occupied, ...placed}.difference(clear.cells),
      variedClassic: variedClassic,
      painted: mode != BlockMode.classic
          ? const {}
          : {
              for (final entry in painted.entries)
                if (!clear.cells.contains(entry.key)) entry.key: entry.value,
              for (final cell in placed)
                if (!clear.cells.contains(cell)) cell: colorForSlot(slot),
            },
      tray: empty && refill != null ? refill : remaining,
      seed: seed,
      score:
          score +
          placed.length +
          clear.cells.length * 2 +
          max(0, clear.groups - 1) * 12 +
          max(0, nextSeries - 1) * 6,
      series: nextSeries,
      cleared: cleared + clear.groups,
      moves: moves + 1,
      marks: marks.difference(clear.cells),
      obstacles: obstacles,
      maxGroups: max(maxGroups, clear.groups),
      bestSeries: max(bestSeries, nextSeries),
      rotations: rotations - (orientation == 0 ? 0 : 1),
    );
    return empty && !mode.authored ? next._deal() : next;
  }

  BlockBoard _deal() {
    var next = seed;
    final pieces = <int>[];
    for (var i = 0; i < 3; i++) {
      next = (1664525 * next + 1013904223) & 0xffffffff;
      final group = _classicShapeGroups[i];
      pieces.add(
        variedClassic
            ? group[(next >> 16) % group.length]
            : mode == BlockMode.wide
            ? _wideShapes[(next >> 16) % _wideShapes.length]
            : (next >> 16) % 11,
      );
    }
    return BlockBoard(
      mode: mode,
      occupied: occupied,
      variedClassic: variedClassic,
      painted: painted,
      tray: pieces,
      seed: next,
      score: score,
      series: series,
      cleared: cleared,
      moves: moves,
      maxGroups: maxGroups,
      bestSeries: bestSeries,
    );
  }

  List<int> _encode(Set<BlockCell> cells) => [
    for (final c in cells) c.y * size + c.x,
  ];

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'cells': _encode(occupied),
    'marks': _encode(marks),
    'tray': tray,
    'seed': seed,
    'score': score,
    'series': series,
    'cleared': cleared,
    'moves': moves,
    if (variedClassic) 'variedClassic': true,
    if (painted.isNotEmpty)
      'painted': [
        for (final entry in painted.entries)
          [entry.key.y * size + entry.key.x, entry.value],
      ],
    if (obstacles.isNotEmpty) 'obstacles': _encode(obstacles),
    if (maxGroups != 0) 'maxGroups': maxGroups,
    if (bestSeries != 0) 'bestSeries': bestSeries,
    if (mode == BlockMode.rotate) 'rotations': rotations,
  };

  static BlockBoard? restore(BlockMode mode, Object? input) {
    if (input is! Map || input['mode'] != mode.name) return null;
    int counter(String key) {
      final value = input[key];
      if (value is! int || value < 0) throw const FormatException();
      return value;
    }

    Set<BlockCell> cells(String key) {
      final entries = input[key];
      if (entries is! List) throw const FormatException();
      return entries.map((id) {
        if (id is! int || id < 0 || id >= mode.size * mode.size) {
          throw const FormatException();
        }
        return BlockCell(id % mode.size, id ~/ mode.size);
      }).toSet();
    }

    try {
      final tray = input['tray'];
      if (tray is! List ||
          tray.length != 3 ||
          tray.any(
            (id) =>
                id != null &&
                (id is! int || id < 0 || id >= blockShapes.length),
          )) {
        return null;
      }
      final occupied = cells('cells');
      final marks = cells('marks');
      final obstacles = input.containsKey('obstacles')
          ? cells('obstacles')
          : const <BlockCell>{};
      if (!occupied.containsAll(marks) || occupied.any(obstacles.contains)) {
        return null;
      }
      final painted = <BlockCell, int>{};
      if ((mode == BlockMode.classic ? input['painted'] : null)
          case final List entries) {
        for (final entry in entries) {
          if (entry is! List || entry.length != 2) continue;
          final index = entry[0], color = entry[1];
          if (index is! int ||
              index < 0 ||
              index >= mode.size * mode.size ||
              color is! int ||
              color < 0 ||
              color >= classicBlockColorCount) {
            continue;
          }
          final cell = BlockCell(index % mode.size, index ~/ mode.size);
          if (occupied.contains(cell)) painted[cell] = color;
        }
      }
      return BlockBoard(
        mode: mode,
        occupied: occupied,
        variedClassic:
            mode == BlockMode.classic && input['variedClassic'] == true,
        painted: painted,
        marks: marks,
        tray: tray.cast<int?>(),
        seed: counter('seed'),
        score: counter('score'),
        series: counter('series'),
        cleared: counter('cleared'),
        moves: counter('moves'),
        obstacles: obstacles,
        maxGroups: input.containsKey('maxGroups') ? counter('maxGroups') : 0,
        bestSeries: input.containsKey('bestSeries')
            ? counter('bestSeries')
            : counter('series'),
        rotations: mode == BlockMode.rotate ? counter('rotations') : 0,
      );
    } on FormatException {
      return null;
    }
  }
}
