import 'dart:math';

enum LetterGridMode { linked, honeycomb }

typedef GridCell = ({int x, int y});

class LetterGridPuzzle {
  const LetterGridPuzzle(this.id, this.words, this.paths, this.givens);

  final String id;
  final List<String> words;
  final List<List<GridCell>> paths;
  final Map<GridCell, String> givens;

  Set<GridCell> get cells => paths.expand((path) => path).toSet();

  bool accepts(Map<GridCell, String> letters, LetterGridMode mode) {
    if (letters.length != cells.length ||
        !cells.every(letters.containsKey) ||
        !givens.entries.every((entry) => letters[entry.key] == entry.value)) {
      return false;
    }
    final remaining = words.toSet();
    for (final path in paths) {
      final read = path.map((cell) => letters[cell]!).join();
      if (mode == LetterGridMode.linked &&
          read.length - read.split('').toSet().length != 1) {
        return false;
      }
      if (!remaining.remove(read)) {
        final alternate = mode == LetterGridMode.linked
            ? read.split('').reversed.join()
            : [
                for (var i = 1; i < read.length; i++)
                  read.substring(i) + read.substring(0, i),
              ].firstWhere(remaining.contains, orElse: () => '');
        if (!remaining.remove(alternate)) return false;
      }
    }
    return remaining.isEmpty;
  }

  Point<double> center(GridCell cell, LetterGridMode mode) =>
      mode == LetterGridMode.linked
      ? Point(cell.x.toDouble(), cell.y.toDouble())
      : Point(cell.x + cell.y / 2, cell.y * sqrt(3) / 2);
}

LetterGridPuzzle linkedWordGrid(
  String id,
  List<int> dimensions,
  List<String> words,
  Map<GridCell, String> givens,
) => LetterGridPuzzle(id, words, [
  for (var row = 0; row < dimensions.length; row++)
    [for (var col = 0; col < dimensions[row]; col++) (x: col, y: row)],
  for (var col = 0; col < dimensions.length; col++)
    [for (var row = 0; row < dimensions[col]; row++) (x: col, y: row)],
], givens);

const _clockwise = [
  (x: 1, y: -1),
  (x: 1, y: 0),
  (x: 0, y: 1),
  (x: -1, y: 1),
  (x: -1, y: 0),
  (x: 0, y: -1),
];

List<GridCell> hexCentersFor(int count) => [
  for (var i = 0; i < count; i++) (x: i * 2, y: 0),
];

LetterGridPuzzle wordHoneycomb(
  String id,
  List<String> words,
  Map<GridCell, String> givens,
) => LetterGridPuzzle(id, words, [
  for (final center in hexCentersFor(words.length))
    [
      for (final step in _clockwise)
        (x: center.x + step.x, y: center.y + step.y),
    ],
], givens);
