import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'arithmetic_grid.dart';

class ArithmeticGridScreen extends StatefulWidget {
  const ArithmeticGridScreen({super.key});

  static String get title =>
      L.locale == 'ru' ? 'Арифметическая сетка' : 'Arithmetic grid';

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ArithmeticGridScreen()),
    );
  }

  @override
  State<ArithmeticGridScreen> createState() => _ArithmeticGridScreenState();
}

class _ArithmeticGridScreenState extends State<ArithmeticGridScreen> {
  var _index = 0;
  late var _board = ArithmeticGrid.board(_index);
  int? _selected;

  String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

  void _reset() {
    _board = ArithmeticGrid.board(_index);
    _selected = null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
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
        label: _label(
          'Строка ${row + 1}, столбец ${column + 1}',
          'Row ${row + 1}, column ${column + 1}',
        ),
        selected: current,
        readOnly: fixed,
        child: Material(
          color: fixed
              ? colors.surfaceContainerHighest
              : connected
              ? colors.primaryContainer
              : colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: current ? colors.primary : colors.outlineVariant,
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
                  fontWeight: fixed ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return GameShell(
      title: ArithmeticGridScreen.title,
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${_label('Задача', 'Puzzle')} ${_index + 1}/${ArithmeticGrid.boardCount}',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            _label(
              'Заполни клетки цифрами от 1 до 9. В каждой строке и в каждом столбце должно получиться равенство. Умножение и деление выполняются раньше сложения и вычитания.',
              'Fill the cells with digits 1–9. Every row and column must be a true equation. Multiply and divide before adding or subtracting.',
            ),
          ),
          const SizedBox(height: 12),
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
            '${_label('Строки', 'Rows')} ${_board.score(vertical: false)}/$size'
            '   ·   ${_label('Столбцы', 'Columns')} ${_board.score(vertical: true)}/$size',
          ),
          const SizedBox(height: 8),
          if (!solved)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              children: [
                for (var value = 1; value <= 9; value++)
                  OutlinedButton(
                    key: ValueKey('arithmetic-grid-digit-$value'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.all(6),
                    ),
                    onPressed: selected == null
                        ? null
                        : () => setState(() => _board.put(selected, value)),
                    child: Text('$value'),
                  ),
                IconButton(
                  tooltip: _label('Стереть цифру', 'Erase digit'),
                  onPressed: selected == null
                      ? null
                      : () => setState(() => _board.put(selected, null)),
                  icon: const Icon(Icons.backspace_outlined),
                ),
              ],
            ),
          if (solved)
            Text(
              _label('Все равенства верны', 'All equations are correct'),
              key: const Key('arithmetic-grid-solved'),
              style: textTheme.titleMedium,
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => setState(_reset),
                child: Text(L.t('restart')),
              ),
              if (solved)
                FilledButton(
                  onPressed: () => setState(() {
                    _index = (_index + 1) % ArithmeticGrid.boardCount;
                    _reset();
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
