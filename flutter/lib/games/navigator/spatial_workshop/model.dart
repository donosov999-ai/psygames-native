import 'dart:collection';

part 'archive_models.dart';
part 'archive_boards.dart';

enum WorkshopMode {
  beacons('beacons', 'workshopBeacons'),
  masks('shape-masks', 'workshopMasks'),
  gravity('turning-floor', 'workshopGravity'),
  rollers('rollers', 'workshopRollers'),
  paint('overpaint', 'workshopPaint'),
  seeker('moving-target', 'workshopSeeker'),
  pairs('shape-pairs', 'workshopPairs'),
  strokes('stroke-arrangement', 'workshopStrokes'),
  assembly('picture-assembly', 'workshopAssembly'),
  counts('square-counts', 'workshopCounts'),
  pixels('pixel-stages', 'workshopPixels'),
  tileLanguage('tile-language', 'archiveTileLanguage'),
  balloons('balloon-frame', 'archiveBalloons'),
  bricks('brick-transfer', 'archiveBricks'),
  zones('zone-search', 'archiveZones'),
  supplies('ring-supplies', 'archiveSupplies'),
  logicLamps('logic-lamps', 'archiveLamps'),
  tokens('token-transitions', 'archiveTokens'),
  separator('separating-line', 'archiveSeparator'),
  building('building-order', 'archiveBuilding'),
  flowers('flower-copy', 'archiveFlowers'),
  keys('key-paths', 'archiveKeys'),
  pyramid('pyramid-paths', 'archivePyramid'),
  parts('part-transform', 'archiveParts'),
  routeRead('route-reading', 'archiveRouteRead'),
  layers('crossing-traces', 'archiveTraces'),
  tree('tree-growth', 'archiveTree');

  const WorkshopMode(this.slug, this.key);
  final String slug, key;
  String get route => '/games/spatial-$slug';
  String get gameId => 'spatial_${slug.replaceAll('-', '_')}';
  String get rulesKey => '${key}Rules';
}

typedef WorkshopMove = ({List<int> cells, bool won, bool legal, bool failed});
typedef _SearchState<T> = ({T state, List<int> actions});

abstract class WorkshopPuzzle {
  const WorkshopPuzzle(this.width, this.height, this.choices);
  final int width, height, choices;
  List<int>? get target => null;
  List<int> get solution;
  WorkshopMove play(List<int> actions);
}

WorkshopMove _state(
  List<int> cells, {
  bool won = false,
  bool legal = true,
  bool failed = false,
}) => (cells: cells, won: won, legal: legal, failed: failed);

