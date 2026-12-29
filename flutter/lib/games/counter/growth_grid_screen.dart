import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../sudoku/keypad.dart';
import '../diogen/modal_course.dart';
import 'growth_grid.dart';
import '../diogen/modal_routes.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class GrowthGridScreen extends StatefulWidget {
  const GrowthGridScreen({super.key});

  static String get title => L.t('diogenUiCounterGrowthGridScreenGrowth');

  static void open(BuildContext context) {
    openDiogenMode(context, 'growth_grid');
  }

  @override
  State<GrowthGridScreen> createState() => _GrowthGridScreenState();
}

class _GrowthGridScreenState extends State<GrowthGridScreen>
    with DiogenModalCourse<GrowthGridScreen> {
  @override
  String get courseId => 'growth_grid';

  @override
  int get courseLevelCount => GrowthGrid.stages.length;

  @override
  bool get courseBoardSolved => GrowthGrid.stages[_stage].solves([
    for (final (i, draft) in _drafts.indexed)
      GrowthGrid.stages[_stage].givens[i] ?? int.tryParse(draft),
  ]);

  @override
  void resetCourseBoard(int index) {
    _selectStage(index);
  }

  var _stage = 0;
  var _selected = 1;
  int? _typingCell;
  final _drafts = List.filled(16, '');

  void _selectStage(int index) {
    _stage = index;
    _typingCell = null;
    _drafts.fillRange(0, _drafts.length, '');
    _selected = _drafts.asMap().keys.firstWhere(
      (cell) => !GrowthGrid.stages[index].givens.containsKey(cell),
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = GrowthGrid.stages[_stage];
    final theme = Theme.of(context);
    final values = [
      for (final (index, draft) in _drafts.indexed)
        board.givens[index] ?? int.tryParse(draft),
    ];
    final complete = values.every((value) => value != null);
    final solved = complete && board.solves(values);
    final active = _drafts[_selected];
    final game = GameShell(
      title: GrowthGridScreen.title,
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
          Text(L.t('diogenUiCounterGrowthGridScreenEachRowAndColumnMust')),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [
                Row(
                  children: [
                    for (final total in board.columnTotals)
                      _clue('$total', theme),
                    _clue('', theme),
                  ],
                ),
                for (var row = 0; row < GrowthGrid.size; row++)
                  Row(
                    children: [
                      for (var column = 0; column < GrowthGrid.size; column++)
                        _cell(row * GrowthGrid.size + column, board, theme),
                      _clue('${board.rowTotals[row]}', theme),
                    ],
                  ),
                Text(
                  '↘ ${board.diagonalTotals[0]}      ↙ ${board.diagonalTotals[1]}',
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SudokuKeys(
            values: sudokuDecimalDigits,
            digitKey: sudokuDigitKeys('growth'),
            enabled: !solved,
            onDigit: (d) {
              final prefix = _typingCell == _selected ? active : '';
              if (prefix.length < 4 && (prefix.isNotEmpty || d != 0)) {
                editCourseBoard(() {
                  final next = '$prefix$d';
                  _drafts[_selected] = next;
                  _typingCell = next.length == 4 ? null : _selected;
                });
              }
            },
            onErase: () {
              if (active.isNotEmpty) {
                editCourseBoard(() {
                  _drafts[_selected] = _typingCell == _selected
                      ? active.substring(0, active.length - 1)
                      : '';
                });
              }
            },
            onPaint: (_) {},
          ),
          if (complete)
            Semantics(
              liveRegion: true,
              child: Text(
                solved
                    ? L.t('diogenUiCounterGrowthGridScreenAllLinesMatch')
                    : L.t(
                        'diogenUiCounterGrowthGridScreenCheckTheDigitsAndLine',
                      ),
                key: ValueKey(solved ? 'growth-solved' : 'growth-improve'),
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
        preview: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 320,
            child: _GrowthField(board: board, drafts: List.of(_drafts)),
          ),
        ),
        lesson: growthGridLesson,
      ),
    );
  }

  Widget _clue(String value, ThemeData theme) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(value, style: theme.textTheme.labelLarge),
      ),
    ),
  );

  Widget _cell(int index, GrowthGrid board, ThemeData theme) {
    final given = board.givens[index];
    final draft = _drafts[index];
    final selected = index == _selected;
    final number = int.tryParse(draft);
    final invalid = number != null && !GrowthGrid.validNumber(number);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Semantics(
          selected: selected,
          child: OutlinedButton(
            key: ValueKey('growth-cell-$index'),
            onPressed: given == null
                ? () => setState(() {
                    _selected = index;
                    _typingCell = null;
                  })
                : null,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.all(3),
              minimumSize: const Size(0, 46),
              backgroundColor: selected
                  ? theme.colorScheme.primaryContainer
                  : null,
              foregroundColor: invalid ? theme.colorScheme.error : null,
              side: BorderSide(
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outlineVariant,
                width: selected ? 2 : 1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(given?.toString() ?? (draft.isEmpty ? '·' : draft)),
            ),
          ),
        ),
      ),
    );
  }
}

NativeSpatialLesson growthGridLesson() {
  final board = GrowthGrid.stages.first;
  return NativeSpatialLesson([
    for (final (value, explanation) in [
      ('46', L.t('diogenTeachGrowthPrefix')),
      ('460', L.t('diogenTeachGrowthZero')),
    ])
      (
        explanation: explanation,
        field: (_, side) => FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: side.clamp(280.0, 375.0),
            child: _GrowthField(
              board: board,
              drafts: List.generate(
                16,
                (index) => switch (index) {
                  1 => '15',
                  2 => value,
                  _ => '',
                },
              ),
              selected: 2,
            ),
          ),
        ),
      ),
  ]);
}

class _GrowthField extends StatelessWidget {
  const _GrowthField({
    required this.board,
    required this.drafts,
    this.selected,
  });

  final GrowthGrid board;
  final List<String> drafts;
  final int? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = GamePlaySurface.boardOf(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              for (final total in board.columnTotals) _clue('$total', theme),
              _clue('', theme),
            ],
          ),
          for (var row = 0; row < GrowthGrid.size; row++)
            Row(
              children: [
                for (var column = 0; column < GrowthGrid.size; column++)
                  _cell(row * GrowthGrid.size + column, colors),
                _clue('${board.rowTotals[row]}', theme),
              ],
            ),
          Text(
            '↘ ${board.diagonalTotals[0]}      ↙ ${board.diagonalTotals[1]}',
            style: theme.textTheme.titleMedium,
          ),
        ],
      ),
    );
  }

  Widget _clue(String value, ThemeData theme) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(value, style: theme.textTheme.labelLarge),
      ),
    ),
  );

  Widget _cell(int index, GameColors colors) {
    final given = board.givens[index];
    final draft = drafts[index];
    final selected = index == this.selected;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Semantics(
          selected: selected,
          child: Container(
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? colors.highlight : null,
              border: Border.all(
                color: selected ? colors.selected : colors.boardLine,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.all(3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(given?.toString() ?? (draft.isEmpty ? '·' : draft)),
            ),
          ),
        ),
      ),
    );
  }
}
