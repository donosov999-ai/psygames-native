import 'board.dart';

class BlockChallenge {
  const BlockChallenge(
    this.initial,
    this.trays,
    this.solution, {
    this.lines = 0,
    this.marks = const {},
    this.obstacles = const {},
    this.groups = 0,
    this.series = 0,
    this.rotations = 0,
    this.solutionOrientations = const {},
  });
  final Set<BlockCell> initial, marks, obstacles;
  final List<List<int>> trays;
  final List<BlockMove> solution;
  final int lines, groups, series, rotations;
  final Map<int, int> solutionOrientations;
  int get limit => solution.length;

  BlockBoard start([BlockMode mode = BlockMode.challenge]) => BlockBoard(
    mode: mode,
    occupied: initial,
    marks: marks,
    obstacles: obstacles,
    rotations: rotations,
    tray: trays.first,
    seed: 0,
  );

  BlockBoard? play(
    BlockBoard board,
    int slot,
    BlockCell anchor, {
    int orientation = 0,
  }) {
    if (finished(board)) return null;
    final draw = board.moves ~/ 3 + 1;
    return board.play(
      slot,
      anchor,
      orientation: orientation,
      refill: draw < trays.length ? trays[draw] : null,
    );
  }

  bool won(BlockBoard board) =>
      board.cleared >= lines &&
      board.marks.isEmpty &&
      board.maxGroups >= groups &&
      board.bestSeries >= series;
  bool finished(BlockBoard board) =>
      won(board) || board.moves >= limit || !board.hasMove;
}

BlockCell _at(int x, int y) => BlockCell(x, y);
BlockMove _m(int slot, int x, int y) => (slot: slot, anchor: _at(x, y));
Set<BlockCell> _row(int y, [List<int> holes = const []]) => {
  for (var x = 0; x < 8; x++)
    if (!holes.contains(x)) _at(x, y),
};
Set<BlockCell> _col(int x, [List<int> holes = const []]) => {
  for (var y = 0; y < 8; y++)
    if (!holes.contains(y)) _at(x, y),
};

