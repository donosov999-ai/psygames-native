import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../sudoku/keypad.dart';
import 'boards.dart' show SegmentDigit;
import 'modal_course.dart';
import 'robot_calculator.dart' show sevenSegments;
import 'segment_multiplication.dart';
import 'modal_routes.dart';
import 'modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class SegmentMultiplicationScreen extends StatefulWidget {
  const SegmentMultiplicationScreen({super.key});

  static String get title => L.t('lr_math_sprint_mult_title');

  static void open(BuildContext context) {
    openDiogenMode(context, 'segment_multiplication');
  }

  @override
  State<SegmentMultiplicationScreen> createState() =>
      _SegmentMultiplicationScreenState();
}

class _SegmentMultiplicationScreenState
    extends State<SegmentMultiplicationScreen>
    with DiogenModalCourse<SegmentMultiplicationScreen> {
  var _stage = 0;
  var _active = (0, 0);
  bool? _checked;

  SegmentMultiplication get _board => SegmentMultiplication.puzzles[_stage];

  List<List<int?>> _blank() => [
    for (final row in _board.clues) List<int?>.filled(row.length, null),
  ];

  late var _digits = _blank();

  @override
  String get courseId => 'segment_multiplication';

  @override
  int get courseLevelCount => SegmentMultiplication.puzzles.length;

  @override
  bool get courseBoardSolved => _checked == true;

  @override
  void resetCourseBoard(int index) {
    _stage = index;
    _digits = _blank();
    _active = (0, 0);
    _checked = null;
  }

  void _edit(int? digit) {
    if (!courseReady || _checked == true) return;
    final (row, col) = _active;
    editCourseBoard(() {
      _digits[row][col] = digit;
      _checked = _digits.every((row) => row.every((digit) => digit != null))
          ? _board.solves(_digits)
          : null;
      if (digit == null) return;
      if (col + 1 < _digits[row].length) {
        _active = (row, col + 1);
      } else if (row + 1 < _digits.length) {
        _active = (row + 1, 0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final board = _board;
    final check = _checked;
    final theme = Theme.of(context);
    final game = GameShell(
      title: SegmentMultiplicationScreen.title,
      hud: [courseLevelHud],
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
          Text(
            L.t(
              'diogenUiDiogenSegmentMultiplicationScreenRestoreTheDigitsInThe',
            ),
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: 38.0 * board.clues.last.length + 24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (row, line) in board.clues.indexed) ...[
                        if (row == 2 || row == board.clues.length - 1)
                          SizedBox(
                            width: 38.0 * board.clues.last.length + 24,
                            child: const Divider(),
                          ),
                        Padding(
                          padding: EdgeInsets.only(
                            right:
                                38.0 *
                                (row >= 2 && row < board.clues.length - 1
                                    ? row - 2
                                    : 0),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (row == 1)
                                const SizedBox(width: 24, child: Text('×')),
                              for (var col = 0; col < line.length; col++)
                                _cell(board, theme, row, col),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          SudokuKeys(
            values: sudokuDecimalDigits,
            digitKey: sudokuDigitKeys('segment-times'),
            enabled: courseReady && check != true,
            onDigit: _edit,
            onErase: () => _edit(null),
            onPaint: (_) {},
          ),
          if (check != null)
            Semantics(
              liveRegion: true,
              child: Text(
                check
                    ? L.t(
                        'diogenUiDiogenSegmentMultiplicationScreenMultiplicationRestored',
                      )
                    : L.t(
                        'diogenUiDiogenSegmentMultiplicationScreenCheckTheSegmentsAndProducts',
                      ),
                key: ValueKey(
                  check ? 'segment-times-solved' : 'segment-times-improve',
                ),
                style: theme.textTheme.titleMedium,
              ),
            ),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      teaching: DiogenModeTeaching(
        preview: _fitSegments(_SegmentField(board: board, digits: _digits)),
        lesson: segmentMultiplicationLesson,
      ),
    );
  }

  Widget _cell(SegmentMultiplication board, ThemeData theme, int row, int col) {
    final digit = _digits[row][col];
    final active = _active == (row, col);
    final clue = board.clues[row][col];
    final matches = digit == null || board.fits(row, col, digit);
    final colors = theme.colorScheme;
    return Semantics(
      selected: active,
      label: L.f('diogenUiDiogenSegmentMultiplicationScreenRowDigit', {
        'v0': '${row + 1}',
        'v1': '${col + 1}',
      }),
      child: Material(
        color: active ? colors.primaryContainer : colors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: active ? colors.primary : colors.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: InkWell(
          key: ValueKey('segment-times-cell-$row-$col'),
          onTap: () => setState(() => _active = (row, col)),
          child: SizedBox(
            width: 38,
            height: 58,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentDigit(
                  digit != null && matches ? sevenSegments[digit] : clue,
                ),
                Text(
                  digit?.toString() ?? '·',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: matches ? colors.onSurface : colors.error,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _fitSegments(Widget field) => FittedBox(
  fit: BoxFit.scaleDown,
  child: SizedBox(width: 330, child: field),
);

NativeSpatialLesson segmentMultiplicationLesson() {
  final board = SegmentMultiplication.puzzles.first;
  return NativeSpatialLesson([
    for (final (digit, explanation) in <(int?, String)>[
      (null, L.t('diogenTeachSegmentsRead')),
      (8, L.t('diogenTeachSegmentsFill')),
    ])
      (
        explanation: explanation,
        field: (_, _) => _fitSegments(
          _SegmentField(
            board: board,
            digits: [
              for (final (row, line) in board.clues.indexed)
                [
                  for (var col = 0; col < line.length; col++)
                    if (row == 0 && col == 1) digit else null,
                ],
            ],
            active: (0, 1),
          ),
        ),
      ),
  ]);
}

class _SegmentField extends StatelessWidget {
  const _SegmentField({required this.board, required this.digits, this.active});

  final SegmentMultiplication board;
  final List<List<int?>> digits;
  final (int, int)? active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = GamePlaySurface.boardOf(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: 38.0 * board.clues.last.length + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (row, line) in board.clues.indexed) ...[
                  if (row == 2 || row == board.clues.length - 1)
                    SizedBox(
                      width: 38.0 * board.clues.last.length + 24,
                      child: const Divider(),
                    ),
                  Padding(
                    padding: EdgeInsets.only(
                      right:
                          38.0 *
                          (row >= 2 && row < board.clues.length - 1
                              ? row - 2
                              : 0),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (row == 1)
                          const SizedBox(width: 24, child: Text('×')),
                        for (var col = 0; col < line.length; col++)
                          _cell(theme, colors, row, col),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(ThemeData theme, GameColors colors, int row, int col) {
    final digit = digits[row][col];
    final active = this.active == (row, col);
    final clue = board.clues[row][col];
    final matches = digit == null || board.fits(row, col, digit);
    return Semantics(
      selected: active,
      label: L.f('diogenUiDiogenSegmentMultiplicationScreenRowDigit', {
        'v0': '${row + 1}',
        'v1': '${col + 1}',
      }),
      child: Material(
        color: active ? colors.highlight : colors.cell,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: active ? colors.selected : colors.boardLine),
          borderRadius: BorderRadius.circular(6),
        ),
        child: InkWell(
          key: ValueKey('segment-times-cell-$row-$col'),
          child: SizedBox(
            width: 38,
            height: 58,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentDigit(
                  digit != null && matches ? sevenSegments[digit] : clue,
                ),
                Text(
                  digit?.toString() ?? '·',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: matches ? colors.onCell : colors.wrongInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
