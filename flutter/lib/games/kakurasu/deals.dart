import 'model.dart';

final kakurasuCourse = [
  Kakurasu(
    rowTargets: [4, 2, 6],
    columnTargets: [4, 5, 4],
  ).rankedPuzzle('101010111'.split('').map(int.parse).toList()),
  Kakurasu(
    rowTargets: [0, 3, 0],
    columnTargets: [0, 0, 2],
  ).rankedPuzzle('000001000'.split('').map(int.parse).toList()),
  Kakurasu(
    rowTargets: [3, 8, 7, 10],
    columnTargets: [7, 5, 9, 9],
  ).rankedPuzzle('1100101100111111'.split('').map(int.parse).toList()),
  Kakurasu(
    rowTargets: [5, 7, 7, 9],
    columnTargets: [1, 4, 9, 10],
  ).rankedPuzzle('1001001100110111'.split('').map(int.parse).toList()),
  Kakurasu(
    rowTargets: [3, 9, 4, 10],
    columnTargets: [8, 7, 9, 6],
  ).rankedPuzzle('1100011110101111'.split('').map(int.parse).toList()),
  Kakurasu(
    rowTargets: [1, 7, 4, 3],
    columnTargets: [10, 6, 3, 2],
  ).rankedPuzzle('1000110110101100'.split('').map(int.parse).toList()),
  Kakurasu(
    rowTargets: [12, 1, 13, 8, 11],
    columnTargets: [15, 6, 12, 8, 9],
  ).rankedPuzzle('1101110000101111011011101'.split('').map(int.parse).toList()),
  Kakurasu(
    rowTargets: [6, 7, 6, 4, 8],
    columnTargets: [6, 3, 7, 14, 1],
  ).rankedPuzzle('1000100110010100001010110'.split('').map(int.parse).toList()),
  Kakurasu(
    rowTargets: [3, 6, 15, 5, 3],
    columnTargets: [10, 14, 10, 3, 3],
  ).rankedPuzzle('0010011100111110110011000'.split('').map(int.parse).toList()),
  Kakurasu(
    rowTargets: [9, 9, 5, 7, 5],
    columnTargets: [5, 11, 8, 6, 4],
  ).rankedPuzzle('1010101110000011101001100'.split('').map(int.parse).toList()),
];
