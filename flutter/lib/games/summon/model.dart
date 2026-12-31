import '../diogen/logic_model.dart';

class SummonPuzzle extends LogicPuzzle {
  factory SummonPuzzle({
    required int width,
    required int height,
    required List<List<int>> regions,
    required List<int> digits,
    required List<int> edgeSums,
    required List<int> solution,
  }) {
    final layout = LogicLayout.square(width, height);
    final axes = [...layout.rows, ...layout.columns];
    final covered = regions.expand((region) => region).toList();
    if (width < 2 ||
        height < 2 ||
        digits.isEmpty ||
        digits.first < 1 ||
        digits.last > 9 ||
        digits.indexed.any((entry) => entry.$2 != digits.first + entry.$1) ||
        edgeSums.length != axes.length ||
        covered.length != layout.cells.length ||
        covered.toSet().length != covered.length ||
        covered.any((cell) => cell < 0 || cell >= layout.cells.length) ||
        regions.any(
          (region) =>
              region.length < digits.length ||
              components(layout, region).length != 1,
        )) {
      throw ArgumentError('Invalid Summon board');
    }
    final rules = [
      for (final region in regions)
        LogicRule(region, (values) {
          final present = values.where((value) => value > 0).length;
          return LogicRule.distinct(values, ignoreZero: true) &&
              present <= digits.length &&
              present + values.where((value) => value == unentered).length >=
                  digits.length;
        }),
      for (var cell = 0; cell < layout.cells.length; cell++)
        for (final other in layout.neighbors(cell, corners: true))
          if (cell < other)
            LogicRule([
              cell,
              other,
            ], (values) => values.first <= 0 || values.first != values.last),
      for (final (index, cells) in axes.indexed)
        LogicRule(cells, (values) {
          final sum = summonLineSum(values);
          return values.contains(unentered)
              ? sum <= edgeSums[index]
              : sum == edgeSums[index];
        }),
    ];
    return SummonPuzzle._(
      layout: layout,
      domain: [0, ...digits],
      solution: solution,
      rules: rules,
      regions: regions,
      digitCount: regions.length * digits.length,
      clues: [
        for (final (index, cells) in axes.indexed)
          LogicClue(
            cells,
            '${edgeSums[index]}',
            LogicClueKind.edge,
            end: true,
            direction: index < height ? (x: 1, y: 0) : (x: 0, y: 1),
          ),
      ],
    );
  }

  SummonPuzzle._({
    required super.layout,
    required super.domain,
    required super.solution,
    required super.rules,
    required super.regions,
    required super.clues,
    required this.digitCount,
  }) : super(
         symbols: LogicSymbols.gaps,
         authoredBlanks: List.filled(layout.cells.length, '1').join(),
       );

  final int digitCount;
  String get digitRange => '${domain[1]}–${domain.last}';

  @override
  bool won(List<int> values) =>
      super.won([for (final value in values) value == unentered ? 0 : value]);
}

int summonLineSum(Iterable<int> values) {
  var sum = 0;
  var run = 0;
  for (final value in values) {
    if (value > 0) {
      run = run * 10 + value;
    } else {
      sum += run;
      run = 0;
    }
  }
  return sum + run;
}
