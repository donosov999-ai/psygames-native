import '../diogen/logic_model.dart';

enum TomTomOperation {
  add('+'),
  subtract('−'),
  multiply('×'),
  divide('÷');

  const TomTomOperation(this.symbol);
  final String symbol;

  bool matches(List<int> digits, int target) {
    final largest = digits.reduce((a, b) => a > b ? a : b);
    final product = digits.fold(1, (a, b) => a * b);
    return switch (this) {
      add => total(digits) == target,
      subtract => 2 * largest - total(digits) == target,
      multiply => product == target,
      divide => largest == target * (product ~/ largest),
    };
  }
}

class TomTomCage {
  const TomTomCage(this.cells, this.target, [this.operation]);
  final List<int> cells;
  final int target;
  final TomTomOperation? operation;

  String get clue => '${operation?.symbol ?? ''}$target';

  bool accepts(List<int> digits) {
    if (digits.length != cells.length || digits.any((digit) => digit < 1)) {
      return false;
    }
    return operation?.matches(digits, target) ??
        TomTomOperation.values.any((op) => op.matches(digits, target));
  }
}

class TomTomPuzzle extends LogicPuzzle {
  factory TomTomPuzzle({
    required int side,
    required List<TomTomCage> cages,
    required List<int> solution,
  }) {
    final layout = LogicLayout.square(side, side);
    final covered = cages.expand((cage) => cage.cells).toList();
    if (side < 3 ||
        covered.length != layout.cells.length ||
        covered.toSet().length != covered.length ||
        covered.any((cell) => cell < 0 || cell >= layout.cells.length) ||
        cages.any((cage) => components(layout, cage.cells).length != 1)) {
      throw ArgumentError('Invalid TomTom cage coverage');
    }
    final given = {
      for (final cage in cages)
        if (cage.cells.length == 1) cage.cells.single,
    };
    return TomTomPuzzle._(
      layout: layout,
      domain: sequence(side),
      solution: solution,
      rules: [
        for (final axis in [...layout.rows, ...layout.columns])
          LogicRule(axis, LogicRule.distinct),
        for (final cage in cages)
          LogicRule.finalValues(cage.cells, cage.accepts),
      ],
      regions: [for (final cage in cages) cage.cells],
      cellLabels: {
        for (final cage in cages)
          if (cage.cells.length > 1) cage.cells.first: cage.clue,
      },
      fixed: given,
      authoredBlanks: [
        for (var cell = 0; cell < layout.cells.length; cell++)
          given.contains(cell) ? '0' : '1',
      ].join(),
    );
  }

  TomTomPuzzle._({
    required super.layout,
    required super.domain,
    required super.solution,
    required super.rules,
    required super.regions,
    required super.cellLabels,
    required super.fixed,
    required super.authoredBlanks,
  });
}
