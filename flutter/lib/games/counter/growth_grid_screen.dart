import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../diogen/modal_course.dart';
import 'growth_grid.dart';

class GrowthGridScreen extends StatefulWidget {
  const GrowthGridScreen({super.key});

  static String get title => L.t('diogenUiCounterGrowthGridScreenGrowth');

  static void open(BuildContext context) {
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const GrowthGridScreen()));
  }

  @override
  State<GrowthGridScreen> createState() => _GrowthGridScreenState();
}

class _GrowthGridScreenState extends State<GrowthGridScreen> with DiogenModalCourse<GrowthGridScreen> {
  @override
  String get courseId => 'growth_grid';

  @override
  int get courseLevelCount => GrowthGrid.stages.length;

  @override
  bool get courseBoardSolved => GrowthGrid.stages[_stage].solves([for (final (i, draft) in _drafts.indexed) GrowthGrid.stages[_stage].givens[i] ?? int.tryParse(draft)]);

  @override
  void resetCourseBoard(int index) {
    _selectStage(index);
  }

  var _stage = 0;
  var _selected = 1;
  final _drafts = List.filled(16, '');

  void _selectStage(int index) {
      _stage = index;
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
    return GameShell(
      title: GrowthGridScreen.title,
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
          Wrap(
            spacing: 5,
            runSpacing: 4,
            children: [
              for (final digit in '0123456789'.split(''))
                OutlinedButton(
                  key: ValueKey('growth-digit-$digit'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.all(7),
                  ),
                  onPressed:
                      active.length == 4 || (active.isEmpty && digit == '0')
                      ? null
                      : () => editCourseBoard(
                          () => _drafts[_selected] = '$active$digit',
                        ),
                  child: Text(digit),
                ),
              IconButton(
                tooltip: L.t('diogenUiCounterGrowthGridScreenDeleteLastSymbol'),
                onPressed: active.isEmpty
                    ? null
                    : () => editCourseBoard(() {
                        _drafts[_selected] = active.substring(
                          0,
                          active.length - 1,
                        );
                      }),
                icon: const Icon(Icons.backspace_outlined),
              ),
            ],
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
                ? () => setState(() => _selected = index)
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
