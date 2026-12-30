import '../diogen/logic_model.dart';
import 'model.dart';

final arithmeticSquareCourse = [
  _deal(
    [4, 6, 3, 7, 8, 5, 9, 2, 1],
    ['+-', '-+', '++', '++', '-+', '+-'],
    [7, 4, 12, 20, 0, 7],
    [4, 5, 6],
  ),
  _deal(
    [9, 2, 1, 5, 8, 3, 7, 6, 4],
    ['+-', '++', '+-', '-+', '-+', '-+'],
    [10, 16, 9, 11, 0, 2],
    [0, 6, 8],
  ),
  _deal(
    [6, 7, 8, 1, 9, 2, 5, 3, 4],
    ['-+', '*+', '*-', '++', '-+', '--'],
    [7, 11, 11, 12, 1, 2],
    [0, 2],
  ),
  _deal(
    [3, 1, 7, 5, 6, 9, 8, 4, 2],
    ['*+', '*-', '++', '**', '**', '*+'],
    [10, 21, 14, 120, 24, 65],
    [1, 2],
  ),
  _deal(
    [5, 3, 2, 8, 4, 9, 7, 1, 6],
    ['**', '+-', '--', '+-', '+*', '*/'],
    [30, 3, 0, 6, 7, 3],
    [0],
  ),
  _deal(
    [5, 7, 3, 9, 8, 2, 6, 4, 1],
    ['+-', '+-', '-+', '+*', '*/', '*-'],
    [9, 15, 3, 84, 14, 5],
    [4],
  ),
  _deal([5, 7, 6, 8, 3, 9, 4, 1, 2], ['*-', '-*', '//', '*/', '+/', '*+'], [
    29,
    45,
    2,
    10,
    10,
    56,
  ], []),
  _deal([9, 5, 7, 4, 1, 8, 3, 2, 6], ['*+', '++', '/*', '+-', '+-', '+-'], [
    52,
    13,
    9,
    10,
    4,
    9,
  ], []),
];

LogicPuzzle _deal(
  List<int> solution,
  List<String> operators,
  List<int> totals,
  List<int> fixed,
) {
  final board = ArithmeticSquare(
    operators: operators,
    totals: totals,
    givens: {for (final cell in fixed) cell: solution[cell]},
  );
  const glyphs = {'*': '×', '/': '÷', '-': '−', '+': '+'};
  return LogicPuzzle(
    layout: LogicLayout.square(3, 3),
    domain: sequence(9),
    solution: solution,
    rules: [
      LogicRule(sequence(9, start: 0), LogicRule.distinct),
      for (final (index, line) in arithmeticSquareLines.indexed)
        LogicRule.finalValues(
          line,
          (values) =>
              arithmeticSquareTotal(values, board.operators[index]) ==
              board.totals[index],
        ),
    ],
    clues: [
      for (final (index, line) in arithmeticSquareLines.indexed) ...[
        for (var op = 0; op < 2; op++)
          LogicClue(
            line.sublist(op, op + 2),
            glyphs[board.operators[index][op]]!,
            LogicClueKind.gap,
          ),
        LogicClue(
          line,
          '= ${board.totals[index]}',
          LogicClueKind.edge,
          end: true,
          direction: index < 3 ? (x: 1, y: 0) : (x: 0, y: 1),
        ),
      ],
    ],
    authoredBlanks: [
      for (var i = 0; i < 9; i++)
        if (fixed.contains(i)) '0' else '1',
    ].join(),
  );
}
