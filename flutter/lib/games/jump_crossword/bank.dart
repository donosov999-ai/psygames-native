import '../word_crossword/model.dart' show CrosswordCell;
import 'model.dart';

JumpCrosswordBoard _field(List<String> rows, Set<int> hidden) {
  final width = rows.first.length;
  final walls = <CrosswordCell>{};
  final answer = <CrosswordCell, String>{};
  final givens = <CrosswordCell, String>{};
  for (final (row, line) in rows.indexed) {
    for (var column = 0; column < width; column++) {
      final cell = (row: row, column: column);
      switch (line[column]) {
        case '#':
          walls.add(cell);
        case '.':
          answer[cell] = JumpCrosswordBoard.jump;
        case final letter:
          answer[cell] = letter;
          if (!hidden.contains(row * width + column)) givens[cell] = letter;
      }
    }
  }
  final frame = JumpCrosswordBoard(
    height: rows.length,
    width: width,
    walls: walls,
    words: const [],
  );
  return JumpCrosswordBoard(
    height: frame.height,
    width: frame.width,
    walls: walls,
    words: [
      for (final span in frame.spans)
        (
          text: span
              .map((cell) => answer[cell]!)
              .where((tile) => tile != JumpCrosswordBoard.jump)
              .join(),
          span: span.length,
        ),
    ],
    givens: givens,
  );
}

final jumpingCrosswordBanks = <String, List<JumpCrosswordBoard>>{
  'en': [
    _field(['.AT', 'ARE', 'TEA'], {2, 7}),
    _field(['.AN', 'ARE', 'NET'], {1, 5, 7}),
    _field(['.ARE', 'AREA', 'REAR', 'EAR.'], {1, 6, 8, 12}),
    _field(['LIME', 'IDEA', 'MEAT', 'EAT.'], {1, 6, 9, 11, 13}),
    _field(['.ARE#F', 'AREA#O', 'REAR#X', 'EAR.##'], {1, 5, 6, 9, 13, 19}),
  ],
  'ru': [
    _field(['СОН', 'ОНА', 'НА.'], {1, 5}),
    _field(['КОТ', 'ОСА', 'ТА.'], {0, 3, 7}),
    _field(['ДОМ#', 'ОСАМ', 'МАК.'], {0, 2, 4, 9}),
    _field(['КОТ#', 'ОСАМ', 'ТАК.'], {1, 4, 5, 6, 8, 10}),
    _field(['СОН#Н', 'ОНА#Е', 'НА.#Т'], {0, 2, 4, 5, 9, 10, 14}),
  ],
};
