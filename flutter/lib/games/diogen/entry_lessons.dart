import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../spatial_hub/native_lesson.dart';
import '../sudoku/levels.dart';
import '../sudoku/marks.dart';
import '../sudoku/rules.dart';
import '../sudoku/screen.dart' show SudokuBoardView;
import 'boards.dart';
import 'game.dart';
import 'logic_model.dart';
import 'logic_view.dart';
import 'robot_calculator.dart';

const _coloredMineLessonKeys = <String>[
  'teachDiogenMinesCount',
  'teachDiogenMinesCheck',
];

NativeSpatialLesson diogenEntryLesson(String id) => switch (id) {
  'abc_second' => _abc(),
  'honeycomb_differences' => _differences(),
  'nurikabe' => _islands(),
  'counting_circles' => _circles(),
  'broken_calculator' => _calculator(),
  _ => throw ArgumentError.value(id),
};

/// A two-frame comparison on the actual puzzle geometry, independent of the
/// current draft. The wrong candidate must violate a real constraint; never
/// paint a cell red merely because it differs from the authored solution.
NativeSpatialLesson diogenLogicComparison(LogicPuzzle puzzle, String ruleKey) {
  final board = [...puzzle.solution];
  late final int focus;
  var found = false;
  Iterable<int> lessonCells() sync* {
    for (final clue in puzzle.clues) {
      yield* clue.cells.where((i) => puzzle.givens[i] == unentered);
    }
    yield* puzzle.givens.indexed
        .where((entry) => entry.$2 == unentered)
        .map((entry) => entry.$1);
  }

  for (final cell in lessonCells().toSet()) {
    for (final value in puzzle.domain) {
      if (value == puzzle.solution[cell]) continue;
      board[cell] = value;
      if (puzzle.conflicts(cell, board)) {
        focus = cell;
        found = true;
        break;
      }
    }
    if (found) break;
    board[cell] = puzzle.solution[cell];
  }
  if (!found) {
    // Some boards are freely matchable up to an interchangeable piece ID.
    // Show a verified completed example rather than guessing a wrong move.
    final cell = puzzle.givens.indexOf(unentered);
    final index = cell < 0 ? 0 : cell;
    return NativeSpatialLesson([
      _logicFrame(L.t(ruleKey), puzzle, puzzle.givens, index),
      _logicFrame(
        L.t('teachDiogenExampleChecked'),
        puzzle,
        puzzle.solution,
        index,
      ),
    ]);
  }
  return NativeSpatialLesson([
    _logicFrame(
      '${L.t('teachDiogenExampleConflict')} ${L.t(ruleKey)}',
      puzzle,
      board,
      focus,
    ),
    _logicFrame(
      L.t('teachDiogenExampleChecked'),
      puzzle,
      puzzle.solution,
      focus,
    ),
  ]);
}

NativeSpatialLesson diogenPatternLesson(DiogenGame game) {
  if (game == DiogenGame.tentPairs) {
    return NativeSpatialLesson([
      _gridFrame(3, const {4: '♠', 3: '▲'}, 5, 'teachDiogenTentsPlace'),
      _gridFrame(3, const {4: '♠', 3: '▲', 5: '▲'}, 5, 'teachDiogenTentsCheck'),
    ]);
  }
  if (game == DiogenGame.coloredMines) {
    return NativeSpatialLesson([
      _gridFrame(3, const {4: '▲1\n◆1', 0: '▲'}, 8, _coloredMineLessonKeys[0]),
      _gridFrame(
        3,
        const {4: '▲1\n◆1', 0: '▲', 8: '◆'},
        8,
        _coloredMineLessonKeys[1],
      ),
    ]);
  }
  return NativeSpatialLesson([
    _gridFrame(4, const {0: '+'}, 1, 'teachDiogenMagnetsPair'),
    _gridFrame(4, const {0: '+', 1: '−'}, 1, 'teachDiogenMagnetsCheck'),
  ]);
}

SpatialLessonFrame _gridFrame(
  int side,
  Map<int, String> marks,
  int focus,
  String explanation,
) => (
  explanation: L.t(explanation),
  field: (_, height) => DiogenGrid(
    n: side,
    height: height,
    selected: focus,
    tile: (i) => marks[i] ?? '',
    onTap: (_) {},
  ),
);

NativeSpatialLesson diogenGardenLesson() {
  SpatialLessonFrame frame(String key, Set<int> patch) => (
    explanation: L.t(key),
    field: (_, height) => DiogenGrid(
      n: 4,
      height: height,
      tile: (i) => i == 0 ? '4' : '',
      selected: 0,
      color: (i, scheme) => patch.contains(i)
          ? scheme.primaryContainer
          : scheme.surfaceContainerHighest,
      onTap: (_) {},
    ),
  );
  return NativeSpatialLesson([
    frame('teachDiogenGardenReject', const {0, 1, 2, 3}),
    frame('teachDiogenGardenAccept', const {0, 1, 4, 5}),
  ]);
}

