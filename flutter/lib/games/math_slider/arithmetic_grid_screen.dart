import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../sudoku/keypad.dart';
import '../diogen/modal_course.dart';
import 'arithmetic_grid.dart';
import '../diogen/modal_routes.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class ArithmeticGridScreen extends StatefulWidget {
  const ArithmeticGridScreen({super.key});

  static String get title =>
      L.t('diogenUiMathSliderArithmeticGridScreenArithmeticGrid');

  static void open(BuildContext context) {
    openDiogenMode(context, 'arithmetic_grid');
  }

  @override
  State<ArithmeticGridScreen> createState() => _ArithmeticGridScreenState();
}

class _ArithmeticGridScreenState extends State<ArithmeticGridScreen>
    with DiogenModalCourse<ArithmeticGridScreen> {
  @override
  String get courseId => 'arithmetic_grid';

  @override
  int get courseLevelCount => ArithmeticGrid.boardCount;

  @override
  bool get courseBoardSolved => _board.solved;

  @override
  void resetCourseBoard(int index) {
    _index = index;
    _reset();
  }

  var _index = 0;
  late var _board = ArithmeticGrid.board(_index);
  int? _selected;

  void _reset() {
    _board = ArithmeticGrid.board(_index);
    _selected = null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final textTheme = Theme.of(context).textTheme;
    final solved = _board.solved;
    const size = ArithmeticGrid.size;
    final selected = _selected;

    Widget numberCell(int row, int column) {
      final index = row * size + column;
      final fixed = _board.given.containsKey(index);
      final value = _board.digit(index);
      final current = index == selected;
      final connected =
          selected != null &&
          (selected ~/ size == row || selected % size == column);

      return Semantics(
        label: L.f('diogenUiMathSliderArithmeticGridScreenRowColumn', {
          'v0': '${row + 1}',
          'v1': '${column + 1}',
        }),
        selected: current,
        readOnly: fixed,
        child: Material(
          color: fixed
              ? colors.cellAlt
              : connected
              ? Color.lerp(colors.cell, colors.link, .20)
              : colors.cell,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: current ? colors.selected : colors.boardLine,
              width: current ? 2 : 1,
            ),
          ),
          child: InkWell(
            key: ValueKey('arithmetic-grid-cell-$index'),
            borderRadius: BorderRadius.circular(8),
            onTap: fixed || solved
                ? null
                : () => setState(() => _selected = index),
            child: Center(
              child: Text(
                value?.toString() ?? '·',
                style: textTheme.titleLarge?.copyWith(
                  color: colors.onCell,
                  fontWeight: fixed ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final game = GameShell(
      hud: [courseLevelHud],
      title: ArithmeticGridScreen.title,
      levelMap: courseReady && coursePersonal,
      playLevel: courseReady && coursePersonal ? pickCourseLevel : null,
      toolbar: courseResult(context),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: restartCourse,
        ),
      ],
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => CenteredGameField.list(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Column(
                  children: [
                    for (var y = 0; y < 2 * size - 1; y++)
                      SizedBox(
                        height: y.isEven ? 48 : 30,
                        child: Row(
                          children: [
                            for (var x = 0; x < 2 * size - 1; x++)
                              Expanded(
                                flex: x.isEven ? 2 : 1,
                                child: switch ((y.isEven, x.isEven)) {
                                  (true, true) => numberCell(y ~/ 2, x ~/ 2),
                                  (true, false) => Center(
                                    child: Text(
                                      _board.operatorLabel(
                                        y ~/ 2,
                                        x ~/ 2,
                                        vertical: false,
                                      ),
                                    ),
                                  ),
                                  (false, true) => Center(
                                    child: Text(
                                      _board.operatorLabel(
                                        x ~/ 2,
                                        y ~/ 2,
                                        vertical: true,
                                      ),
                                    ),
                                  ),
                                  (false, false) => const SizedBox.shrink(),
                                },
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${L.t('label_rows')} ${_board.score(vertical: false)}/$size'
            '   ·   ${L.t('label_columns')} ${_board.score(vertical: true)}/$size',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          if (!solved)
            SudokuKeys(
              n: 9,
              digitKey: sudokuDigitKeys('arithmetic-grid'),
              enabled: selected != null,
              onDigit: (d) => editCourseBoard(() => _board.put(selected!, d)),
              onErase: () => editCourseBoard(() => _board.put(selected!, null)),
              onPaint: (_) {},
            ),
          if (solved)
            Text(
              L.t(
                'diogenUiMathSliderArithmeticGridScreenAllEquationsAreCorrect',
              ),
              key: const Key('arithmetic-grid-solved'),
              style: textTheme.titleMedium,
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      teaching: DiogenModeTeaching(
        preview: _arithmeticPreview(_board, selected),
        lesson: arithmeticGridLesson,
      ),
    );
  }
}

NativeSpatialLesson arithmeticGridLesson() {
  final before = ArithmeticGrid.board(0)..put(5, 1);
  final after = ArithmeticGrid.board(0)
    ..put(5, 1)
    ..put(4, 4);
  return NativeSpatialLesson([
    (
      explanation: L.t('diogenTeachArithmeticMultiply'),
      field: (_, _) => _arithmeticPreview(before, 4),
    ),
    (
      explanation: L.t('diogenTeachArithmeticFill'),
      field: (_, _) => _arithmeticPreview(after, 4),
    ),
  ]);
}

Widget _arithmeticPreview(ArithmeticGrid board, int? selected) => Center(
  child: FittedBox(
    fit: BoxFit.scaleDown,
    child: SizedBox(
      width: 320,
      child: _ArithmeticField(board: board, selected: selected),
    ),
  ),
);

class _ArithmeticField extends StatelessWidget {
  const _ArithmeticField({required this.board, this.selected});
  final ArithmeticGrid board;
  final int? selected;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final textTheme = Theme.of(context).textTheme;
    const size = ArithmeticGrid.size;
    final selected = this.selected;
    Widget numberCell(int row, int column) {
      final index = row * size + column;
      final fixed = board.given.containsKey(index);
      final value = board.digit(index);
      final current = index == selected;
      final connected =
          selected != null &&
          (selected ~/ size == row || selected % size == column);

      return Semantics(
        label: L.f('diogenUiMathSliderArithmeticGridScreenRowColumn', {
          'v0': '${row + 1}',
          'v1': '${column + 1}',
        }),
        selected: current,
        readOnly: fixed,
        child: Material(
          color: fixed
              ? colors.cellAlt
              : connected
              ? colors.highlight
              : colors.cell,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: current ? colors.selected : colors.boardLine,
              width: current ? 2 : 1,
            ),
          ),
          child: InkWell(
            key: ValueKey('arithmetic-grid-cell-$index'),
            borderRadius: BorderRadius.circular(8),
            child: Center(
              child: Text(
                value?.toString() ?? '·',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: fixed ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              for (var y = 0; y < 2 * size - 1; y++)
                SizedBox(
                  height: y.isEven ? 48 : 30,
                  child: Row(
                    children: [
                      for (var x = 0; x < 2 * size - 1; x++)
                        Expanded(
                          flex: x.isEven ? 2 : 1,
                          child: switch ((y.isEven, x.isEven)) {
                            (true, true) => numberCell(y ~/ 2, x ~/ 2),
                            (true, false) => Center(
                              child: Text(
                                board.operatorLabel(
                                  y ~/ 2,
                                  x ~/ 2,
                                  vertical: false,
                                ),
                              ),
                            ),
                            (false, true) => Center(
                              child: Text(
                                board.operatorLabel(
                                  x ~/ 2,
                                  y ~/ 2,
                                  vertical: true,
                                ),
                              ),
                            ),
                            (false, false) => const SizedBox.shrink(),
                          },
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