final blockChallenges = [
  BlockChallenge(
    _row(5, [1, 2]),
    [
      [1, 6, 5],
    ],
    [_m(0, 1, 5)],
    lines: 1,
  ),
  BlockChallenge(
    {
      ..._row(4, [3]),
      ..._col(3, [4]),
    },
    [
      [3, 0, 5],
    ],
    [_m(1, 3, 4)],
    lines: 2,
  ),
  BlockChallenge(
    _row(6, [0, 1, 2, 4, 5, 7]),
    [
      [0, 3, 1],
    ],
    [_m(1, 0, 6), _m(2, 4, 6), _m(0, 7, 6)],
    lines: 1,
  ),
  BlockChallenge(
    {
      ..._row(2, [0, 1]),
      ..._row(3, [0, 1]),
      ..._row(7, [4, 5, 6]),
    },
    [
      [3, 2, 5],
    ],
    [_m(2, 0, 2), _m(0, 4, 7)],
    lines: 3,
  ),
  BlockChallenge(
    {
      ..._col(2, [3, 4, 5]),
      ..._row(5, [2, 3]),
    },
    [
      [1, 0, 4],
    ],
    [_m(0, 2, 5), _m(2, 2, 3)],
    lines: 2,
  ),
  BlockChallenge(
    {
      ..._row(1, [2, 3, 4]),
      ..._row(7, [0, 1, 7]),
    },
    [
      [3, 1, 0],
    ],
    [_m(0, 2, 1), _m(1, 0, 7), _m(2, 7, 7)],
    marks: {_at(0, 1), _at(4, 7)},
  ),
  BlockChallenge(
    {
      ..._col(0, [2, 3, 4, 5]),
      ..._col(7, [6, 7]),
      ..._row(5, [0]),
    },
    [
      [9, 5, 4],
    ],
    [_m(0, 0, 2), _m(2, 7, 5)],
    marks: {_at(0, 0), _at(7, 5), _at(7, 1)},
  ),
  BlockChallenge(
    {
      ..._row(0, [0, 1]),
      ..._row(2, [0, 1]),
      ..._row(4, [4, 5, 6]),
      ..._row(6, [2, 3, 4, 5]),
    },
    [
      [1, 3, 1],
      [8, 5, 7],
    ],
    [_m(0, 0, 0), _m(1, 4, 4), _m(2, 0, 2), _m(0, 2, 6)],
    lines: 4,
  ),
  BlockChallenge(
    {
      ..._row(2, [0, 1, 2, 3]),
      ..._row(3, [3]),
      ..._row(4, [3]),
      ..._row(7, [4, 5, 6, 7]),
    },
    [
      [8, 2, 8],
    ],
    [_m(0, 0, 2), _m(1, 3, 3), _m(2, 4, 7)],
    marks: {_at(7, 2), _at(2, 3), _at(2, 4), _at(0, 7)},
  ),
  BlockChallenge(
    {
      ..._row(0, [0, 1, 2]),
      ..._row(1, [1]),
      ..._row(2, [1]),
      ..._row(4, [2, 3]),
      ..._row(5, [2, 3]),
      ..._row(7, [0, 1, 2, 3]),
    },
    [
      [0, 10, 5],
      [8, 7, 6],
    ],
    [_m(1, 0, 0), _m(2, 2, 4), _m(0, 7, 3), _m(0, 0, 7)],
    marks: {_at(3, 0), _at(5, 1), _at(7, 2), _at(0, 4), _at(4, 5), _at(6, 7)},
  ),
  BlockChallenge(
    _row(4, [2, 3]),
    [
      [1, 6, 5],
    ],
    [_m(0, 2, 4)],
    marks: {_at(6, 4)},
    obstacles: {_at(3, 1), _at(5, 6)},
  ),
  BlockChallenge(
    {
      ..._row(3, [4]),
      ..._col(4, [3]),
    },
    [
      [0, 5, 8],
    ],
    [_m(0, 4, 3)],
    groups: 2,
    obstacles: {_at(2, 6)},
  ),
  BlockChallenge(
    {
      ..._row(2, [0, 1, 2]),
      ..._row(6, [5, 6]),
    },
    [
      [3, 1, 5],
    ],
    [_m(0, 0, 2), _m(1, 5, 6)],
    series: 2,
    obstacles: {_at(4, 4), _at(6, 0)},
  ),
  BlockChallenge(
    {
      ..._row(1, [3, 4]),
      ..._row(2, [3, 4]),
    },
    [
      [5, 3, 6],
    ],
    [_m(0, 3, 1)],
    groups: 2,
    obstacles: {_at(2, 3), _at(5, 3)},
  ),
  BlockChallenge(
    {
      ..._row(6, [4]),
      ..._col(4, [6]),
    },
    [
      [6, 0, 3],
    ],
    [_m(1, 4, 6)],
    marks: {_at(4, 0), _at(7, 6)},
    obstacles: {_at(3, 4), _at(6, 2)},
  ),
  BlockChallenge(
    {
      ..._col(0, [2, 3, 4]),
      ..._col(7, [4, 5, 6, 7]),
    },
    [
      [4, 9, 5],
    ],
    [_m(0, 0, 2), _m(1, 7, 4)],
    series: 2,
    obstacles: {_at(2, 1), _at(6, 5)},
  ),
  BlockChallenge(
    {
      ..._row(0, [0, 1]),
      ..._row(3, [4, 5, 6]),
      ..._row(7, [7]),
    },
    [
      [1, 0, 3],
    ],
    [_m(0, 0, 0), _m(2, 4, 3), _m(1, 7, 7)],
    series: 3,
    obstacles: {_at(2, 2), _at(3, 5), _at(7, 6)},
  ),
  BlockChallenge(
    {
      ..._row(3, [2, 3]),
      ..._row(4, [2, 3]),
      ..._col(2, [3, 4]),
      ..._col(3, [3, 4]),
    },
    [
      [7, 5, 8],
    ],
    [_m(1, 2, 3)],
    groups: 4,
    obstacles: {_at(0, 0), _at(7, 7)},
  ),
  BlockChallenge(
    {
      ..._row(0, [1]),
      ..._row(2, [4, 5]),
      ..._row(4, [0, 1, 2]),
      ..._row(7, [6, 7]),
    },
    [
      [0, 1, 3],
      [1, 7, 5],
    ],
    [_m(1, 4, 2), _m(0, 1, 0), _m(2, 0, 4), _m(0, 6, 7)],
    marks: {_at(7, 0), _at(0, 2), _at(6, 4), _at(3, 7)},
    obstacles: {_at(2, 1), _at(5, 3), _at(7, 5)},
  ),
  BlockChallenge(
    {
      ..._row(0, [1, 2]),
      ..._row(4, [5, 6]),
      ..._row(5, [5, 6]),
      ..._row(7, [0, 1, 2]),
    },
    [
      [5, 1, 3],
    ],
    [_m(1, 1, 0), _m(0, 5, 4), _m(2, 0, 7)],
    series: 3,
    groups: 2,
    marks: {_at(0, 5), _at(7, 7)},
    obstacles: {_at(3, 2), _at(5, 3), _at(0, 6)},
  ),
];

