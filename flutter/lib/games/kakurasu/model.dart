import '../diogen/logic_model.dart';

/// The two axes assign different weights to the very same shaded cell.
class Kakurasu {
  Kakurasu({required this.rowTargets, required this.columnTargets}) {
    if (rowTargets.isEmpty ||
        columnTargets.isEmpty ||
        !_validTargets(rowTargets, columnTargets.length) ||
        !_validTargets(columnTargets, rowTargets.length)) {
      throw ArgumentError('Invalid Kakurasu targets');
    }
  }

  final List<int> rowTargets;
  final List<int> columnTargets;

  late final layout = LogicLayout.square(
    columnTargets.length,
    rowTargets.length,
  );
  late final rules = [
    for (final (index, row) in layout.rows.indexed)
      _rule(row, rowTargets[index]),
    for (final (index, column) in layout.columns.indexed)
      _rule(column, columnTargets[index]),
  ];

  static bool _validTargets(List<int> targets, int length) => targets.every(
    (target) => target >= 0 && target <= length * (length + 1) ~/ 2,
  );

  static LogicRule _rule(List<int> cells, int target) =>
      LogicRule(cells, (values) {
        var chosen = 0;
        var openWeights = 1;
        for (final (index, value) in values.indexed) {
          final weight = index + 1;
          if (value == 1) chosen += weight;
          if (value == unentered) openWeights |= openWeights << weight;
        }
        final remaining = target - chosen;
        return remaining >= 0 && (openWeights >> remaining) & 1 == 1;
      });

  bool wins(Set<int> shaded) {
    if (shaded.any((cell) => cell < 0 || cell >= layout.cells.length)) {
      return false;
    }
    final board = [
      for (var cell = 0; cell < layout.cells.length; cell++)
        shaded.contains(cell) ? 1 : 0,
    ];
    return rules.every((rule) => rule.accepts(board));
  }

  LogicPuzzle rankedPuzzle(List<int> solution) => KakurasuPuzzle(
    layout: layout,
    domain: const [0, 1],
    solution: solution,
    rules: rules,
    symbols: LogicSymbols.shading,
    clues: [
      for (final (index, row) in layout.rows.indexed) ...[
        LogicClue(
          row,
          '${rowTargets[index]}',
          LogicClueKind.edge,
          direction: (x: 1, y: 0),
        ),
        LogicClue(
          row,
          '${index + 1}',
          LogicClueKind.edge,
          end: true,
          direction: (x: 1, y: 0),
        ),
      ],
      for (final (index, column) in layout.columns.indexed) ...[
        LogicClue(
          column,
          '${columnTargets[index]}',
          LogicClueKind.edge,
          direction: (x: 0, y: 1),
        ),
        LogicClue(
          column,
          '${index + 1}',
          LogicClueKind.edge,
          end: true,
          direction: (x: 0, y: 1),
        ),
      ],
    ],
    authoredBlanks: List.filled(solution.length, '1').join(),
  );
}

class KakurasuPuzzle extends LogicPuzzle {
  KakurasuPuzzle({
    required super.layout,
    required super.domain,
    required super.solution,
    required super.rules,
    required super.symbols,
    required super.clues,
    required super.authoredBlanks,
  });

  @override
  bool won(List<int> values) => super.won([
    for (final value in values)
      if (value == unentered) 0 else value,
  ]);
}
