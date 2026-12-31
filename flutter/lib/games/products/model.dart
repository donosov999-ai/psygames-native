import '../diogen/logic_model.dart';

/// All numbers 1 through 2N appear once; each axis line contains a pair
/// whose product equals its clue. The remaining cells are empty.
class ProductsPuzzle extends LogicPuzzle {
  ProductsPuzzle({
    required this.size,
    required this.rowProducts,
    required this.columnProducts,
    required this.blocked,
    required List<int> solution,
  }) : super(
         layout: LogicLayout.square(size, size),
         domain: sequence(size * 2 + 1, start: 0),
         symbols: LogicSymbols.gaps,
         solution: solution,
         rules: [
           LogicRule(
             sequence(size * size, start: 0),
             (values) => LogicRule.distinct(values, ignoreZero: true),
           ),
           ..._rules(size, rowProducts, columnProducts),
         ],
         clues: _clues(size, rowProducts, columnProducts),
         fixed: blocked,
         authoredBlanks: [
           for (var i = 0; i < size * size; i++)
             blocked.contains(i) ? '0' : '1',
         ].join(),
       ) {
    if (blocked.any((i) => i < 0 || i >= solution.length || solution[i] != 0)) {
      throw ArgumentError('A blocked Products cell must be empty');
    }
  }

  final int size;
  final List<int> rowProducts, columnProducts;
  final Set<int> blocked;

  @override
  bool won(List<int> values) => super.won([
    for (final value in values)
      if (value == unentered) 0 else value,
  ]);

  @override
  bool localConflict(int cell, List<int> values) {
    final value = values[cell];
    return value > 0 &&
        (values.where((other) => other == value).length > 1 ||
            super.localConflict(cell, values));
  }

  static LogicRule _pairRule(List<int> cells, int product, int maximum) {
    final pairs = [
      for (var low = 1; low <= maximum; low++)
        if (product % low == 0 &&
            low < product ~/ low &&
            product ~/ low <= maximum)
          (low, product ~/ low),
    ];
    return LogicRule(cells, (values) {
      final occupied = values.where((value) => value > 0).toList();
      if (occupied.length > 2 ||
          occupied.length + values.where((value) => value == unentered).length <
              2) {
        return false;
      }
      return switch (occupied) {
        [] => pairs.isNotEmpty,
        [final one] => pairs.any((pair) => pair.$1 == one || pair.$2 == one),
        [final a, final b] => a != b && a * b == product,
        _ => false,
      };
    });
  }

  static List<LogicRule> _rules(int size, List<int> rows, List<int> columns) {
    if (size < 2 || rows.length != size || columns.length != size) {
      throw ArgumentError('Invalid Products dimensions');
    }
    final layout = LogicLayout.square(size, size);
    return [
      for (final (i, line) in layout.rows.indexed)
        _pairRule(line, rows[i], size * 2),
      for (final (i, line) in layout.columns.indexed)
        _pairRule(line, columns[i], size * 2),
    ];
  }

  static List<LogicClue> _clues(int size, List<int> rows, List<int> columns) {
    final layout = LogicLayout.square(size, size);
    return [
      for (final (i, line) in layout.rows.indexed)
        LogicClue(
          line,
          '${rows[i]}',
          LogicClueKind.edge,
          end: true,
          direction: (x: 1, y: 0),
        ),
      for (final (i, line) in layout.columns.indexed)
        LogicClue(
          line,
          '${columns[i]}',
          LogicClueKind.edge,
          end: true,
          direction: (x: 0, y: 1),
        ),
    ];
  }
}