final blockRotationChallenges = [
  BlockChallenge(
    {
      ..._col(2, [3, 4]),
      _at(1, 3),
      _at(3, 3),
    },
    [
      [1, 0, 5],
    ],
    [_m(0, 2, 3)],
    lines: 1,
    rotations: 1,
    solutionOrientations: {0: 1},
  ),
  BlockChallenge(
    _row(6, [4, 5, 6]),
    [
      [4, 2, 5],
    ],
    [_m(0, 4, 6)],
    lines: 1,
    rotations: 1,
    solutionOrientations: {0: 1},
  ),
  BlockChallenge(
    _col(5, [1, 2, 3, 4]),
    [
      [8, 1, 0],
    ],
    [_m(0, 5, 1)],
    lines: 1,
    rotations: 1,
    solutionOrientations: {0: 1},
  ),
  BlockChallenge(
    {
      ..._row(1, [2, 3]),
      ..._row(2, [3]),
    },
    [
      [6, 1, 0],
    ],
    [_m(0, 2, 1)],
    lines: 2,
    rotations: 1,
    solutionOrientations: {0: 2},
  ),
  BlockChallenge(
    {
      ..._row(2, [1, 2]),
      ..._row(3, [1, 2]),
    },
    [
      [5, 3, 2],
    ],
    [_m(0, 1, 2)],
    groups: 2,
    rotations: 1,
  ),
  BlockChallenge(
    {
      ..._col(1, [1, 2]),
      ..._col(6, [4, 5, 6]),
    },
    [
      [1, 3, 5],
    ],
    [_m(0, 1, 1), _m(1, 6, 4)],
    series: 2,
    rotations: 2,
    solutionOrientations: {0: 1, 1: 1},
  ),
  BlockChallenge(
    {
      ..._row(3, [3]),
      ..._col(3, [3]),
    },
    [
      [6, 0, 7],
    ],
    [_m(1, 3, 3)],
    groups: 2,
    rotations: 1,
  ),
  BlockChallenge(
    {
      ..._row(0, [0, 1, 2]),
      ..._row(7, [3, 4, 5]),
    },
    [
      [4, 4, 0],
    ],
    [_m(0, 0, 0), _m(1, 3, 7)],
    marks: {_at(4, 0), _at(7, 7)},
    rotations: 2,
    solutionOrientations: {0: 1, 1: 1},
  ),
  BlockChallenge(
    {
      ..._row(4, [0, 1, 2, 3]),
      ..._row(6, [5, 6]),
      ..._row(7, [5, 6]),
    },
    [
      [9, 5, 4],
    ],
    [_m(0, 0, 4), _m(1, 5, 6)],
    series: 2,
    rotations: 1,
    solutionOrientations: {0: 1},
  ),
  BlockChallenge(
    {
      ..._col(0, [1, 2, 3, 4]),
      ..._col(3, [2, 3, 4, 5]),
      ..._col(7, [1, 2, 3]),
    },
    [
      [8, 8, 3],
    ],
    [_m(0, 0, 1), _m(1, 3, 2), _m(2, 7, 1)],
    series: 3,
    rotations: 3,
    solutionOrientations: {0: 1, 1: 1, 2: 1},
  ),
];