bool _same(List<int> a, List<int> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

List<int> _shortest<T>(
  T initial,
  int choices,
  T? Function(T, int) advance,
  bool Function(T) won,
) {
  final queue = Queue<_SearchState<T>>()..add((state: initial, actions: []));
  final seen = {initial};
  while (queue.isNotEmpty) {
    final (:state, :actions) = queue.removeFirst();
    if (won(state)) return actions;
    for (var i = 0; i < choices; i++) {
      final next = advance(state, i);
      if (next != null && seen.add(next)) {
        queue.add((state: next, actions: [...actions, i]));
      }
    }
  }
  throw StateError('Workshop board has no solution');
}

typedef Beacon = ({int cell, int range, bool visible});

class BeaconField extends WorkshopPuzzle {
  const BeaconField(int side, this.beacons, this.islands)
    : super(side, side, side * side);
  final List<Beacon> beacons;
  final List<int> islands;

  bool sees(int cell, Beacon beacon) =>
      (cell % width - beacon.cell % width).abs() +
          (cell ~/ width - beacon.cell ~/ width).abs() <=
      beacon.range;

  @override
  List<int> get solution => [
    for (var cell = 0; cell < width * height; cell++)
      if (!islands.contains(cell) &&
          beacons.every((b) => sees(cell, b) == b.visible))
        cell,
  ];

  @override
  WorkshopMove play(List<int> actions) {
    final guess = actions.lastOrNull;
    final legal = guess == null || !islands.contains(guess);
    final won = guess != null && legal && solution.contains(guess);
    return _state(
      [
        for (var cell = 0; cell < width * height; cell++)
          if (cell == guess) 3 else if (islands.contains(cell)) 1 else 0,
      ],
      won: won,
      legal: legal,
      failed: guess != null && !won,
    );
  }
}

class ShapeMasks extends WorkshopPuzzle {
  ShapeMasks(int side, this.pieces, this.steps)
    : super(side, side, pieces.length * 2);
  final List<Set<int>> pieces;
  final List<int> steps;

  List<int> _apply(List<int> actions) {
    final cells = List.filled(width * height, 0);
    for (final action in actions) {
      for (final i in pieces[action ~/ 2]) {
        cells[i] = action.isEven ? 1 : 0;
      }
    }
    return cells;
  }

  @override
  late final List<int> target = _apply(steps);
  @override
  List<int> get solution => steps;

  @override
  WorkshopMove play(List<int> actions) {
    final cells = _apply(actions);
    return _state(cells, won: _same(cells, target));
  }
}

class TurningFloor extends WorkshopPuzzle {
  TurningFloor(int size, this.sequence) : super(size, size, 3);
  final List<int> sequence;

  List<int>? step(List<int> cells, int color, bool clockwise) {
    final n = width;
    final opening = clockwise ? 0 : n - 1;
    if (cells[opening] != 0) return null;
    final rotated = List.filled(n * n, 0);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final index = y * n + x;
        final end = clockwise ? x * n + n - 1 - y : (n - 1 - x) * n + y;
        rotated[end] = index == opening ? color + 1 : cells[index];
      }
    }
    final fallen = List.filled(n * n, 0);
    for (var x = 0; x < n; x++) {
      var bottom = n - 1;
      for (var y = n - 1; y >= 0; y--) {
        final color = rotated[y * n + x];
        if (color != 0) {
          fallen[bottom * n + x] = color;
          bottom--;
        }
      }
    }
    return fallen;
  }

  List<int>? _apply(List<int> actions) {
    var cells = List.filled(width * height, 0);
    for (final (i, color) in actions.indexed) {
      final next = step(cells, color, i.isEven);
      if (next == null) return null;
      cells = next;
    }
    return cells;
  }

  @override
  late final List<int> target = _apply(sequence)!;
  @override
  List<int> get solution => sequence;

  @override
  WorkshopMove play(List<int> actions) {
    final board = _apply(actions);
    final won = board != null && _same(board, target);
    final legal = board != null && actions.length <= sequence.length;
    return _state(
      board ?? const [],
      won: won,
      legal: legal,
      failed: actions.length == sequence.length && !won,
    );
  }
}

typedef Socket = ({int from, int to, int direction});
typedef _Ball = ({int roller, int phase});

class Rollers extends WorkshopPuzzle {
  Rollers(this.slots, this.sockets, this.exit, this.buckets) : super(3, 3, 2);

  final List<int> slots, buckets;
  final List<Socket> sockets;
  final int exit;
  static const _start = (roller: 0, phase: 0);

  _Ball _step(_Ball ball, int action) {
    if (buckets.contains(ball.roller)) return ball;
    final phase = (ball.phase + (action == 0 ? 1 : 5)) % 6;
    var roller = ball.roller;
    for (final socket in sockets) {
      if (socket.from != roller ||
          (slots[roller] + phase) % 6 != socket.direction) {
        continue;
      }
      if (buckets.contains(socket.to) ||
          (slots[socket.to] + phase) % 6 == (socket.direction + 3) % 6) {
        roller = socket.to;
        break;
      }
    }
    return (roller: roller, phase: phase);
  }

  @override
  late final List<int> solution = _shortest(
    _start,
    choices,
    _step,
    (ball) => ball.roller == exit,
  );

  @override
  WorkshopMove play(List<int> actions) {
    final ball = actions.fold(_start, _step);
    return _state(
      [ball.roller, ball.phase],
      won: ball.roller == exit,
      failed: buckets.contains(ball.roller) && ball.roller != exit,
    );
  }
}

