import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'equal_expression_strips.dart';

String _label(String ru, String en) => L.locale == 'ru' ? ru : en;
String _symbol(String token) =>
    token.replaceAll('-', '−').replaceAll('*', '×').replaceAll('/', '÷');

class EqualExpressionStripsScreen extends StatefulWidget {
  const EqualExpressionStripsScreen({super.key});

  static String get title => _label('Равные результаты', 'Equal results');

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const EqualExpressionStripsScreen()),
    );
  }

  @override
  State<EqualExpressionStripsScreen> createState() =>
      _EqualExpressionStripsScreenState();
}

class _EqualExpressionStripsScreenState
    extends State<EqualExpressionStripsScreen> {
  var _stage = 0;
  String? _operator = '+';
  int? _start;
  final _replacements = <int, String>{};
  final _bands = <List<int>>[];

  void _tap(EqualExpressionStrips board, int cell) {
    setState(() {
      if (_operator case final sign?) {
        if (sign.isEmpty) {
          _replacements.remove(cell);
        } else {
          _replacements[cell] = sign;
        }
        return;
      }
      if (_start == null) {
        _start = cell;
        return;
      }
      final strip = board.band(_start!, cell);
      _start = null;
      if (strip == null || _bands.any((band) => band.any(strip.contains))) {
        return;
      }
      _bands.add(strip);
    });
  }

  @override
  Widget build(BuildContext context) {
    final board = EqualExpressionStrips.boards[_stage];
    final result = board.commonResult(_bands, _replacements);
    final solved = _bands.length == board.maximum && result != null;
    final theme = Theme.of(context);
    return GameShell(
      title: EqualExpressionStripsScreen.title,
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final (stage, level) in EqualExpressionStrips.boards.indexed)
                ChoiceChip(
                  key: ValueKey('equal-strips-stage-$stage'),
                  label: Text('${level.size}×${level.size}'),
                  selected: stage == _stage,
                  onSelected: (selected) {
                    if (!selected) return;
                    setState(() {
                      _stage = stage;
                      _replacements.clear();
                      _bands.clear();
                      _start = null;
                    });
                  },
                ),
            ],
          ),
          Text(
            _label(
              'Замени некоторые цифры знаками. Затем выбери края непересекающихся полос. Каждая полоса должна дать тот же ответ и содержать своё выражение.',
              'Replace some digits with operators, then select both ends of non-overlapping strips. Each strip must contain a different expression with the same result.',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            children: [
              for (final sign in EqualExpressionStrips.operators)
                ChoiceChip(
                  key: ValueKey('equal-strips-symbol-$sign'),
                  label: Text(_symbol(sign)),
                  selected: _operator == sign,
                  onSelected: (_) => setState(() {
                    _operator = sign;
                    _start = null;
                  }),
                ),
              ChoiceChip(
                label: Text(_label('Цифра', 'Digit')),
                selected: _operator == '',
                onSelected: (_) => setState(() {
                  _operator = '';
                  _start = null;
                }),
              ),
              ChoiceChip(
                key: const Key('equal-strips-select'),
                label: Text(_label('Полоса', 'Strip')),
                selected: _operator == null,
                onSelected: (_) => setState(() {
                  _operator = null;
                  _start = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 390),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: GridView.count(
                  crossAxisCount: board.size,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 3,
                  mainAxisSpacing: 3,
                  children: [
                    for (var cell = 0; cell < board.digits.length; cell++)
                      _cell(cell, board, theme),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              solved
                  ? _label('Максимум полос собран', 'Maximum strips found')
                  : result != null || _bands.isEmpty
                  ? '${_label('Полосы', 'Strips')} ${_bands.length}/${board.maximum}'
                  : _label(
                      'Проверь выражения и общий ответ.',
                      'Check the expressions and their common result.',
                    ),
              key: ValueKey(
                solved ? 'equal-strips-solved' : 'equal-strips-status',
              ),
              style: theme.textTheme.titleMedium,
            ),
          ),
          if (result != null)
            Text('${_label('Общий результат', 'Common result')}: $result'),
          for (final (index, strip) in _bands.indexed)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                '${index + 1}. ${_symbol(board.expression(strip, _replacements))}',
              ),
              trailing: IconButton(
                tooltip: _label('Удалить полосу', 'Remove strip'),
                onPressed: () => setState(() => _bands.removeAt(index)),
                icon: const Icon(Icons.close),
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(int index, EqualExpressionStrips board, ThemeData theme) {
    final band = _bands.indexWhere((strip) => strip.contains(index));
    final selected = _start == index;
    final colors = theme.colorScheme;
    return OutlinedButton(
      key: ValueKey('equal-strips-cell-$index'),
      style: OutlinedButton.styleFrom(
        backgroundColor: selected || band >= 0
            ? colors.primaryContainer
            : colors.surfaceContainerLow,
        foregroundColor: selected || band >= 0
            ? colors.onPrimaryContainer
            : null,
        padding: const EdgeInsets.all(3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      onPressed: () => _tap(board, index),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _symbol(_replacements[index] ?? board.digits[index]),
              style: theme.textTheme.titleLarge,
            ),
            if (band >= 0)
              Text('${band + 1}', style: theme.textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}
