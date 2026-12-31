import 'model.dart';

abstract class ShadedCrosswordBoard extends WordCrosswordBoard {
  const ShadedCrosswordBoard({
    required super.height,
    required super.width,
    required super.words,
    required super.givens,
  });

  int? get expectedShades => null;

  bool acceptsShading(
    Map<CrosswordCell, String> filled,
    Set<CrosswordCell> shaded,
  ) =>
      filled.length + shaded.length == height * width &&
      shaded.every((cell) => inside(cell) && !filled.containsKey(cell)) &&
      accepts(filled);

  Set<CrosswordCell> blanks(Map<CrosswordCell, String> filled) => {
    for (var row = 0; row < height; row++)
      for (var column = 0; column < width; column++)
        if (!filled.containsKey((row: row, column: column)))
          (row: row, column: column),
  };
}