class Overpaint extends WorkshopPuzzle {
  Overpaint(int cols, int rows, this.strokes) : super(cols, rows, cols + rows);
  final List<int> strokes;

  List<int> _apply(List<int> actions) {
    final cells = List.filled(width * height, 0);
    for (final action in actions) {
      if (action < height) {
        cells.fillRange(action * width, (action + 1) * width, 1);
      } else {
        for (var y = 0; y < height; y++) {
          cells[y * width + action - height] = 2;
        }
      }
    }
    return cells;
  }

  @override
  late final List<int> target = _apply(strokes);
  @override
  List<int> get solution => strokes;

  @override
  WorkshopMove play(List<int> actions) {
    final cells = _apply(actions);
    return _state(cells, won: _same(cells, target));
  }
}

class MovingTarget extends WorkshopPuzzle {
  MovingTarget(int boxes) : super(boxes, 1, boxes);

  int get initial => (1 << width) - 1;

  int advance(int possible, int guess) {
    final missing = possible & ~(1 << guess);
    return ((missing << 1) | (missing >> 1)) & initial;
  }

  @override
  late final List<int> solution = _shortest(
    initial,
    choices,
    advance,
    (possible) => possible == 0,
  );

  @override
  WorkshopMove play(List<int> actions) {
    final possible = actions.fold(initial, advance);
    return _state(
      List.filled(width, 0),
      won: possible == 0 && actions.length <= solution.length,
      failed: possible != 0 && actions.length == solution.length,
      legal: actions.length <= solution.length,
    );
  }
}

Beacon _beacon(int cell, int range, bool visible) =>
    (cell: cell, range: range, visible: visible);

List<Socket> _sockets(List<(int, int, int)> values) => [
  for (final (a, b, direction) in values)
    (from: a, to: b, direction: direction),
];

