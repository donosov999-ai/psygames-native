class GrowthGrid {
  const GrowthGrid({
    required this.rowTotals,
    required this.columnTotals,
    required this.diagonalTotals,
    required this.givens,
  });

  static const size = 4;

  final List<int> rowTotals;
  final List<int> columnTotals;
  final List<int> diagonalTotals;
  final Map<int, int> givens;

  static bool validNumber(int number) {
    if (number < 1 || number > 9999) return false;
    final digits = number.toString();
    for (var index = 1; index < digits.length; index++) {
      final previous = digits.codeUnitAt(index - 1);
      final current = digits.codeUnitAt(index);
      if (current == 48 ? index != digits.length - 1 : current <= previous) {
        return false;
      }
    }
    return true;
  }

  bool solves(List<int?> entries) {
    if (entries.length != size * size || entries.any((n) => n == null)) {
      return false;
    }
    final values = entries.cast<int>();
    if (!values.every(validNumber) ||
        givens.entries.any((entry) => values[entry.key] != entry.value)) {
      return false;
    }
    for (var line = 0; line < size; line++) {
      final row = values.sublist(line * size, (line + 1) * size);
      final column = [for (var r = 0; r < size; r++) values[r * size + line]];
      if (!_validLine(row, rowTotals[line]) ||
          !_validLine(column, columnTotals[line])) {
        return false;
      }
    }
    final downward = [for (var i = 0; i < size; i++) values[i * size + i]];
    final upward = [
      for (var i = 0; i < size; i++) values[i * size + size - 1 - i],
    ];
    return sum(downward) == diagonalTotals[0] &&
        sum(upward) == diagonalTotals[1];
  }

  static int sum(Iterable<int> values) => values.fold(0, (a, b) => a + b);

  static bool _validLine(List<int> values, int target) {
    if (sum(values) != target) return false;
    final strings = values.map((value) => value.toString()).toList();
    final lengths = strings.map((value) => value.length).toSet();
    return lengths.length == size &&
        strings.join().split('').toSet().length == 10;
  }

  static const stages = [
    GrowthGrid(
      rowTotals: [2862, 2844, 2862, 2862],
      columnTotals: [2853, 2871, 2844, 2862],
      diagonalTotals: [27, 9706],
      givens: {0: 8, 3: 2379, 5: 7, 6: 2359, 8: 356, 11: 10, 12: 2479, 15: 5},
    ),
    GrowthGrid(
      rowTotals: [3870, 3726, 4293, 1782],
      columnTotals: [2007, 4059, 3816, 3789],
      diagonalTotals: [15, 11836],
      givens: {0: 4, 6: 3456, 9: 3578, 15: 8},
    ),
  ];
}
