import 'model.dart';

const dominoSquareCourse = <DominoSquareDeal>[
  DominoSquareDeal(
    side: 4,
    singletons: {0: 2, 1: 3, 2: 4, 3: 1},
    givens: [
      (first: 9, second: 10, firstPip: 1, secondPip: 3),
      (first: 12, second: 13, firstPip: 1, secondPip: 4),
    ],
  ),
  DominoSquareDeal(
    side: 4,
    singletons: {2: 3, 3: 4, 8: 2, 9: 1},
    givens: [(first: 10, second: 14, firstPip: 4, secondPip: 2)],
  ),
  DominoSquareDeal(
    side: 4,
    singletons: {0: 2, 2: 3, 12: 4, 14: 1},
    givens: [(first: 11, second: 15, firstPip: 4, secondPip: 3)],
  ),
  DominoSquareDeal(
    side: 4,
    singletons: {4: 1, 7: 4, 8: 2, 12: 3},
    givens: [(first: 6, second: 10, firstPip: 3, secondPip: 1)],
  ),
  DominoSquareDeal(
    side: 4,
    singletons: {2: 2, 11: 3, 12: 1, 15: 4},
    givens: [(first: 5, second: 9, firstPip: 3, secondPip: 1)],
  ),
  DominoSquareDeal(
    side: 5,
    singletons: {0: 5, 5: 1, 12: 3, 14: 4, 19: 2},
    givens: [
      (first: 7, second: 8, firstPip: 4, secondPip: 2),
      (first: 16, second: 21, firstPip: 4, secondPip: 5),
    ],
  ),
  DominoSquareDeal(
    side: 5,
    singletons: {2: 3, 5: 4, 9: 5, 18: 1, 24: 2},
    givens: [(first: 15, second: 16, firstPip: 2, secondPip: 4)],
  ),
  DominoSquareDeal(
    side: 5,
    singletons: {0: 4, 1: 1, 7: 5, 12: 3, 24: 2},
    givens: [
      (first: 5, second: 6, firstPip: 3, secondPip: 2),
      (first: 16, second: 21, firstPip: 3, secondPip: 5),
    ],
  ),
  DominoSquareDeal(
    side: 5,
    singletons: {1: 2, 6: 1, 13: 3, 16: 5, 18: 4},
    givens: [(first: 0, second: 5, firstPip: 1, secondPip: 3)],
  ),
  DominoSquareDeal(
    side: 5,
    singletons: {1: 1, 2: 4, 10: 2, 21: 5, 22: 3},
    givens: [
      (first: 3, second: 8, firstPip: 2, secondPip: 3),
      (first: 13, second: 14, firstPip: 1, secondPip: 3),
    ],
  ),
];
