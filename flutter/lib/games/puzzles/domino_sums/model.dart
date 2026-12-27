import '../domino_layout.dart';

export '../domino_layout.dart' show DominoPips;

class DominoSums extends DominoLayout {
  DominoSums({
    required super.width,
    required super.height,
    required this.clues,
    required int largestPip,
  }) : super(
         stock: {
           for (var a = 0; a <= largestPip; a++)
             for (var b = a; b <= largestPip; b++) (first: a, second: b): 2,
         },
       );

  static List<DominoSums> levels() => [
    DominoSums(
      width: 4,
      height: 4,
      clues: const {5: 1, 6: 1, 9: 1, 10: 1},
      largestPip: 1,
    ),
    DominoSums(
      width: 8,
      height: 4,
      clues: const {9: 4, 10: 2, 13: 2, 14: 2, 17: 4, 18: 0, 21: 2, 22: 2},
      largestPip: 2,
    ),
  ];

  final Map<int, int> clues;

  @override
  bool locked(int cell) => clues.containsKey(cell);

  Iterable<int> whiteNeighbors(int cell) => Iterable<int>.generate(cellCount)
      .where(
        (neighbor) => adjacent(cell, neighbor) && !clues.containsKey(neighbor),
      );

  bool? clueCorrect(int cell) {
    final neighbors = whiteNeighbors(cell).toList();
    if (neighbors.length != 2) return false;
    final first = pipAt(neighbors.first);
    final second = pipAt(neighbors.last);
    if (first == null || second == null) return null;
    return first + second == clues[cell];
  }

  @override
  bool get solved =>
      Iterable<int>.generate(cellCount)
          .every((cell) => locked(cell) || pipAt(cell) != null) &&
      stockPlaced &&
      clues.keys.every((cell) => clueCorrect(cell) == true);
}