final workshopBoards = <WorkshopMode, List<WorkshopPuzzle>>{
  ..._archiveBoards(),
  WorkshopMode.beacons: [
    BeaconField(
      4,
      [_beacon(0, 2, true), _beacon(9, 2, true), _beacon(5, 1, false)],
      [0, 5, 9],
    ),
    BeaconField(
      5,
      [
        _beacon(0, 1, false),
        _beacon(24, 3, true),
        _beacon(10, 3, true),
        _beacon(16, 1, false),
      ],
      [0, 24, 10, 16],
    ),
    BeaconField(
      5,
      [
        _beacon(2, 1, false),
        _beacon(19, 1, false),
        _beacon(4, 4, true),
        _beacon(23, 3, true),
        _beacon(11, 1, true),
      ],
      [2, 19, 4, 23, 11, 7],
    ),
  ],
  WorkshopMode.masks: [
    ShapeMasks(
      4,
      [
        {0, 1, 2, 4, 5, 6, 8, 9, 10},
        {5, 6, 9, 10},
        {9, 10, 13, 14},
      ],
      [0, 3, 4],
    ),
    ShapeMasks(
      5,
      [
        {0, 1, 2, 3, 5, 6, 7, 8, 10, 11, 12, 13},
        {7, 8, 9, 12, 13, 14, 17, 18, 19},
        {6, 7, 11, 12},
      ],
      [0, 2, 5],
    ),
    ShapeMasks(
      5,
      [
        {1, 2, 3, 5, 6, 7, 8, 9, 11, 12, 13, 17},
        {2, 7, 12, 17, 22},
        {11, 12, 13, 16, 17, 18, 21, 22, 23},
      ],
      [0, 4, 3],
    ),
  ],
  WorkshopMode.gravity: [
    TurningFloor(3, [0, 1, 2, 1]),
    TurningFloor(3, [1, 2, 0, 1, 0, 2]),
    TurningFloor(4, [1, 0, 2, 1, 2, 0, 0, 2]),
  ],
  WorkshopMode.rollers: [
    Rollers(
      [0, 0, 0, 3, 0, 0, 0, 0, 0],
      _sockets([(0, 3, 2), (3, 7, 1)]),
      7,
      [6, 7, 8],
    ),
    Rollers(
      [0, 0, 0, 3, 3, 0, 0, 0, 0],
      _sockets([(0, 3, 2), (0, 4, 1), (3, 6, 2), (4, 8, 1)]),
      8,
      [6, 7, 8],
    ),
    Rollers(
      [4, 0, 0, 1, 1, 0, 0, 0, 0],
      _sockets([(0, 3, 2), (0, 4, 1), (3, 6, 1), (4, 8, 2)]),
      6,
      [6, 7, 8],
    ),
  ],
  WorkshopMode.paint: [
    Overpaint(3, 3, [1, 5, 0, 3]),
    Overpaint(4, 3, [2, 4, 5, 0, 3, 1]),
    Overpaint(4, 4, [5, 2, 4, 0, 7, 1, 6, 3]),
  ],
  WorkshopMode.seeker: [MovingTarget(5), MovingTarget(6), MovingTarget(7)],
  WorkshopMode.pairs: [
    ShapePair(_hook, [(0, 0), (1, 0), (2, 0), (0, 1)]),
    ShapePair(_hook, _reflectedHook),
    ShapePair(_hook, _reflectedHook, allowMirror: true),
    ShapePair(_hook, [(0, 0), (1, 0), (2, 0), (3, 0)], allowMirror: true),
  ],
  WorkshopMode.strokes: [
    StrokeArrangement(
      [
        [((0, 0), (2, -2)), ((2, -2), (4, 0))],
        [((0, 0), (0, 2)), ((0, 2), (4, 2)), ((4, 2), (4, 0))],
      ],
      [_pose(0, 5), _pose(6, 0, 1)],
      [_pose(1, 3), _pose(1, 3)],
    ),
    StrokeArrangement(
      [
        [((0, 0), (-1, 3)), ((0, 0), (1, 3))],
        [((0, 0), (-2, 1)), ((0, 0), (2, 1))],
        [((-2, 0), (-1, 1)), ((-1, 1), (2, 1)), ((2, 1), (3, 0))],
      ],
      [_pose(1, 3, 3), _pose(3, 5, 2), _pose(2, 2, 1)],
      [_pose(3, 1), _pose(3, 3), _pose(3, 4)],
    ),
    StrokeArrangement(
      [
        [((0, 0), (2, 0)), ((2, 0), (3, 2))],
        [((0, 0), (1, 2)), ((1, 2), (4, 2)), ((4, 2), (5, 0))],
        [((0, 0), (1, -1)), ((1, -1), (2, 0))],
      ],
      [_pose(4, 1, 1), _pose(1, 0), _pose(4, 3, 1)],
      [_pose(1, 2), _pose(0, 4), _pose(2, 2)],
    ),
  ],
  WorkshopMode.assembly: [
    PictureAssembly(3, 0, [4, 0, 7, 1, 6, 3, 8, 2, 5]),
    PictureAssembly(3, 1, [8, 2, 5, 1, 4, 3, 0, 7, 6]),
    PictureAssembly(4, 2, [
      5,
      13,
      0,
      11,
      14,
      3,
      7,
      10,
      15,
      6,
      4,
      1,
      12,
      8,
      2,
      9,
    ]),
  ],
  WorkshopMode.counts: [
    SquareCounts(3, [0, 1, 5, 7]),
    SquareCounts(4, [1, 2, 4, 7, 8, 10, 14]),
    SquareCounts(4, [0, 1, 3, 6, 8, 11, 12, 13, 14]),
  ],
  WorkshopMode.pixels: [
    PixelStages(3, [0, 1, 3, 8], 1),
    PixelStages(4, [0, 1, 4, 6, 7, 15], 2),
    PixelStages(4, [3, 2, 7, 5, 4, 12], 3),
  ],
};

typedef Tile = (int, int);

class ShapePair extends WorkshopPuzzle {
  ShapePair(this.first, this.second, {this.allowMirror = false})
    : super(4, 4, 2);
  final List<Tile> first, second;
  final bool allowMirror;

