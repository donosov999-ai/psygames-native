import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../spatial_hub/native_lesson.dart';
import 'board.dart';
import 'model.dart';

NativeSpatialLesson numericPyramidLesson(NumericPyramidMode mode) {
  final math = mode == NumericPyramidMode.arithmetic;
  final puzzle = NumericPyramidPuzzle(
    mode: mode,
    height: 3,
    projectedRows: 2,
    shaded: const {1},
    dots: const [(0, 1)],
    solution: math ? const [2, 1, 1, 1, 2, 3] : const [1, 2, 3, 3, 1, 2],
    blanks: '111111',
  );
  return NativeSpatialLesson([
    (
      explanation: math
          ? L.t('worldNumberPyramidLesson')
          : L.t('worldBalancedParityLesson'),
      field: (_, side) => SizedBox.square(
        dimension: side,
        child: NumericPyramidBoard(
          puzzle: puzzle,
          values: puzzle.solution,
          selected: 1,
        ),
      ),
    ),
  ]);
}
