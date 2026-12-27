import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'increasing_walk.dart';

String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

class IncreasingWalkScreen extends StatefulWidget {
  const IncreasingWalkScreen({super.key});

  static String get title =>
      _label('Возрастающая последовательность', 'Increasing sequence');

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const IncreasingWalkScreen()),
    );
  }

  @override
  State<IncreasingWalkScreen> createState() => _IncreasingWalkScreenState();
}

class _IncreasingWalkScreenState extends State<IncreasingWalkScreen> {
  var _round = IncreasingWalk(2, 11);
  var _editing = true;
  var _selected = 0;
  var _rejected = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final path = _round.path;
    final numbers = _round.numbers;
    return GameShell(
      title: IncreasingWalkScreen.title,
      onBack: () => Navigator.of(context).pop(),
      allowPause: false,
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final (size, goal) in [(2, 11), (3, 32)])
                ChoiceChip(
                  key: ValueKey('walk-size-$size'),
                  label: Text('$size×$size'),
                  selected: _round.size == size,
                  onSelected: (selected) {
                    if (!selected) return;
                    setState(() {
                      _round = IncreasingWalk(size, goal);
                      _editing = true;
                      _selected = 0;
                      _rejected = false;
                    });
                  },
                ),
            ],
          ),
          Text(
            _label(
              'Впиши цифры 0–9. Затем набирай пары по пути: можно остаться в той же клетке или перейти через общую сторону. Каждое следующее двузначное число должно быть больше предыдущего.',
              'Fill the grid with digits from 0 to 9. Walk from cell to cell by staying or crossing a shared side. Every successive pair must be greater than the previous one.',
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 255),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: _round.size,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  children: [
                    for (final (cell, digit) in _round.digits.indexed)
                      _buildCell(theme, cell, digit, path),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (_editing) ...[
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (var digit = 0; digit <= 9; digit++)
                  OutlinedButton(
                    key: ValueKey('walk-digit-$digit'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.all(7),
                    ),
                    onPressed: () => setState(() {
                      _round.setDigit(_selected, digit);
                    }),
                    child: Text('$digit'),
                  ),
              ],
            ),
            FilledButton(
              key: const Key('walk-start'),
              onPressed: _round.ready
                  ? () => setState(() => _editing = false)
                  : null,
              child: Text(_label('Начать путь', 'Start the walk')),
            ),
          ] else ...[
            Text('${_label('Пар', 'Pairs')} ${numbers.length}/${_round.goal}'),
            Text(
              [
                ...numbers.map((value) => value.toString().padLeft(2, '0')),
                if (path.length.isOdd) '${_round.digits[path.last]}_',
              ].join('  '),
              style: theme.textTheme.titleMedium,
            ),
            Wrap(
              spacing: 6,
              children: [
                TextButton(
                  onPressed: path.isEmpty
                      ? null
                      : () => setState(() {
                          _round.undo();
                          _rejected = false;
                        }),
                  child: Text(_label('Отменить ход', 'Undo step')),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _round.clearPath();
                    _rejected = false;
                    _editing = true;
                  }),
                  child: Text(_label('Править цифры', 'Edit digits')),
                ),
              ],
            ),
            if (_round.solved || _rejected)
              Semantics(
                liveRegion: true,
                child: Text(
                  _round.solved
                      ? _label(
                          'Максимальная длина достигнута',
                          'Maximum length reached',
                        )
                      : _label(
                          'Нужна соседняя клетка и строго возрастающая пара.',
                          'Use a neighbor and keep the pairs strictly increasing.',
                        ),
                  key: ValueKey(
                    _round.solved ? 'walk-solved' : 'walk-rejected',
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildCell(ThemeData theme, int cell, int? digit, List<int> path) {
    final selected = _editing
        ? cell == _selected
        : path.isNotEmpty && path.last == cell;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        key: ValueKey('walk-cell-$cell'),
        style: OutlinedButton.styleFrom(
          backgroundColor: selected
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerLow,
          foregroundColor: selected
              ? theme.colorScheme.onPrimaryContainer
              : null,
          side: BorderSide(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: () => setState(() {
          if (_editing) {
            _selected = cell;
          } else {
            _rejected = !_round.step(cell);
          }
        }),
        child: Text(
          digit?.toString() ?? '·',
          style: theme.textTheme.titleLarge,
        ),
      ),
    );
  }
}
