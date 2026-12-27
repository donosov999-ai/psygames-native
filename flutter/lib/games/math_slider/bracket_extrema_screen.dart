import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'bracket_extrema.dart';

class BracketExtremaScreen extends StatefulWidget {
  const BracketExtremaScreen({super.key});

  static String get title =>
      L.locale == 'ru' ? 'Минимум и максимум' : 'Minimum and maximum';

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const BracketExtremaScreen()),
    );
  }

  @override
  State<BracketExtremaScreen> createState() => _BracketExtremaScreenState();
}

class _BracketExtremaScreenState extends State<BracketExtremaScreen> {
  var _index = 0;
  var _goal = BracketGoal.minimum;
  var _invalid = false;
  late var _rounds = _newBoard();

  Map<BracketGoal, BracketRound> _newBoard() => {
    for (final goal in BracketGoal.values)
      goal: BracketRound(BracketPuzzle.boards[_index], goal),
  };

  String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final round = _rounds[_goal]!;
    final result = round.result;
    final complete = _rounds.values.every((round) => round.solved);

    return GameShell(
      title: BracketExtremaScreen.title,
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${_label('Задача', 'Puzzle')} ${_index + 1}/${BracketPuzzle.boards.length}',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final goal in BracketGoal.values)
                ChoiceChip(
                  key: ValueKey('extrema-${goal.name}'),
                  label: Text(
                    goal == BracketGoal.minimum
                        ? _label('Минимум', 'Minimum')
                        : _label('Максимум', 'Maximum'),
                  ),
                  avatar: _rounds[goal]!.solved ? const Icon(Icons.done) : null,
                  selected: _goal == goal,
                  onSelected: (_) => setState(() {
                    _goal = goal;
                    _invalid = false;
                  }),
                ),
            ],
          ),
          Text(
            _goal == BracketGoal.minimum
                ? _label(
                    'Ставь скобки так, чтобы модуль ответа был наименьшим.',
                    'Group with brackets to make the absolute result as small as possible.',
                  )
                : _label(
                    'Ставь скобки так, чтобы модуль ответа был наибольшим.',
                    'Group with brackets to make the absolute result as large as possible.',
                  ),
          ),
          const SizedBox(height: 20),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                round.expression,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (result == null) ...[
            Text(
              _label(
                'Что вычислить сначала?',
                'What should be evaluated next?',
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (var index = 0; index < round.moves; index++)
                  OutlinedButton(
                    key: ValueKey('extrema-group-$index'),
                    onPressed: () => setState(() {
                      _invalid =
                          round.group(index) == BracketMove.divisionByZero;
                    }),
                    child: Text(
                      round.choice(index),
                      textDirection: TextDirection.ltr,
                    ),
                  ),
              ],
            ),
          ],
          if (_invalid)
            Text(
              _label(
                'На ноль делить нельзя.',
                'Division by zero is undefined.',
              ),
              style: TextStyle(color: colors.error),
              semanticsLabel: _label(
                'На ноль делить нельзя.',
                'Division by zero is undefined.',
              ),
            ),
          if (result != null)
            Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '= $result    |$result| = ${result.absolute}',
                    textDirection: TextDirection.ltr,
                    style: textTheme.titleLarge,
                  ),
                  Text(
                    round.solved
                        ? _label('Цель достигнута', 'Goal reached')
                        : _label(
                            'Есть более подходящая расстановка скобок.',
                            'Another grouping gives a better result.',
                          ),
                    key: ValueKey(
                      round.solved ? 'extrema-solved' : 'extrema-retry',
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: round.canUndo
                    ? () => setState(() {
                        round.undo();
                        _invalid = false;
                      })
                    : null,
                child: Text(_label('Отменить ход', 'Undo move')),
              ),
              TextButton(
                onPressed: round.canUndo
                    ? () => setState(() {
                        round.reset();
                        _invalid = false;
                      })
                    : null,
                child: Text(L.t('restart')),
              ),
              if (complete)
                FilledButton(
                  onPressed: () => setState(() {
                    _index = (_index + 1) % BracketPuzzle.boards.length;
                    _goal = BracketGoal.minimum;
                    _invalid = false;
                    _rounds = _newBoard();
                  }),
                  child: Text(_label('Следующая задача', 'Next puzzle')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
