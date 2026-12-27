import 'package:flutter/material.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import 'model.dart';

class DominoBalanceScreen extends StatefulWidget {
  const DominoBalanceScreen({super.key});

  static String get title =>
      L.locale == 'ru' ? 'Уравновешивание домино' : 'Domino balance';

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const DominoBalanceScreen()),
    );
  }

  @override
  State<DominoBalanceScreen> createState() => _DominoBalanceScreenState();
}

class _DominoBalanceScreenState extends State<DominoBalanceScreen> {
  var _board = DominoBalance();
  var _transpose = false;
  int? _selected;
  var _vertical = false;
  var _reverse = false;
  var _outside = false;

  void _tap(int cell) {
    if (_board.solved) return;
    if (_selected == null) {
      final index = _board.moved ?? _board.owners[cell];
      if (index == null) return;
      final domino = _board.original(index);
      setState(() {
        _selected = index;
        _vertical = domino.end - domino.start == DominoBalance.side;
        _reverse = false;
        _outside = false;
      });
      return;
    }
    setState(() {
      _outside = !_board.relocate(
        _selected!,
        cell,
        vertical: _vertical,
        reverse: _reverse,
      );
      if (!_outside) _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ru = L.locale == 'ru';
    final totals = _board.lineTotals;
    final owners = _board.owners;
    final values = _board.visible;
    final colors = Theme.of(context).colorScheme;
    const side = DominoBalance.side;
    return GameShell(
      title: DominoBalanceScreen.title,
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            ru
                ? 'Перенеси одну костяшку, чтобы суммы видимых точек совпали во всех строках и столбцах. Костяшки могут накладываться.'
                : 'Move one domino so all rows and columns show the same number of pips. Dominoes may overlap.',
          ),
          Text(
            _selected == null
                ? (ru ? 'Выбери костяшку' : 'Select a domino')
                : (ru
                      ? 'Выбери левую или верхнюю клетку'
                      : 'Select the left or top cell'),
          ),
          if (_outside)
            Text(
              ru
                  ? 'Костяшка выходит за поле'
                  : 'The domino extends past the board',
            ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Table(
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    for (var row = 0; row < side; row++)
                      TableRow(
                        children: [
                          for (var column = 0; column < side; column++)
                            Builder(
                              builder: (context) {
                                final cell = row * side + column;
                                final id = owners[cell];
                                final selected = id != null && id == _selected;
                                final continuesRight =
                                    id != null &&
                                    column < side - 1 &&
                                    owners[cell + 1] == id;
                                final continuesDown =
                                    id != null &&
                                    row < side - 1 &&
                                    owners[cell + side] == id;
                                return Material(
                                  color: selected
                                      ? colors.primaryContainer
                                      : id != null && id == _board.moved
                                      ? colors.tertiaryContainer
                                      : colors.surfaceContainerHighest,
                                  child: InkWell(
                                    onTap: () => _tap(cell),
                                    child: Container(
                                      height: 48,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        border: Border(
                                          right: BorderSide(
                                            color: continuesRight
                                                ? Colors.transparent
                                                : colors.outline,
                                          ),
                                          bottom: BorderSide(
                                            color: continuesDown
                                                ? Colors.transparent
                                                : colors.outline,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        values[cell]?.toString() ?? '·',
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          Center(child: Text('${totals[row]}')),
                        ],
                      ),
                    TableRow(
                      children: [
                        for (var column = 0; column < side; column++)
                          Center(child: Text('${totals[side + column]}')),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: _selected == null
                    ? null
                    : () => setState(() => _vertical = !_vertical),
                child: Text(
                  _vertical
                      ? (ru ? 'Вертикально' : 'Vertical')
                      : (ru ? 'Горизонтально' : 'Horizontal'),
                ),
              ),
              OutlinedButton(
                onPressed: _selected == null
                    ? null
                    : () => setState(() => _reverse = !_reverse),
                child: Text(ru ? 'Поменять концы' : 'Swap ends'),
              ),
              OutlinedButton(
                onPressed: () => setState(() {
                  _selected = null;
                  _outside = false;
                  _board.reset();
                }),
                child: Text(L.t('restart')),
              ),
            ],
          ),
          if (_board.solved) ...[
            Text(ru ? 'Все суммы равны' : 'All totals are equal'),
            FilledButton(
              onPressed: () => setState(() {
                _transpose = !_transpose;
                _board = DominoBalance(transpose: _transpose);
              }),
              child: Text(ru ? 'Следующая доска' : 'Next board'),
            ),
          ],
        ],
      ),
    );
  }
}
