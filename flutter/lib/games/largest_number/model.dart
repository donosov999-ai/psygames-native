import '../diogen/logic_model.dart';

class LargestNumberPuzzle extends LogicPuzzle {
  factory LargestNumberPuzzle({
    required int side,
    required List<List<int>> regions,
    required List<int> solution,
    required Set<int> givens,
  }) {
    final layout = LogicLayout.square(side, side);
    final owner = <int, int>{
      for (final (index, region) in regions.indexed)
        for (final cell in region) cell: index,
    };
    if (side < 2 ||
        owner.length != side * side ||
        owner.keys.any((cell) => cell < 0 || cell >= side * side) ||
        regions.fold(0, (length, region) => length + region.length) !=
            owner.length ||
        regions.any((region) => region.isEmpty || region.length > 9) ||
        givens.any((cell) => !owner.containsKey(cell))) {
      throw ArgumentError('Regions must partition the Largest Number board');
    }
    for (final region in regions) {
      final reachable = <int>{region.first};
      final frontier = [region.first];
      for (var i = 0; i < frontier.length; i++) {
        for (final next in layout.neighbors(frontier[i])) {
          if (region.contains(next) && reachable.add(next)) frontier.add(next);
        }
      }
      if (reachable.length != region.length) {
        throw ArgumentError('Every number region must be connected');
      }
    }
    final maxima = [
      for (var cell = 0; cell < side * side; cell++)
        regions[owner[cell]!].length,
    ];
    final rules = [
      for (final region in regions)
        LogicRule(
          region,
          (values) =>
              LogicRule.distinct(values) &&
              values.every(
                (digit) =>
                    digit == unentered ||
                    (digit >= 1 && digit <= region.length),
              ),
        ),
      for (var cell = 0; cell < side * side; cell++)
        for (final other in layout.neighbors(cell))
          if (cell < other && owner[cell] != owner[other])
            LogicRule([cell, other], (values) {
              final left = values.first, right = values.last;
              return left == unentered ||
                  right == unentered ||
                  (left != right &&
                      (left != maxima[cell] || right != maxima[other]));
            }),
    ];
    return LargestNumberPuzzle._(
      layout: layout,
      domain: sequence(
        regions.map((region) => region.length).reduce((a, b) => a > b ? a : b),
      ),
      solution: solution,
      rules: rules,
      regions: regions,
      fixed: givens,
      authoredBlanks: [
        for (var i = 0; i < side * side; i++) givens.contains(i) ? '0' : '1',
      ].join(),
    );
  }

  LargestNumberPuzzle._({
    required super.layout,
    required super.domain,
    required super.solution,
    required super.rules,
    required super.regions,
    required super.fixed,
    required super.authoredBlanks,
  });
}