  List<int> pattern(List<Tile> tiles) {
    final cells = List.filled(width * height, 0);
    for (final (x, y) in _normalize(tiles)) {
      cells[y * width + x] = 1;
    }
    return cells;
  }

  @override
  List<int> get target => pattern(second);

  @override
  List<int> get solution => [_matches() ? 0 : 1];

  bool _matches() {
    final comparison = _normalize(second).toSet();
    for (var mirror = 0; mirror <= (allowMirror ? 1 : 0); mirror++) {
      var shape = [for (final (x, y) in first) (mirror == 1 ? -x : x, y)];
      for (var i = 0; i < 4; i++) {
        if (shape.length == comparison.length &&
            _normalize(shape).every(comparison.contains)) {
          return true;
        }
        shape = [for (final (x, y) in shape) (-y, x)];
      }
    }
    return false;
  }

  List<Tile> _normalize(List<Tile> cells) {
    var (minX, minY) = cells.first;
    for (final (x, y) in cells) {
      if (x < minX) minX = x;
      if (y < minY) minY = y;
    }
    return [for (final (x, y) in cells) (x - minX, y - minY)];
  }

  @override
  WorkshopMove play(List<int> actions) {
    final chose = actions.lastOrNull;
    final won = chose == solution.single;
    return _state(pattern(first), won: won, failed: chose != null && !won);
  }
}

const _hook = [(0, 0), (0, 1), (0, 2), (1, 2)];
const _reflectedHook = [(1, 0), (1, 1), (1, 2), (0, 2)];

typedef Stroke = (Tile, Tile);
typedef StrokePose = ({int x, int y, int quarter});

class StrokeArrangement extends WorkshopPuzzle {
  StrokeArrangement(this.groups, this.homes, this.goalPoses)
    : super(7, 7, groups.length * 5);
  final List<List<Stroke>> groups;
  final List<StrokePose> homes, goalPoses;

  Iterable<Stroke> positioned(int group, StrokePose pose) => groups[group].map(
    (segment) => (_place(segment.$1, pose), _place(segment.$2, pose)),
  );

  Tile _place(Tile tile, StrokePose pose) {
    final (x, y) = switch (pose.quarter) {
      0 => tile,
      1 => (-tile.$2, tile.$1),
      2 => (-tile.$1, -tile.$2),
      _ => (tile.$2, -tile.$1),
    };
    return (pose.x + x, pose.y + y);
  }

  StrokePose? move(int group, StrokePose pose, int action) {
    final next = switch (action) {
      0 => (x: pose.x, y: pose.y - 1, quarter: pose.quarter),
      1 => (x: pose.x + 1, y: pose.y, quarter: pose.quarter),
      2 => (x: pose.x, y: pose.y + 1, quarter: pose.quarter),
      3 => (x: pose.x - 1, y: pose.y, quarter: pose.quarter),
      _ => (x: pose.x, y: pose.y, quarter: (pose.quarter + 1) % 4),
    };
    final inside = positioned(group, next).every((segment) {
      final (a, b) = segment;
      return [a, b].every(
        (point) =>
            point.$1 >= 0 &&
            point.$1 < width &&
            point.$2 >= 0 &&
            point.$2 < height,
      );
    });
    return inside ? next : null;
  }

  Set<Stroke> _segments(int group, StrokePose pose) => {
    for (final (a, b) in positioned(group, pose))
      if (a.$1 * height + a.$2 < b.$1 * height + b.$2) (a, b) else (b, a),
  };

  bool matches(int group, StrokePose pose) {
    final expected = _segments(group, goalPoses[group]);
    final actual = _segments(group, pose);
    return expected.length == actual.length && expected.containsAll(actual);
  }

  @override
  late final List<int> solution = [
    for (var group = 0; group < groups.length; group++)
      for (final action in _shortest(
        homes[group],
        5,
        (pose, action) => move(group, pose, action),
        (pose) => matches(group, pose),
      ))
        group * 5 + action,
  ];

