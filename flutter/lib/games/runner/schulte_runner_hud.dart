import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import 'schulte_runner.dart';

class SchulteRunnerHud extends StatelessWidget {
  const SchulteRunnerHud({
    super.key,
    required this.run,
    required this.ink,
    required this.onRow,
  });

  final SchulteRunner run;
  final Color ink;
  final ValueChanged<int> onRow;

  @override
  Widget build(BuildContext context) {
    final cells = run.cells;
    final side = run.size;
    Widget gridCell(String value, {bool active = false}) => Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      margin: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        color: active ? const Color(0xff28677a) : const Color(0xff385361),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        value,
        style: TextStyle(color: ink, fontWeight: FontWeight.w700),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${L.t('runnerSchulteFind')}: ${run.target ?? '—'} · ${L.t('errors')}: ${run.errors}',
          key: const Key('runner-schulte-target'),
          style: TextStyle(color: ink, fontWeight: FontWeight.w700),
        ),
        // Первый шаг — ряд. Без этой строки большие кнопки внизу казались зависшими (отчёт b1262c1f).
        Text(
          L.t('runnerNativeChooseRow'),
          key: const Key('runner-schulte-hint'),
          textAlign: TextAlign.center,
          style: TextStyle(color: ink, fontSize: 13),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            key: const Key('runner-schulte-table'),
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(width: 52),
                  for (final letter in SchulteRunner.columns) gridCell(letter),
                ],
              ),
              for (var row = 0; row < side; row++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 52,
                      height: 34,
                      child: TextButton(
                        key: ValueKey('runner-schulte-row-$row'),
                        onPressed: run.canSelect ? () => onRow(row) : null,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: ink,
                          backgroundColor: run.row == row
                              ? const Color(0xff28677a)
                              : null,
                        ),
                        child: Text('${row + 1}'),
                      ),
                    ),
                    for (var column = 0; column < side; column++)
                      // Нажатие на само число выбирает его ряд: искать маленький номер слева не нужно.
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: run.canSelect ? () => onRow(row) : null,
                        child: gridCell(
                          '${cells[row * side + column]}',
                          active: run.row == row,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
