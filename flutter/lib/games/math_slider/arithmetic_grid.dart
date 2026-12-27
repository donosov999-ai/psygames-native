import 'exact_arithmetic.dart';

class ArithmeticGrid {
  ArithmeticGrid({
    required List<String> rows,
    required List<String> columns,
    required Map<int, int> given,
  }) : _rows = rows.map(_signs).toList(),
       _columns = columns.map(_signs).toList(),
       given = Map.unmodifiable(given),
       _digits = List.generate(size * size, (cell) => given[cell]);

  static const size = 4;
  final List<List<ArithmeticSign>> _rows;
  final List<List<ArithmeticSign>> _columns;
  final Map<int, int> given;
  final List<int?> _digits;

  static const boardCount = 2;

  static ArithmeticGrid board(int index) => switch (index) {
    0 => ArithmeticGrid(
      rows: ['*+', '-*', '-/', '**'],
      columns: ['*/', '*/', '-/', '+/'],
      given: {6: 1, 7: 3, 8: 4, 9: 1, 12: 1, 14: 4, 15: 8},
    ),
    1 => ArithmeticGrid(
      rows: ['*/', '/*', '**', '-/'],
      columns: ['+-', '*/', '++', '*/'],
      given: {1: 8, 4: 8, 6: 1, 10: 4},
    ),
    _ => throw RangeError.range(index, 0, boardCount - 1),
  };

  static List<ArithmeticSign> _signs(String pattern) => [
    for (final character in pattern.split(''))
      switch (character) {
        '+' => ArithmeticSign.add,
        '-' => ArithmeticSign.subtract,
        '*' => ArithmeticSign.multiply,
        '/' => ArithmeticSign.divide,
        _ => throw ArgumentError.value(pattern, 'pattern'),
      },
  ];

  int? digit(int cell) => _digits[cell];

  bool put(int cell, int? value) {
    if (given.containsKey(cell) ||
        (value != null && (value < 1 || value > 9))) {
      return false;
    }
    _digits[cell] = value;
    return true;
  }

  bool lineCorrect(int index, {required bool vertical}) {
    final cells = [
      for (var offset = 0; offset < size; offset++)
        _digits[vertical ? offset * size + index : index * size + offset],
    ];
    if (cells.any((value) => value == null)) return false;

    ExactNumber number(int offset) => ExactNumber.integer(cells[offset]!);
    final [first, second] = (vertical ? _columns : _rows)[index];
    final rightFirst = !first.isProduct && second.isProduct;
    final outcome = rightFirst
        ? first.apply(number(0), second.apply(number(1), number(2))!)
        : second.apply(first.apply(number(0), number(1))!, number(2));
    return outcome == number(3);
  }

  String operatorLabel(int line, int slot, {required bool vertical}) =>
      slot == 2 ? '=' : (vertical ? _columns : _rows)[line][slot].label;

  int score({required bool vertical}) => [
    for (var index = 0; index < size; index++)
      if (lineCorrect(index, vertical: vertical)) index,
  ].length;

  bool get solved =>
      score(vertical: false) == size && score(vertical: true) == size;
}
