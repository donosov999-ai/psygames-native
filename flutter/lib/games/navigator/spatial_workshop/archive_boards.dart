part of 'model.dart';

Balloon _balloon(int x, int y, int dx, int dy) => (x: x, y: y, dx: dx, dy: dy);
RingClue _clue(Set<int> neighbors, int count) =>
    (neighbors: neighbors, count: count);

const _house = ['▲··▲', '·==·', '·■■·', '▭■■▭'];
const _towers = ['·▲▲·', '·==·', '·■■·', '▭■■▭'];
const _upsideDown = ['·▲▲·', '·■■·', '▭■■▭', '·==·'];
const _sideBridge = ['▲··▲', '==··', '·■■·', '▭■■▭'];
const _sections = ['·▲▲·', '··==', '·■■·', '▭■■▭'];
const _unsupported = ['▲··▲', '==··', '··■■', '▭■■▭'];

const _examples = [
  ((1, 2, 1), (1, 0, 0), (2, 2, 1)),
  ((1, 2, 1), (0, 1, 0), (1, 1, 1)),
  ((1, 2, 1), (0, 0, 1), (1, 2, 2)),
];

Map<WorkshopMode, List<WorkshopPuzzle>> _archiveBoards() => {
  WorkshopMode.tree: [
    _tree(2, [1, 2, 3]),
    _tree(3, [4, 2, 3]),
    _tree(4, [4, 7, 5]),
  ],
  WorkshopMode.tileLanguage: const [
    TileLanguage(
      [
        [1, 2],
        [2],
        [0, 1],
      ],
      [
        [0, 1, 2, 0],
        [2, 1, 2, 1],
        [0, 1, 0, 2],
      ],
    ),
    TileLanguage(
      [
        [1],
        [2],
        [1, 3],
        [],
      ],
      [
        [0, 1, 1, 2],
        [0, 1, 1, 1, 2],
        [0, 1, 1, 1, 1, 2],
      ],
      start: 0,
      end: 3,
      labels: [0, 1, 1, 2],
    ),
    TileLanguage(
      [
        [1, 2],
        [2, 3],
        [0, 3],
        [1],
      ],
      [
        [0, 1, 3, 1, 2],
        [2, 0, 1, 2, 3],
        [3, 1, 0, 2, 3],
      ],
    ),
  ],
  WorkshopMode.balloons: [
    BalloonFrame(
      5,
      [_balloon(0, 2, 1, 0), _balloon(2, 0, 0, 1), _balloon(4, 3, -1, 0)],
      [1, 0, 1, 2],
    ),
    BalloonFrame(
      5,
      [
        _balloon(0, 3, 1, 0),
        _balloon(1, 0, 0, 1),
        _balloon(4, 1, -1, 0),
        _balloon(3, 4, 0, -1),
      ],
      [3, 2, 0, 3, 1],
    ),
    BalloonFrame(
      6,
      [
        _balloon(0, 2, 1, 0),
        _balloon(2, 0, 0, 1),
        _balloon(5, 4, -1, 0),
        _balloon(4, 5, 0, -1),
      ],
      [1, 0, 2, 1, 3, 0, 1],
    ),
  ],
  WorkshopMode.bricks: [
    BrickTransfer(
      2,
      [
        [0, 1],
        [1, 0],
        [2],
      ],
      [
        [1, 0],
        [0, 1],
        [2],
      ],
    ),
    BrickTransfer(
      2,
      [
        [0, 2],
        [1, 0],
        [1, 2],
      ],
      [
        [2, 1],
        [2, 0],
        [0, 1],
      ],
    ),
    BrickTransfer(
      3,
      [
        [1, 2, 0],
        [0, 2, 1],
        [0, 1],
      ],
      [
        [1, 0],
        [0, 2, 1],
        [2, 1, 0],
      ],
    ),
  ],
  WorkshopMode.zones: [ZoneSearch(6, 4), ZoneSearch(8, 5), ZoneSearch(12, 10)],
  WorkshopMode.supplies: [
    RingSupplies(6, 3, [
      _clue({0, 1, 2}, 2),
      _clue({2, 3, 4}, 0),
      _clue({4, 5, 0}, 2),
    ]),
    RingSupplies(8, 3, [
      _clue({0, 1, 2, 3}, 2),
      _clue({2, 3, 4}, 1),
      _clue({4, 5, 6}, 0),
      _clue({6, 7, 0}, 1),
    ]),
    RingSupplies(9, 4, [
      _clue({0, 1, 2, 3}, 2),
      _clue({2, 3, 4}, 1),
      _clue({4, 5, 6}, 1),
      _clue({7, 8, 0}, 2),
      _clue({5, 6, 7}, 0),
    ]),
  ],
  WorkshopMode.logicLamps: [
    LogicLamps(
      [true, true, false],
      [(0, 1, false), (1, 2, true), (0, 2, false)],
      [3, 4, 5],
    ),
    LogicLamps(
      [true, false, true],
      [(0, 1, true), (1, 2, false), (3, 4, false), (3, 2, true), (0, 2, false)],
      [5, 6, 7],
    ),
    LogicLamps(
      [true, true, false, true],
      [
        (0, 1, false),
        (1, 2, true),
        (2, 3, true),
        (4, 5, true),
        (5, 6, false),
        (6, 7, true),
      ],
      [7, 8, 9],
    ),
  ],
  WorkshopMode.tokens: [
    TokenTransitions(4, 1, 8, [(1, 2), (2, 4), (4, 8), (2, 1)]),
    TokenTransitions(5, 3, 16, [(1, 4), (2, 8), (12, 16), (4, 1)]),
    TokenTransitions(5, 1, 24, [(1, 6), (2, 8), (4, 16), (24, 1), (8, 2)]),
  ],
  WorkshopMode.separator: const [
    SeparatingLine([(0, 0), (4, 0), (0, 4)], [(4, 4), (5, 3)], (1, 1)),
    SeparatingLine([(0, 0), (1, 1)], [(2, 5), (5, 2), (5, 5)], (4, 4)),
    SeparatingLine([(0, 0), (0, 4)], [(5, 0), (5, 4)], (2, 2)),
  ],
  WorkshopMode.building: const [
    BuildingOrder([_house, _upsideDown, _towers]),
    BuildingOrder([_unsupported, _house, _sideBridge]),
    BuildingOrder([_towers, _sections, _upsideDown]),
  ],
  WorkshopMode.flowers: [
    FlowerCopy([0, 1, 2, -1, -1, -1], 2),
    FlowerCopy([1, 2, 0, 1, -1, -1, -1, -1], 3),
    FlowerCopy([2, 0, 2, 1, 0, -1, -1, -1, -1, -1], 4),
  ],
  WorkshopMode.keys: [
    KeyPaths([1, 2, -1, 4, 3], 2),
    KeyPaths([3, 2, 1, 5, 0, -1], 5),
    KeyPaths([4, 3, 1, 5, 0, 6, -1, 2], 6),
  ],
  WorkshopMode.pyramid: [
    PyramidPaths(
      [3, 2, 1, 4, 0, 5],
      {(0, 1, 3), (0, 2, 5)},
      {(0, 2, 3)},
      [0, 1, 2, 3, 4, 5],
    ),
    PyramidPaths(
      [4, 2, 3, 1, 0, 5],
      {(1, 0, 2), (1, 4, 5)},
      {(1, 4, 2)},
      [1, 0, 4, 2, 3, 5],
    ),
    PyramidPaths(
      [1, 3, 4, 5, 2, 0],
      {(4, 3, 1), (4, 2, 5), (4, 3, 0)},
      {(4, 2, 1)},
      [4, 3, 2, 1, 0, 5],
    ),
  ],
  WorkshopMode.parts: const [
    PartTransform((1, 2, 1), (1, 1, 0), _examples, [
      (1, 2, 1),
      (2, 1, 1),
      (2, 1, 2),
    ]),
    PartTransform((2, 3, 1), (0, 1, 1), _examples, [
      (2, 2, 2),
      (3, 2, 1),
      (2, 3, 2),
    ]),
    PartTransform((1, 3, 2), (1, 1, 1), _examples, [
      (2, 3, 3),
      (1, 2, 3),
      (2, 2, 3),
    ]),
  ],
  WorkshopMode.routeRead: const [
    RouteRead([2, -1, 4, 1, 3], 0, [0, 3, 1, 2, -1], [
      [0, 1, 3, 2],
      [0, 1, 2, 3],
      [0, 2, 1, 3],
    ]),
    RouteRead([3, 4, 0, 1, -1, 2], 5, [0, -1, 2, 1, 4, -1], [
      [2, 0, 1, 4],
      [2, 1, 0, 4],
      [0, 2, 1, 4],
    ]),
    RouteRead([1, 4, -1, 5, 3, 2], 0, [2, -1, 0, 3, 1, 4], [
      [2, 3, 1, 4, 0],
      [2, 1, 4, 3, 0],
      [2, 1, 3, 4, 0],
    ]),
  ],
  WorkshopMode.layers: const [
    TraceLayers(3, [(0, 2), (2, 1)]),
    TraceLayers(4, [(1, 0), (0, 2), (2, 3)]),
    TraceLayers(4, [(1, 2), (0, 2), (2, 3)]),
  ],
};

TreeGrowth _tree(int height, List<int> estimates) => TreeGrowth([
  for (var depth = 0; depth <= height; depth++)
    for (var offset = 0; offset < 1 << depth; offset++)
      (depth == 0 ? -1 : (1 << (depth - 1)) - 1 + offset ~/ 2, depth),
], estimates);