SpatialLessonFrame _logicFrame(
  String explanation,
  LogicPuzzle puzzle,
  List<int> values,
  int selected,
) => (
  explanation: explanation,
  field: (_, side) => Center(
    child: SizedBox.square(
      dimension: side,
      child: LogicBoardView(
        puzzle: puzzle,
        values: values,
        selected: selected,
        marks: const [],
        onTap: (_) {},
      ),
    ),
  ),
);

NativeSpatialLesson _abc() {
  final puzzle = LogicPuzzle(
    layout: LogicLayout.square(3, 1),
    domain: const [0, 1, 3],
    solution: const [1, 0, 3],
    rules: const [],
    symbols: LogicSymbols.letters,
    clues: const [
      LogicClue([0, 1, 2], 'C', LogicClueKind.edge, direction: (x: 1, y: 0)),
    ],
  );
  return NativeSpatialLesson([
    _logicFrame(L.t('diogenAbcLessonSkip'), puzzle, [1, 0, unentered], 1),
    _logicFrame(L.t('diogenAbcLessonPlace'), puzzle, [1, 0, 3], 2),
  ]);
}

NativeSpatialLesson _differences() {
  final puzzle = LogicPuzzle(
    layout: LogicLayout(const [
      (x: 0, y: 0),
      (x: 1, y: 0),
      (x: 0, y: 1),
    ], hex: true),
    domain: const [2, 4, 5, 8],
    solution: const [2, 8, 5],
    rules: const [],
  );
  return NativeSpatialLesson([
    _logicFrame(L.t('diogenHoneyLessonReject'), puzzle, [2, 4, unentered], 1),
    _logicFrame(L.t('diogenHoneyLessonAllow'), puzzle, [2, 8, 5], 2),
  ]);
}

NativeSpatialLesson _islands() {
  final puzzle = LogicPuzzle(
    layout: LogicLayout.square(3, 2),
    domain: const [0, 1],
    solution: const [1, 1, 0, 0, 0, 0],
    rules: const [],
    symbols: LogicSymbols.land,
    clues: const [
      LogicClue([0], '2', LogicClueKind.center),
    ],
    fixed: const {0},
  );
  return NativeSpatialLesson([
    _logicFrame(L.t('diogenIslandLessonArea'), puzzle, [
      1,
      1,
      unentered,
      unentered,
      unentered,
      unentered,
    ], 1),
    _logicFrame(L.t('diogenIslandLessonWater'), puzzle, [1, 1, 0, 0, 0, 0], 4),
  ]);
}

NativeSpatialLesson _circles() {
  const solution = [
    [1, 2, 3, 4],
    [3, 4, 1, 2],
    [2, 1, 4, 3],
    [4, 3, 2, 1],
  ];
  const puzzle = [
    [0, 2, 0, 0],
    [0, 0, 0, 0],
    [2, 0, 0, 0],
    [0, 0, 0, 0],
  ];
  final board = SudokuBoard(
    level: 1,
    n: 4,
    br: 2,
    bc: 2,
    variant: 'counting-circles',
    puzzle: puzzle,
    solution: solution,
    geometry: const BoardGeometry(countingCircles: [1, 7]),
  );
  SpatialLessonFrame frame(String explanation, bool placeSecond) => (
    explanation: explanation,
    field: (_, side) => SudokuBoardView(
      board: board,
      height: side,
      grid: placeSecond
          ? const [
              [0, 2, 0, 0],
              [0, 0, 0, 2],
              [2, 0, 0, 0],
              [0, 0, 0, 0],
            ]
          : puzzle,
      given: [for (final row in puzzle) row.map((v) => v != 0).toList()],
      marks: List.generate(4, (_) => List.filled(4, 0)),
      colors: List.generate(4, (_) => List.filled(4, noSudokuColor)),
      selected: placeSecond ? (r: 1, c: 3) : (r: 0, c: 1),
      onTap: (_, _) {},
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('diogenCircleLessonGiven'), false),
    frame(L.t('diogenCircleLessonPlace'), true),
  ]);
}

NativeSpatialLesson _calculator() {
  int swap(int mask) => (mask & ~18) | ((mask & 16) >> 3) | ((mask & 2) << 3);
  final rows = [
    for (final row in const [
      [1, 2],
      [3],
      [3, 6],
    ])
      [for (final digit in row) swap(sevenSegments[digit])],
  ];
  SpatialLessonFrame frame(String explanation, bool restore) => (
    explanation: explanation,
    field: (_, side) => Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, row) in rows.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: 18, child: Text(const ['', '×', '='][i])),
                  if (row.length == 1) const SegmentDigit(0),
                  for (final mask in row)
                    SegmentDigit(restore ? swap(mask) : mask),
                ],
              ),
            ),
          if (restore) const Text('12 × 3 = 36'),
        ],
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('diogenCalcLessonSegments'), false),
    frame(L.t('diogenCalcLessonRestore'), true),
  ]);
}
