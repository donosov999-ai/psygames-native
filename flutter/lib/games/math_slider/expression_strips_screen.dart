import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'expression_strips.dart';

class ExpressionStripsScreen extends StatefulWidget {
  const ExpressionStripsScreen({super.key});

  static String get title =>
      L.locale == 'ru' ? 'Числовые выражения' : 'Arithmetic strips';

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ExpressionStripsScreen()),
    );
  }

  @override
  State<ExpressionStripsScreen> createState() => _ExpressionStripsScreenState();
}

class _ExpressionStripsScreenState extends State<ExpressionStripsScreen> {
  final _random = Random();
  late var _deal = ExpressionStrips(_random);
  var _challenge = false;

  void _switchStage(bool challenge) {
    _challenge = challenge;
    _deal = challenge
        ? ExpressionStrips.challenge()
        : ExpressionStrips(_random);
  }

  @override
  Widget build(BuildContext context) {
    final russian = L.locale == 'ru';
    final colors = Theme.of(context).colorScheme;
    return GameShell(
      title: ExpressionStripsScreen.title,
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(russian ? 'Тренировка' : 'Practice'),
                selected: !_challenge,
                onSelected: (_) => setState(() => _switchStage(false)),
              ),
              ChoiceChip(
                key: const Key('strips-maximum'),
                label: Text(russian ? 'На максимум' : 'Maximum'),
                selected: _challenge,
                onSelected: (_) => setState(() => _switchStage(true)),
              ),
            ],
          ),
          Text(
            _challenge
                ? (russian
                      ? 'Сдвигай столбцы вверх или вниз. Сделай верными как можно больше строк.'
                      : 'Shift columns up or down to make as many rows correct as possible.')
                : russian
                ? 'Сдвигай столбцы вверх или вниз. Добейся верного равенства в каждой строке.'
                : 'Shift columns up or down to make every row a true equation.',
          ),
          const SizedBox(height: 12),
          Text(
            '${_deal.score}/${_deal.target}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: List.generate(ExpressionStrips.columns, (column) {
                Widget button(int step) {
                  final up = step > 0;
                  final direction = russian
                      ? (up ? 'Вверх' : 'Вниз')
                      : (up ? 'Up' : 'Down');
                  return IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: '$direction · ${column + 1}',
                    onPressed: _deal.solved || !_deal.canShift(column)
                        ? null
                        : () => setState(() => _deal.shift(column, step)),
                    icon: Icon(
                      up ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    ),
                  );
                }

                return Expanded(
                  child: Column(
                    children: [
                      button(1),
                      for (var row = 0; row < _deal.rows; row++)
                        Container(
                          height: 44,
                          margin: const EdgeInsets.all(1),
                          alignment: Alignment.center,
                          color: _deal.correct(row)
                              ? colors.primaryContainer
                              : colors.surfaceContainerHighest,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(_deal.symbol(row, column)),
                          ),
                        ),
                      button(-1),
                    ],
                  ),
                );
              }),
            ),
          ),
          if (_deal.solved)
            Text(
              _challenge
                  ? (russian ? 'Максимум достигнут' : 'Maximum reached')
                  : (russian
                        ? 'Все равенства верны'
                        : 'All equations are correct'),
            ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => setState(() => _switchStage(_challenge)),
            child: Text(
              _challenge
                  ? L.t('restart')
                  : (russian ? 'Новая задача' : 'New puzzle'),
            ),
          ),
        ],
      ),
    );
  }
}
