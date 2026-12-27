import 'dart:math';

import '../sudoku/rules.dart';
import 'game.dart';
import 'grid_puzzles.dart';
import 'robot_calculator.dart';
import 'rolling_maze.dart';

part 'number_course.dart';
part 'grid_course.dart';

const tentPairs = TentPuzzle(
  5,
  {2, 13, 16},
  (rows: [1, 1, 1, 2, 1], cols: [2, 1, 1, 1, 1]),
);
const coloredMines = MinePuzzle(4, {
  0: (a: 0, b: 0),
  1: (a: 0, b: 0),
  2: (a: 0, b: 0),
  5: (a: 1, b: 1),
  7: (a: 1, b: 0),
  8: (a: 0, b: 1),
  11: (a: 2, b: 1),
  13: (a: 1, b: 2),
});
const stripMagnets = MagnetPuzzle(
  4,
  1,
  (rows: [1, 1, 1, 2], cols: [1, 0, 2, 2]),
  (rows: [1, 2, 0, 2], cols: [0, 2, 1, 2]),
);
final multipliedTowers = DiogenNumbers(
  n: 5,
  br: 1,
  bc: 5,
  givens: List.filled(25, 0),
  variant: 'towers-product',
  geometry: const BoardGeometry(
    towers: TowersMap(
      top: [40, 5, 5, 20, 15],
      bottom: [5, 20, 60, 10, 20],
      left: [10, 5, 20, 15, 5],
      right: [60, 120, 5, 20, 120],
    ),
  ),
);
final countingCircles = DiogenNumbers(
  n: 6,
  br: 2,
  bc: 3,
  variant: 'counting-circles',
  givens: const [
    0,
    1,
    2,
    0,
    0,
    3,
    0,
    6,
    0,
    4,
    0,
    0,
    0,
    0,
    5,
    0,
    0,
    0,
    0,
    3,
    4,
    0,
    0,
    5,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    4,
    1,
    2,
    5,
    0,
  ],
  geometry: const BoardGeometry(countingCircles: [0, 5, 9, 17, 19, 21, 27, 31]),
);

const robotBoards = [
  RobotPuzzle(4, 12, 3, {0, 6, 8, 14, 15}, 8),
  RobotPuzzle(5, 20, 4, {1, 2, 3, 6, 7, 11, 13, 21, 23, 24}, 8),
];
const calculators = [
  BrokenCalculator([
    [0, 0, 127, 125],
    [0, 0, 20, 79],
    [40, 122, 126, 125],
  ]),
  BrokenCalculator([
    [0, 0, 111, 31],
    [0, 0, 127, 95],
    [122, 94, 95, 123],
  ]),
  BrokenCalculator([
    [0, 0, 74, 79],
    [0, 0, 31, 44],
    [105, 91, 74, 79],
  ]),
];
// All five-obstacle placements on this board were exhaustively scored.
const mazeTarget = 18;
final rollingMaze = RollingMaze(6, flatU(0, 4), const [
  (x: 5, y: 1, z: 0),
  (x: 3, y: 1, z: 0),
  (x: 5, y: 0, z: 0),
  (x: 4, y: 0, z: 0),
  (x: 3, y: 0, z: 0),
]);

final minimaxTowers = DiogenNumbers(
  n: 5,
  br: 1,
  bc: 5,
  variant: 'towers-minimax',
  givens: List.generate(
    25,
    (i) => switch (i) {
      22 => 5,
      24 => 2,
      _ => 0,
    },
  ),
  geometry: const BoardGeometry(
    towers: TowersMap(
      top: [0, 2, 1, 1, 1],
      bottom: [1, 1, 2, 1, 1],
      left: [1, 2, 1, 1, 1],
      right: [2, 1, 0, 1, 1],
    ),
  ),
);

BoardGeometry _neutralThermo(int n, List<List<int>> lines) {
  List<int> point(int i) => [i ~/ n, i % n];
  final byCell = <int, ThermoLink>{};
  for (final line in lines) {
    for (final (at, i) in line.indexed) {
      byCell[i] = ThermoLink(
        prev: at == 0 ? null : point(line[at - 1]),
        next: at + 1 == line.length ? null : point(line[at + 1]),
      );
    }
  }
  return BoardGeometry(
    thermoHasBulb: false,
    thermo: [
      for (var r = 0; r < n; r++)
        [for (var c = 0; c < n; c++) byCell[r * n + c]],
    ],
  );
}

final creasingSudoku = DiogenNumbers(
  n: 6,
  br: 2,
  bc: 3,
  variant: 'creasing',
  givens: List.generate(
    36,
    (i) => switch (i) {
      27 => 4,
      31 => 2,
      32 => 1,
      _ => 0,
    },
  ),
  geometry: _neutralThermo(6, [
    [1, 0, 5, 6],
    [14, 19, 18, 17, 12],
    [9, 4, 3, 2],
    [11, 16, 15, 20],
  ]),
);

final stripedSudoku = DiogenNumbers(
  n: 6,
  br: 2,
  bc: 3,
  variant: 'alternating-stripes',
  givens: List.generate(
    36,
    (i) => switch (i) {
      1 => 4,
      8 => 5,
      11 => 1,
      34 => 2,
      _ => 0,
    },
  ),
  geometry: _neutralThermo(6, [
    [28, 23, 18, 13, 8],
    [2, 7, 6, 1, 0],
    [26, 21, 16, 17],
    [29, 24, 19, 14, 9],
  ]),
);

DiogenNumbers _classicVariant(
  String rule,
  String givens,
  BoardGeometry geometry,
) => DiogenNumbers(
  n: 9,
  br: 3,
  bc: 3,
  variant: rule,
  geometry: geometry,
  givens: givens.split('').map(int.parse).toList(),
);
final flameSudoku = _classicVariant(
  'flame-path',
  '816000040370920000004806050590002010600000800002600005049008000150700600008000000',
  const BoardGeometry(flameForbidden: {1, 5, 9}),
);
final pinocchioSudoku = _classicVariant(
  'pinocchio',
  '206040390800010200010000054702000100000001000050090000930000518500700602004100003',
  const BoardGeometry(pinocchio: {31: 7, 67: 3, 73: 2, 28: 9, 52: 8, 76: 8}),
);
final cloneSudoku = _classicVariant(
  'clone',
  '040705006009000005000300480000000630263100000800002040026003000080067903001000200',
  const BoardGeometry(clonePairs: [(57, 69), (58, 70), (66, 78)]),
);
final antiCloneSudoku = _classicVariant(
  'anti-clone',
  '028750000000830075500009000700064008839005400000000020200006009000000600105098002',
  const BoardGeometry(clonePairs: [(36, 52), (37, 53), (45, 61)]),
);
