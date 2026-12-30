import '../diogen/logic_model.dart';

enum NumericPyramidMode { arithmetic, parity }

class NumericPyramidPuzzle extends LogicPuzzle {
  NumericPyramidPuzzle({
    required this.mode,
    required this.height,
    required this.projectedRows,
    required this.shaded,
    required this.dots,
    required super.solution,
    required String blanks,
  }) : super(
         layout: LogicLayout([
           for (var r = 0; r < height; r++)
             for (var c = 0; c <= r; c++) (x: c, y: r),
         ]),
         domain: [for (var n = 1; n <= height; n++) n],
         authoredBlanks: blanks,
         rules: [
           ..._rowRules(mode, height, shaded),
           for (final (a, b) in dots)
             LogicRule.finalValues([
               a,
               b,
             ], (values) => (values[0] - values[1]).abs() == 1),
           if (mode == NumericPyramidMode.arithmetic)
             for (var r = 0; r < height - 1; r++)
               for (var c = 0; c <= r; c++)
                 LogicRule.finalValues([
                   start(r) + c,
                   start(r + 1) + c,
                   start(r + 1) + c + 1,
                 ], (v) => v[0] == v[1] + v[2] || v[0] == (v[1] - v[2]).abs())
           else ...[
             for (final index in shaded)
               LogicRule.finalValues([index], (v) => v.single.isEven),
             for (var c = 0; c < height; c++) ...[
               LogicRule([
                 for (var r = c; r < height; r++) start(r) + c,
               ], LogicRule.distinct),
               LogicRule([
                 for (var r = c; r < height; r++) start(r) + r - c,
               ], LogicRule.distinct),
             ],
             LogicRule([for (var i = 0; i < start(height); i++) i], (v) {
               final quota = (height + 1) ~/ 2;
               final counts = List.filled(height + 1, 0);
               for (final value in v) {
                 if (value != unentered && ++counts[value] > quota) {
                   return false;
                 }
               }
               return true;
             }),
           ],
         ],
       ) {
    final projectionSize = start(projectedRows);
    if (projectedRows < 1 ||
        projectedRows > height ||
        blanks.length != start(height) ||
        (mode == NumericPyramidMode.parity && height.isEven) ||
        shaded.any(
          (i) =>
              i < 0 ||
              i >=
                  (mode == NumericPyramidMode.parity
                      ? projectionSize
                      : projectedRows),
        )) {
      throw ArgumentError('Invalid pyramid projection');
    }
  }

  final NumericPyramidMode mode;
  final int height;
  final int projectedRows;

  // An arithmetic shadow marks a whole row. A parity shadow marks a cell.
  final Set<int> shaded;
  final List<(int, int)> dots;

  static int start(int row) => row * (row + 1) ~/ 2;

  bool shadedCell(int cell) => shaded.contains(
    mode == NumericPyramidMode.arithmetic ? layout.cells[cell].y : cell,
  );

  static List<LogicRule> _rowRules(
    NumericPyramidMode mode,
    int height,
    Set<int> shaded,
  ) => [
    for (var r = 0; r < height; r++)
      if (mode == NumericPyramidMode.arithmetic && shaded.contains(r))
        LogicRule.finalValues([
          for (var i = start(r); i < start(r + 1); i++) i,
        ], (values) => values.length != values.toSet().length)
      else
        LogicRule([
          for (var i = start(r); i < start(r + 1); i++) i,
        ], LogicRule.distinct),
  ];
}
