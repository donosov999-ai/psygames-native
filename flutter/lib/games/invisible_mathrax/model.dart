import '../diogen/logic_model.dart';

enum MathraxOperation {
  sum('+'),
  difference('−'),
  product('×'),
  quotient('÷'),
  even('E'),
  odd('O');

  const MathraxOperation(this.symbol);
  final String symbol;
}

class MathraxClue {
  const MathraxClue(this.corner, this.operation, [this.result]);

  final int corner;
  final MathraxOperation operation;
  final int? result;

  String get label =>
      result == null ? operation.symbol : '$result${operation.symbol}';

  bool accepts(int? first, int? second, int? third, int? fourth) {
    switch (operation) {
      case MathraxOperation.even:
      case MathraxOperation.odd:
        final odd = operation == MathraxOperation.odd;
        return [
          first,
          second,
          third,
          fourth,
        ].every((digit) => digit == null || digit.isOdd == odd);
      default:
        return _diagonal(first, fourth) && _diagonal(second, third);
    }
  }

  bool _diagonal(int? a, int? b) {
    if (a == null || b == null) {
      final remaining = a ?? b;
      return remaining != null && remaining == result;
    }
    final lo = a < b ? a : b;
    final hi = a < b ? b : a;
    return switch (operation) {
      MathraxOperation.sum => lo + hi == result,
      MathraxOperation.difference => hi - lo == result,
      MathraxOperation.product => lo * hi == result,
      MathraxOperation.quotient => lo > 0 && hi % lo == 0 && hi ~/ lo == result,
      _ => false,
    };
  }
}

class InvisibleMathraxDeal {
  InvisibleMathraxDeal({
    required this.size,
    required this.givens,
    required this.clues,
  }) : layout = LogicLayout.square(size, size);

  final int size;
  final Map<int, int> givens;
  final List<MathraxClue> clues;
  final LogicLayout layout;

  List<int> opening() => [
    for (var i = 0; i < size * size; i++) givens[i] ?? unentered,
  ];

  Set<int> conflicts(List<int> values, Set<int> invisible) {
    final invalid = <int>{};
    for (final lane in [...layout.rows, ...layout.columns]) {
      final hidden = lane.where(invisible.contains).toList();
      if (hidden.length != 1) invalid.addAll(hidden.isEmpty ? lane : hidden);
      final seen = <int, int>{};
      for (final cell in lane) {
        final prior = seen[values[cell]];
        if (prior != null) invalid.addAll([prior, cell]);
        seen[values[cell]] = cell;
      }
    }
    final hiddenDigits = <int, int>{};
    for (final cell in invisible) {
      final prior = hiddenDigits[values[cell]];
      if (prior != null) invalid.addAll([prior, cell]);
      hiddenDigits[values[cell]] = cell;
    }
    for (final clue in clues) {
      final top = clue.corner;
      final cells = [top, top + 1, top + size, top + size + 1];
      final [a, b, c, d] = [
        for (final cell in cells)
          invisible.contains(cell) ? null : values[cell],
      ];
      if (!clue.accepts(a, b, c, d)) invalid.addAll(cells);
    }
    return invalid;
  }

  bool canRestore(List<int> values, Set<int> invisible) =>
      values.length == size * size &&
      invisible.every((cell) => cell >= 0 && cell < values.length) &&
      values.indexed.every(
        (entry) => givens.containsKey(entry.$1)
            ? givens[entry.$1] == entry.$2
            : entry.$2 == unentered || (entry.$2 > 0 && entry.$2 <= size),
      );

  bool solved(List<int> values, Set<int> invisible) =>
      canRestore(values, invisible) &&
      !values.contains(unentered) &&
      invisible.length == size &&
      conflicts(values, invisible).isEmpty;
}
