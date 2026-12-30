import '../word_crossword/model.dart';
import 'model.dart';

DoubleCrosswordBoard _field(
  List<String> rows,
  int seam,
  Set<String> shown,
  Set<int> hidden,
) {
  final height = rows.length;
  final width = rows.first.length;
  final black = <CrosswordCell>{};
  final givens = <CrosswordCell, String>{};
  final left = <CrosswordCell, String>{};
  final right = <CrosswordCell, String>{};
  for (final (row, line) in rows.indexed) {
    for (var column = 0; column < width; column++) {
      final cell = (row: row, column: column);
      final letter = line[column];
      if (letter == '#') {
        black.add(cell);
      } else {
        if (shown.contains(letter) || !hidden.contains(row * width + column)) {
          givens[cell] = letter;
        }
        (column < seam ? left : right)[cell] = letter;
      }
    }
  }
  final grid = WordCrosswordBoard(
    height: height,
    width: width,
    words: const [],
  );
  return DoubleCrosswordBoard(
    width: width,
    height: height,
    black: black,
    givens: givens,
    shownLetters: shown,
    words: [
      for (final run in [...grid.runs(left), ...grid.runs(right)]) run.text,
    ],
  );
}

final doubleCrosswordBanks = {
  'en': [
    _field(['INON', 'TONO'], 2, {'N'}, {0, 4}),
    _field(['INAN', 'TOTO'], 2, {'T', 'A'}, {0, 2, 7}),
    _field(['ATAN', 'NOTO', 'DOEW'], 2, {'A', 'O'}, {1, 4, 8, 10}),
    _field(['CATAT', 'ARENO', 'TEADO'], 3, {'A', 'T'}, {0, 4, 6, 8, 13}),
    _field(['BADAT', 'ARENO', 'DENDO'], 4, {'A', 'O'}, {
      0,
      2,
      4,
      5,
      10,
      11,
      14,
      15,
    }),
  ],
  'ru': [
    _field(['ОНДА', 'НААХ'], 2, {'А'}, {0, 6, 7}),
    _field(['ИЗДА', 'ЗААХ'], 2, {'З', 'А'}, {0, 2, 7}),
    _field(['СОТО', 'ОНАН', 'НАКА'], 2, {'Н'}, {0, 2, 5, 6, 10}),
    _field(['СОНСО', 'ОНАОН', 'НАСНА'], 3, {'О'}, {0, 2, 3, 9, 10, 12}),
    _field(['КОТСО', 'ОСАОН', 'ТАКНА'], 3, {'А'}, {0, 1, 4, 8, 9, 10, 13}),
  ],
};