List<BlockChallenge> blockLevelBank(BlockMode mode) =>
    mode == BlockMode.rotate ? blockRotationChallenges : blockChallenges;

// Index order is permanent within bank v1. These layouts are separate from the ladders.
final blockDailyV1 = [
  BlockChallenge(
    _row(1, [1, 2]),
    [
      [1, 4, 5],
    ],
    [_m(0, 1, 1)],
    lines: 1,
  ),
  BlockChallenge(
    _col(5, [4, 5, 6]),
    [
      [4, 1, 0],
    ],
    [_m(0, 5, 4)],
    lines: 1,
  ),
  BlockChallenge(
    {
      ..._row(1, [6, 7]),
      ..._row(2, [6, 7]),
    },
    [
      [6, 5, 2],
    ],
    [_m(1, 6, 1)],
    groups: 2,
  ),
  BlockChallenge(
    {
      ..._col(6, [2]),
      ..._row(2, [6]),
    },
    [
      [3, 6, 0],
    ],
    [_m(2, 6, 2)],
    marks: {_at(6, 0), _at(1, 2)},
  ),
  BlockChallenge(
    _row(7, [3, 4, 5, 6]),
    [
      [8, 2, 7],
    ],
    [_m(0, 3, 7)],
    marks: {_at(0, 7)},
    obstacles: {_at(3, 5)},
  ),
  BlockChallenge(
    {
      ..._col(1, [4, 5, 6, 7]),
      ..._col(6, [0, 1]),
    },
    [
      [2, 9, 5],
    ],
    [_m(1, 1, 4), _m(0, 6, 0)],
    series: 2,
  ),
  BlockChallenge(
    _row(3, [0, 1, 2, 7]),
    [
      [3, 0, 5],
    ],
    [_m(0, 0, 3), _m(1, 7, 3)],
    lines: 1,
    obstacles: {_at(4, 2), _at(1, 5)},
  ),
  BlockChallenge(
    {
      ..._row(4, [0, 1, 2]),
      ..._row(5, [1]),
    },
    [
      [7, 0, 5],
    ],
    [_m(0, 0, 4)],
    groups: 2,
  ),
  BlockChallenge(
    {
      ..._col(2, [6, 7]),
      ..._col(3, [6, 7]),
    },
    [
      [0, 5, 8],
    ],
    [_m(1, 2, 6)],
    groups: 2,
    obstacles: {_at(1, 4)},
  ),
  BlockChallenge(
    {
      ..._row(2, [4, 5]),
      ..._row(6, [1, 2, 3]),
    },
    [
      [1, 3, 0],
    ],
    [_m(0, 4, 2), _m(1, 1, 6)],
    marks: {_at(0, 2), _at(7, 6)},
  ),
  BlockChallenge(
    {
      ..._row(1, [1, 2, 3]),
      ..._row(2, [2]),
      ..._row(3, [2]),
    },
    [
      [10, 7, 5],
    ],
    [_m(0, 1, 1)],
    groups: 3,
  ),
  BlockChallenge(
    {
      ..._row(1, [3, 4, 5]),
      ..._row(7, [0, 1]),
      ..._row(5, [5]),
    },
    [
      [3, 0, 1],
    ],
    [_m(0, 3, 1), _m(2, 0, 7), _m(1, 5, 5)],
    series: 3,
  ),
  BlockChallenge(
    {
      ..._row(3, [0, 1]),
      ..._row(5, [6, 7]),
      ..._row(6, [6, 7]),
    },
    [
      [5, 1, 3],
    ],
    [_m(1, 0, 3), _m(0, 6, 5)],
    series: 2,
    marks: {_at(4, 3), _at(4, 6)},
    obstacles: {_at(2, 2), _at(5, 4)},
  ),
  BlockChallenge(
    {
      ..._row(0, [4, 5]),
      ..._row(1, [4, 5]),
      ..._col(4, [0, 1]),
      ..._col(5, [0, 1]),
    },
    [
      [1, 8, 5],
    ],
    [_m(2, 4, 0)],
    groups: 4,
    obstacles: {_at(2, 3), _at(7, 7)},
  ),
];
