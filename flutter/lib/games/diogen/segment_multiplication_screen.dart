import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'boards.dart' show SegmentDigit;
import 'modal_course.dart';
import 'robot_calculator.dart' show sevenSegments;
import 'segment_multiplication.dart';

class SegmentMultiplicationScreen extends StatefulWidget {
  const SegmentMultiplicationScreen({super.key});

  static String get title =>
      L.t('lr_math_sprint_mult_title');

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const SegmentMultiplicationScreen()),
    );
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
  void resetCourseBoard(int index) {
    _stage = index;
    _digits = _blank();
    _active = (0, 0);
    _checked = null;
  }

  void _edit(int? digit) {
    if (!courseReady || _checked == true) return;
    final (row, col) = _active;
    if (_digits[row][col] != digit) courseEditAccepted();
    setState(() {
      _digits[row][col] = digit;
      _checked = null;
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
    return GameShell(
      title: SegmentMultiplicationScreen.title,
      levelMap: courseReady && coursePersonal,
      playLevel: courseReady && coursePersonal ? pickCourseLevel : null,
      toolbar: courseResult(context),
      pauseActions: [PauseAction(
        label: L.t('restart'), icon: Icons.refresh, onPressed: restartCourse,
      )],
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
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
          Wrap(
            spacing: 5,
            runSpacing: 4,
            children: [
              for (var digit = 0; digit <= 9; digit++)
                OutlinedButton(
                  key: ValueKey('segment-times-digit-$digit'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.all(7),
                  ),
                  onPressed: () => _edit(digit),
                  child: Text('$digit'),
                ),
              IconButton(
                tooltip: L.t(
                  'diogenUiCounterNumberGroupsScreenClearDigit',
                ),
                onPressed: () => _edit(null),
                icon: const Icon(Icons.backspace_outlined),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FilledButton(
            key: const Key('segment-times-check'),
            onPressed:
                courseReady && _checked != true &&
                    _digits.every((row) => row.every((digit) => digit != null))
                ? () async {
                    setState(() => _checked = board.solves(_digits));
                    if (_checked == true) await confirmCourseWin();
                  }
                : null,
            child: Text(L.t('check')),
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
