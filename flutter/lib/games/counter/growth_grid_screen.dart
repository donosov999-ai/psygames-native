import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'growth_grid.dart';

String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

class GrowthGridScreen extends StatefulWidget {
  const GrowthGridScreen({super.key});

  static String get title => _label('Рост', 'Growth');

  static void open(BuildContext context) {
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const GrowthGridScreen()));
  }

  @override
  State<GrowthGridScreen> createState() => _GrowthGridScreenState();
}

class _GrowthGridScreenState extends State<GrowthGridScreen> {
  var _stage = 0;
  var _selected = 1;
  final _drafts = List.filled(16, '');

  void _selectStage(int index) {
    setState(() {
      _stage = index;
      _drafts.fillRange(0, _drafts.length, '');
      _selected = _drafts.asMap().keys.firstWhere(
        (cell) => !GrowthGrid.stages[index].givens.containsKey(cell),
      );
    });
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
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 7,
            children: [
              for (var index = 0; index < GrowthGrid.stages.length; index++)
                ChoiceChip(
                  key: ValueKey('growth-stage-$index'),
                  label: Text('${_label('Поле', 'Board')} ${index + 1}'),
                  selected: index == _stage,
                  onSelected: (selected) {
                    if (selected) _selectStage(index);
                  },
                ),
            ],
          ),
          Text(
            _label(
              'В каждой строке и колонке нужны числа длиной 1, 2, 3 и 4 цифры. Используй 0–9 по одному разу в каждой линии. Цифры в числе возрастают, ноль записывается последним. Собери все указанные суммы.',
              'Each row and column must have one number of each length from 1–4 digits and use 0–9 once. Digits within each number increase, with zero always last. Match all displayed sums.',
            ),
          ),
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
                      : () => setState(
                          () => _drafts[_selected] = '$active$digit',
                        ),
                  child: Text(digit),
                ),
              IconButton(
                tooltip: _label(
                  'Удалить последний символ',
                  'Delete last symbol',
                ),
                onPressed: active.isEmpty
                    ? null
                    : () => setState(() {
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
                    ? _label('Все линии сошлись', 'All lines match')
                    : _label(
                        'Проверь цифры и суммы линий',
                        'Check the digits and line totals',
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
