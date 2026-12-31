import '../linesweeper/model.dart';
import 'model.dart';

final linesweeperPairCourse = [
  LinesweeperPair(
    lines: LinesweeperPuzzle(side: 4, clues: const {1: 3, 4: 2, 12: 1, 15: 2}),
    mineCount: 6,
    garland: const [
      (row: 0, column: 0, number: 3),
      (row: 0, column: 1, number: 2),
      (row: 1, column: 0, number: 4),
    ],
  ),
  LinesweeperPair(
    lines: LinesweeperPuzzle(side: 4, clues: const {3: 2, 7: 4, 8: 3, 12: 2}),
    mineCount: 7,
    garland: const [
      (row: 0, column: 0, number: 1),
      (row: 0, column: 1, number: 3),
      (row: 1, column: 0, number: 2),
    ],
  ),
  LinesweeperPair(
    lines: LinesweeperPuzzle(side: 4, clues: const {2: 3, 13: 2, 14: 3, 15: 2}),
    mineCount: 6,
    garland: const [
      (row: 0, column: 0, number: 1),
      (row: 0, column: 1, number: 1),
      (row: 1, column: 0, number: 2),
    ],
  ),
  LinesweeperPair(
    lines: LinesweeperPuzzle(side: 4, clues: const {6: 3, 12: 2, 13: 2, 15: 0}),
    mineCount: 4,
    garland: const [
      (row: 0, column: 0, number: 3),
      (row: 0, column: 1, number: 1),
      (row: 1, column: 0, number: 1),
    ],
  ),
  LinesweeperPair(
    lines: LinesweeperPuzzle(
      side: 5,
      clues: const {4: 1, 5: 1, 10: 2, 21: 2, 22: 4},
    ),
    mineCount: 6,
    garland: const [
      (row: 0, column: 0, number: 2),
      (row: 0, column: 1, number: 1),
      (row: 1, column: 0, number: 2),
    ],
  ),
  LinesweeperPair(
    lines: LinesweeperPuzzle(side: 5, clues: const {5: 2, 8: 1, 19: 0, 20: 2}),
    mineCount: 5,
    garland: const [
      (row: 0, column: 0, number: 4),
      (row: 0, column: 1, number: 2),
      (row: 1, column: 0, number: 3),
    ],
  ),
  LinesweeperPair(
    lines: LinesweeperPuzzle(
      side: 5,
      clues: const {3: 0, 4: 0, 6: 2, 8: 0, 13: 3},
    ),
    mineCount: 5,
    garland: const [
      (row: 0, column: 0, number: 3),
      (row: 0, column: 1, number: 2),
      (row: 1, column: 0, number: 2),
    ],
  ),
  LinesweeperPair(
    lines: LinesweeperPuzzle(
      side: 5,
      clues: const {4: 0, 5: 0, 8: 2, 10: 0, 11: 1, 20: 0},
    ),
    mineCount: 2,
    garland: const [
      (row: 0, column: 0, number: 2),
      (row: 0, column: 1, number: 2),
      (row: 1, column: 0, number: 0),
    ],
  ),
  LinesweeperPair(
    lines: LinesweeperPuzzle(
      side: 5,
      clues: const {1: 2, 2: 3, 3: 2, 9: 2, 14: 3, 22: 4},
    ),
    mineCount: 8,
    garland: const [
      (row: 0, column: 0, number: 2),
      (row: 0, column: 1, number: 4),
      (row: 1, column: 0, number: 2),
    ],
  ),
  LinesweeperPair(
    lines: LinesweeperPuzzle(side: 5, clues: const {8: 3, 10: 0, 20: 0, 22: 3}),
    mineCount: 6,
    garland: const [
      (row: 0, column: 0, number: 0),
      (row: 0, column: 1, number: 0),
      (row: 1, column: 0, number: 2),
    ],
  ),
];