  @override
  WorkshopMove play(List<int> actions) {
    final poses = [...homes];
    var legal = true;
    for (final action in actions) {
      final group = action ~/ 5;
      final next = move(group, poses[group], action % 5);
      if (next == null) {
        legal = false;
        break;
      }
      poses[group] = next;
    }
    return _state(
      [
        for (final pose in poses) ...[pose.x, pose.y, pose.quarter],
      ],
      legal: legal,
      won: poses.indexed.every((pair) => matches(pair.$1, pair.$2)),
    );
  }
}

StrokePose _pose(int x, int y, [int quarter = 0]) =>
    (x: x, y: y, quarter: quarter);

class PictureAssembly extends WorkshopPuzzle {
  PictureAssembly(int side, this.picture, this.tray)
    : super(side, side, side * side * 2);
  final int picture;
  final List<int> tray;
  int get count => width * height;

  @override
  List<int> get solution => [
    for (final (index, piece) in tray.indexed) ...[index, count + piece],
  ];

  @override
  WorkshopMove play(List<int> actions) {
    final cells = List.filled(count, -1);
    int? selected;
    var legal = true;
    for (final action in actions) {
      if (action < count) {
        if (!cells.contains(tray[action])) {
          selected = action;
          continue;
        }
      } else {
        final cell = action - count;
        if (selected != null && tray[selected] == cell && cells[cell] == -1) {
          cells[cell] = tray[selected];
          selected = null;
          continue;
        }
      }
      legal = false;
      break;
    }
    return _state(
      [...cells, selected ?? -1],
      won: cells.every((cell) => cell >= 0),
      legal: legal,
    );
  }
}

abstract class ToggleBoard extends WorkshopPuzzle {
  const ToggleBoard(int side) : super(side, side, side * side);

  List<int> draw(List<int> actions) {
    final cells = List.filled(choices, 0);
    for (final action in actions) {
      cells[action] ^= 1;
    }
    return cells;
  }
}

class SquareCounts extends ToggleBoard {
  SquareCounts(super.side, this.filled);
  final List<int> filled;

  List<int> clues(List<int> cells) => [
    for (var y = 0; y < height; y++)
      cells.skip(y * width).take(width).fold(0, (sum, cell) => sum + cell),
    for (var x = 0; x < width; x++)
      [for (var y = 0; y < height; y++) cells[y * width + x]]
          .reduce((a, b) => a + b),
    [for (var y = 0; y < height; y++) cells[y * width + y]]
        .reduce((a, b) => a + b),
    [for (var y = 0; y < height; y++) cells[y * width + width - 1 - y]]
        .reduce((a, b) => a + b),
  ];

  late final List<int> hint = clues(draw(filled));

  @override
  List<int> get solution => filled;

  @override
  WorkshopMove play(List<int> actions) {
    final cells = draw(actions);
    return _state(cells, won: _same(clues(cells), hint));
  }
}

class PixelStages extends ToggleBoard {
  PixelStages(super.side, this.initial, this.steps);
  final List<int> initial;
  final int steps;

  List<int> advance(List<int> cells) => [
    for (var index = 0; index < choices; index++) _majority(cells, index),
  ];

  int _majority(List<int> cells, int index) {
    final x = index % width, y = index ~/ width;
    var total = 0, black = 0;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if ((dx == 0 && dy == 0) ||
            x + dx < 0 ||
            x + dx >= width ||
            y + dy < 0 ||
            y + dy >= height) {
          continue;
        }
        total++;
        black += cells[(y + dy) * width + x + dx];
      }
    }
    return black * 2 >= total ? 1 : 0;
  }

  late final List<int> _expected = Iterable<int>.generate(steps)
      .fold(draw(initial), (cells, _) => advance(cells));

  @override
  List<int> get solution => [
    for (final (i, bit) in _expected.indexed)
      if (bit == 1) i,
  ];

  @override
  WorkshopMove play(List<int> actions) {
    final cells = draw(actions);
    return _state(cells, won: _same(cells, _expected));
  }
}
