part of 'bank.dart';

final tentCourse = <TentPuzzle>[
  tentPairs,
  TentPuzzle(5, {8, 19}, (rows: [2, 0, 1, 0, 1], cols: [0, 0, 1, 0, 3])),
  TentPuzzle(5, {15, 23}, (rows: [0, 0, 1, 0, 3], cols: [2, 0, 1, 0, 1])),
  TentPuzzle(5, {7, 13, 22}, (rows: [2, 0, 2, 0, 2], cols: [0, 2, 1, 2, 1])),
  TentPuzzle(5, {7, 19, 21}, (rows: [2, 0, 1, 2, 1], cols: [1, 1, 1, 1, 2])),
  TentPuzzle(
    6,
    {12, 13, 26},
    (rows: [0, 2, 0, 2, 0, 2], cols: [2, 1, 2, 1, 0, 0]),
  ),
  TentPuzzle(
    6,
    {10, 16, 24, 27},
    (rows: [2, 0, 2, 1, 1, 2], cols: [1, 1, 1, 2, 1, 2]),
  ),
  TentPuzzle(
    6,
    {10, 19, 20, 28},
    (rows: [2, 0, 2, 1, 2, 1], cols: [1, 1, 1, 2, 1, 2]),
  ),
  TentPuzzle(
    7,
    {17, 25, 34, 37},
    (rows: [0, 1, 1, 2, 1, 2, 1], cols: [0, 1, 2, 1, 2, 0, 2]),
  ),
  TentPuzzle(
    7,
    {9, 24, 29, 33, 39},
    (rows: [1, 1, 1, 1, 3, 1, 2], cols: [2, 1, 1, 3, 1, 1, 1]),
  ),
];

final magnetCourse = <MagnetPuzzle>[
  stripMagnets,
  MagnetPuzzle(
    4,
    2,
    (rows: [0, 1, 1, 1], cols: [1, 1, 0, 1]),
    (rows: [0, 1, 1, 1], cols: [0, 2, 0, 1]),
  ),
  MagnetPuzzle(
    4,
    6,
    (rows: [2, 1, 1, 1], cols: [2, 2, 0, 1]),
    (rows: [2, 1, 1, 1], cols: [2, 2, 1, 0]),
  ),
  MagnetPuzzle(
    4,
    0,
    (rows: [1, 1, 2, 2], cols: [1, 1, 2, 2]),
    (rows: [1, 1, 2, 2], cols: [2, 1, 1, 2]),
  ),
  MagnetPuzzle(
    4,
    0,
    (rows: [0, 1, 1, 2], cols: [1, 1, 0, 2]),
    (rows: [1, 1, 2, 0], cols: [1, 1, 0, 2]),
  ),
  MagnetPuzzle(
    6,
    13,
    (rows: [3, 2, 1, 2, 2, 2], cols: [1, 3, 1, 2, 2, 3]),
    (rows: [3, 2, 1, 3, 1, 2], cols: [3, 1, 2, 1, 2, 3]),
  ),
  MagnetPuzzle(
    6,
    22,
    (rows: [2, 2, 3, 1, 3, 2], cols: [3, 2, 2, 1, 2, 3]),
    (rows: [2, 3, 2, 2, 2, 2], cols: [3, 2, 1, 2, 2, 3]),
  ),
  MagnetPuzzle(
    6,
    27,
    (rows: [1, 3, 2, 3, 1, 2], cols: [3, 2, 1, 1, 3, 2]),
    (rows: [3, 1, 3, 2, 2, 1], cols: [3, 1, 2, 2, 2, 2]),
  ),
  MagnetPuzzle(
    6,
    3,
    (rows: [2, 3, 1, 2, 1, 2], cols: [3, 3, 1, 1, 1, 2]),
    (rows: [2, 1, 2, 2, 2, 2], cols: [3, 2, 1, 1, 2, 2]),
  ),
  MagnetPuzzle(
    6,
    29,
    (rows: [2, 2, 3, 1, 1, 3], cols: [2, 2, 2, 2, 1, 3]),
    (rows: [2, 3, 2, 0, 2, 3], cols: [2, 2, 2, 2, 3, 1]),
  ),
];
