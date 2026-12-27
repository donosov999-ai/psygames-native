import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'exact_arithmetic.dart';
import 'expression_challenges.dart';

class ExpressionChallengesScreen extends StatefulWidget {
  const ExpressionChallengesScreen({super.key, required this.challenge});

  final ExpressionChallenge challenge;

  static String title(ExpressionChallenge kind) => switch (kind) {
    ExpressionChallenge.pi => _label('Число π', 'Number π'),
    ExpressionChallenge.consecutivePrimes => _label(
      'Простое число 2005',
      '2005 from primes',
    ),
  };

  static void open(BuildContext context, ExpressionChallenge challenge) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ExpressionChallengesScreen(challenge: challenge),
      ),
    );
  }

  @override
  State<ExpressionChallengesScreen> createState() =>
      _ExpressionChallengesScreenState();
}

String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

String _pretty(String text) =>
    text.replaceAll('-', '−').replaceAll('*', '×').replaceAll('/', '÷');

class _ExpressionChallengesScreenState
    extends State<ExpressionChallengesScreen> {
  var _expression = '';
  ExpressionCheck? _result;

  void _edit(String value) {
    setState(() {
      _expression = value;
      _result = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPi = widget.challenge == ExpressionChallenge.pi;
    final theme = Theme.of(context);
    final result = _result;
    final value = result?.value;

    Widget key(String token) => OutlinedButton(
      key: ValueKey('challenge-token-$token'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.all(7),
      ),
      onPressed: _expression.length >= ExpressionChallenges.maxLength
          ? null
          : () => _edit('$_expression$token'),
      child: Text(_pretty(token)),
    );

    return GameShell(
      title: ExpressionChallengesScreen.title(widget.challenge),
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            isPi
                ? _label(
                    'Приблизься к π. Используй цифры 0–9 и знаки +, −, ×, ÷ по одному разу. Скобок может быть сколько угодно.',
                    'Approximate π. Use every digit from 0 to 9 and every operator +, −, ×, ÷ once. Add any parentheses.',
                  )
                : _label(
                    'Получи 2005 из последовательных простых чисел по возрастанию. Разница между крайними числами должна быть как можно меньше. Доступны числа до 999 999.',
                    'Make 2005 using consecutive primes in increasing order. Make the spread between the first and last as small as possible. Primes up to 999,999 are available.',
                  ),
          ),
          const SizedBox(height: 12),
          Text(
            isPi ? 'π ≈ 3.141592653589793' : _label('Цель 2005', 'Target 2005'),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _expression.isEmpty ? '…' : _pretty(_expression),
                key: const Key('challenge-expression'),
                style: theme.textTheme.titleLarge,
              ),
            ),
          ),
          if (isPi)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${_label('Остались', 'Unused')}: ${_unusedTokens()}',
                key: const Key('challenge-unused'),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              '7',
              '8',
              '9',
              '4',
              '5',
              '6',
              '1',
              '2',
              '3',
              '0',
            ].map(key).toList(),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final token in ['+', '-', '*', '/', '(', ')']) key(token),
              IconButton(
                tooltip: _label(
                  'Удалить последний символ',
                  'Delete last symbol',
                ),
                onPressed: _expression.isEmpty
                    ? null
                    : () => _edit(
                        _expression.substring(0, _expression.length - 1),
                      ),
                icon: const Icon(Icons.backspace_outlined),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                key: const Key('challenge-check'),
                onPressed: _expression.isEmpty
                    ? null
                    : () => setState(() {
                        _result = ExpressionChallenges.check(
                          widget.challenge,
                          _expression,
                        );
                      }),
                child: Text(_label('Проверить', 'Check')),
              ),
              TextButton(
                onPressed: _expression.isEmpty ? null : () => _edit(''),
                child: Text(L.t('clear')),
              ),
            ],
          ),
          if (result != null)
            Semantics(
              liveRegion: true,
              child: Text(
                _feedback(result.outcome, isPi),
                key: ValueKey('challenge-${result.outcome.name}'),
                style: theme.textTheme.titleMedium,
              ),
            ),
          if (value != null) Text('${_label('Результат', 'Value')}: $value'),
          if (isPi && value != null)
            Text(
              '${_label('Отклонение от π', 'Error from π')}: ${_formatError(value)}',
            ),
          if (result?.spread case final spread?)
            Text('${_label('Разница крайних чисел', 'Prime spread')}: $spread'),
        ],
      ),
    );
  }

  String _unusedTokens() {
    final unused = '0123456789+-*/'
        .split('')
        .where((token) => !_expression.contains(token));
    return unused.isEmpty ? '—' : unused.map(_pretty).join('  ');
  }

  String _formatError(ExactNumber value) {
    final error = ExpressionChallenges.piError(value);
    return (error.numerator.toDouble() / error.denominator.toDouble())
        .toStringAsPrecision(6);
  }

  String _feedback(ChallengeOutcome outcome, bool isPi) => switch (outcome) {
    ChallengeOutcome.invalid =>
      isPi
          ? _label(
              'Проверь запись и используй каждую цифру и знак ровно один раз.',
              'Check the expression and use each digit and operator exactly once.',
            )
          : _label(
              'Проверь запись. Простые числа должны идти по возрастанию без пропусков.',
              'Check the expression. Primes must increase without gaps.',
            ),
    ChallengeOutcome.wrongValue => _label(
      'Нужно получить 2005.',
      'Aim for 2005.',
    ),
    ChallengeOutcome.improve =>
      isPi
          ? _label(
              'Попробуй приблизиться ещё точнее.',
              'Try a closer approximation.',
            )
          : _label(
              'Получилось 2005. Уменьши разницу крайних чисел.',
              'You made 2005. Reduce the spread.',
            ),
    ChallengeOutcome.solved =>
      isPi
          ? _label('Достигнут ориентир точности', 'Accuracy benchmark reached')
          : _label('Найдена минимальная разница', 'Minimum spread reached'),
  };
}
