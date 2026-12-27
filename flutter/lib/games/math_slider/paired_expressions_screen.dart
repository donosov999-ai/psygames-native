import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'paired_expressions.dart';

class PairedExpressionsScreen extends StatefulWidget {
  const PairedExpressionsScreen({super.key});

  static String get title =>
      L.locale == 'ru' ? 'Число из π и e' : 'Number from π and e';

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const PairedExpressionsScreen()),
    );
  }

  @override
  State<PairedExpressionsScreen> createState() =>
      _PairedExpressionsScreenState();
}

class _PairedExpressionsScreenState extends State<PairedExpressionsScreen> {
  var _stage = 0;
  var _pattern = '';
  PairedResult? _result;

  String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

  String _pretty(String expression) =>
      expression.replaceAll('-', '−').replaceAll('*', '×').replaceAll('/', '÷');

  @override
  Widget build(BuildContext context) {
    final stage = PairedExpressions.stages[_stage];
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final checked = _result;
    final values = checked == null ? null : stage.evaluate(_pattern);
    final usedDigits = '?'.allMatches(_pattern).length;
    final moreDigits = usedDigits < PairedExpressions.pi.length;
    final complete = checked == PairedResult.solved;

    void change(String pattern) {
      setState(() {
        _pattern = pattern;
        _result = null;
      });
    }

    return GameShell(
      title: PairedExpressionsScreen.title,
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final (index, choice) in PairedExpressions.stages.indexed)
                ChoiceChip(
                  key: ValueKey('paired-stage-${choice.target}'),
                  label: Text('${choice.target}'),
                  selected: _stage == index,
                  onSelected: (_) => setState(() {
                    _stage = index;
                    _pattern = '';
                    _result = null;
                  }),
                ),
            ],
          ),
          Text(
            _label(
              'Собери один шаблон для цифр после запятой у π и e. Цифры идут по порядку. Обе строки должны дать ${stage.target}.',
              'Build one pattern using the decimal digits of π and e in order. Both lines must equal ${stage.target}.',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${_label('Символы', 'Symbols')}: ${_pattern.length}/${stage.budget}',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (name, digits, answer) in [
                      ('π', PairedExpressions.pi, values?.pi),
                      ('e', PairedExpressions.e, values?.e),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          '$name   ${_pattern.isEmpty ? '·' : _pretty(PairedExpressions.spell(_pattern, digits))}'
                          '${answer == null ? '' : ' = $answer'}',
                          style: textTheme.titleLarge,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 7,
            runSpacing: 4,
            children: [
              FilledButton.tonal(
                key: const Key('paired-next-digit'),
                onPressed: moreDigits && _pattern.length < 96
                    ? () => change('$_pattern?')
                    : null,
                child: Text(
                  moreDigits
                      ? '${_label('Цифра', 'Digit')} ${PairedExpressions.pi[usedDigits]} / ${PairedExpressions.e[usedDigits]}'
                      : _label('Цифры закончились', 'No more digits'),
                ),
              ),
              for (final token in ['+', '-', '*', '/', '(', ')'])
                OutlinedButton(
                  key: ValueKey('paired-symbol-$token'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.all(8),
                  ),
                  onPressed: _pattern.length < 96
                      ? () => change('$_pattern$token')
                      : null,
                  child: Text(_pretty(token)),
                ),
              IconButton(
                tooltip: _label(
                  'Удалить последний символ',
                  'Delete last symbol',
                ),
                onPressed: _pattern.isEmpty
                    ? null
                    : () => change(_pattern.substring(0, _pattern.length - 1)),
                icon: const Icon(Icons.backspace_outlined),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                key: const Key('paired-check'),
                onPressed: _pattern.isEmpty
                    ? null
                    : () => setState(() => _result = stage.result(_pattern)),
                child: Text(_label('Проверить', 'Check')),
              ),
              TextButton(
                onPressed: _pattern.isEmpty ? null : () => change(''),
                child: Text(L.t('clear')),
              ),
            ],
          ),
          if (checked != null)
            Semantics(
              liveRegion: true,
              child: Text(switch (checked) {
                PairedResult.invalid => _label(
                  'Проверь скобки, числа и операции.',
                  'Check the brackets, numbers and operations.',
                ),
                PairedResult.different => _label(
                  'Обе строки должны дать ${stage.target}.',
                  'Both lines must equal ${stage.target}.',
                ),
                PairedResult.overBudget => _label(
                  'Результат верный. Найди более короткую запись.',
                  'Both results match. Find a shorter expression.',
                ),
                PairedResult.solved => _label(
                  'Обе строки верны',
                  'Both lines are correct',
                ),
              }, key: ValueKey('paired-${checked.name}')),
            ),
          if (complete && _stage + 1 < PairedExpressions.stages.length)
            TextButton(
              onPressed: () => setState(() {
                _stage++;
                _pattern = '';
                _result = null;
              }),
              child: Text(_label('Следующая цель', 'Next target')),
            ),
        ],
      ),
    );
  }
}
