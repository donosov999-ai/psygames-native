import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/l10n.dart';
import '../diogen/modal_course.dart';
import 'exact_arithmetic.dart';
import 'expression_challenges.dart';
import '../diogen/modal_routes.dart';
import '../sudoku/keypad.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class ExpressionChallengesScreen extends StatefulWidget {
  const ExpressionChallengesScreen({super.key, required this.challenge});

  final ExpressionChallenge challenge;

  static String title(ExpressionChallenge kind) => switch (kind) {
    ExpressionChallenge.pi => L.t(
      'diogenUiMathSliderExpressionChallengesScreenNumber',
    ),
    ExpressionChallenge.consecutivePrimes => L.t(
      'diogenUiMathSliderExpressionChallengesScreen2005FromPrimes',
    ),
  };

  static void open(BuildContext context, ExpressionChallenge challenge) {
    openDiogenMode(
      context,
      challenge == ExpressionChallenge.pi
          ? 'approximate_pi'
          : 'arithmetic_target',
    );
  }

  @override
  State<ExpressionChallengesScreen> createState() =>
      _ExpressionChallengesScreenState();
}

String _pretty(String text) =>
    text.replaceAll('-', '−').replaceAll('*', '×').replaceAll('/', '÷');

class _ExpressionChallengesScreenState extends State<ExpressionChallengesScreen>
    with DiogenModalCourse<ExpressionChallengesScreen> {
  @override
  String get courseId => widget.challenge == ExpressionChallenge.pi
      ? 'approximate_pi'
      : 'arithmetic_target';

  @override
  int get courseLevelCount => 1;

  @override
  bool get courseBoardSolved => _result?.outcome == ChallengeOutcome.solved;

  @override
  void resetCourseBoard(int index) {
    _expression = '';
    _result = null;
  }

  var _expression = '';
  ExpressionCheck? _result;

  void _edit(String value) {
    editCourseBoard(() {
      _expression = value;
      final next = ExpressionChallenges.check(widget.challenge, value);
      _result = next.outcome == ChallengeOutcome.invalid ? null : next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPi = widget.challenge == ExpressionChallenge.pi;
    final theme = Theme.of(context);
    final palette = GamePlaySurface.boardOf(context);
    final result = _result;
    final value = result?.value;

    Widget key(String token) => OutlinedButton(
      key: ValueKey('challenge-token-$token'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.all(7),
      ),
      onPressed:
          courseBoardSolved ||
              _expression.length >= ExpressionChallenges.maxLength
          ? null
          : () => _edit('$_expression$token'),
      child: Text(_pretty(token)),
    );

    final game = GameShell(
      hud: [courseLevelHud],
      title: ExpressionChallengesScreen.title(widget.challenge),
      levelMap: courseReady && coursePersonal,
      playLevel: courseReady && coursePersonal ? pickCourseLevel : null,
      toolbar: courseResult(context),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: restartCourse,
        ),
      ],
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => CenteredGameField.list(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            isPi
                ? 'π ≈ 3.141592653589793'
                : L.t('diogenUiMathSliderExpressionChallengesScreenTarget2005'),
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.cellAlt,
                border: Border.all(color: palette.boardLine),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _expression.isEmpty ? '…' : _pretty(_expression),
                key: const Key('challenge-expression'),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: palette.onCell,
                ),
              ),
            ),
          ),
          if (isPi)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${L.t('diogenUiMathSliderExpressionChallengesScreenUnused')}: ${_unusedTokens()}',
                key: const Key('challenge-unused'),
              ),
            ),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.ltr,
            child: SudokuKeys(
              values: sudokuDecimalDigits,
              firstRowCount: 5,
              digitKey: (digit) => ValueKey('challenge-token-$digit'),
              enabled: !courseBoardSolved,
              onDigit: (digit) {
                if (_expression.length < ExpressionChallenges.maxLength) {
                  _edit('$_expression$digit');
                }
              },
              eraseKey: const Key('challenge-erase'),
              onErase: () {
                if (_expression.isNotEmpty) {
                  _edit(_expression.substring(0, _expression.length - 1));
                }
              },
              onPaint: (_) {},
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final token in ['+', '-', '*', '/', '(', ')']) key(token),
            ],
          ),
          const SizedBox(height: 10),
          if (_expression.isNotEmpty && !courseBoardSolved)
            Center(
              child: TextButton(
                onPressed: () => _edit(''),
                child: Text(L.t('clear')),
              ),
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
          if (value != null)
            Text(
              '${L.t('diogenUiMathSliderExpressionChallengesScreenValue')}: $value',
            ),
          if (isPi && value != null)
            Text(
              '${L.t('diogenUiMathSliderExpressionChallengesScreenErrorFrom')}: ${_formatError(value)}',
            ),
          if (result?.spread case final spread?)
            Text(
              '${L.t('diogenUiMathSliderExpressionChallengesScreenPrimeSpread')}: $spread',
            ),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      teaching: DiogenModeTeaching(
        preview: _expressionPreview(isPi, _expression),
        lesson: () => expressionChallengeLesson(widget.challenge),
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
          ? L.t(
              'diogenUiMathSliderExpressionChallengesScreenCheckTheExpressionAndUse',
            )
          : L.t(
              'diogenUiMathSliderExpressionChallengesScreenCheckTheExpressionPrimesMust',
            ),
    ChallengeOutcome.wrongValue => L.t(
      'diogenUiMathSliderExpressionChallengesScreenAimFor2005',
    ),
    ChallengeOutcome.improve =>
      isPi
          ? L.t(
              'diogenUiMathSliderExpressionChallengesScreenTryACloserApproximation',
            )
          : L.t(
              'diogenUiMathSliderExpressionChallengesScreenYouMade2005ReduceThe',
            ),
    ChallengeOutcome.solved =>
      isPi
          ? L.t(
              'diogenUiMathSliderExpressionChallengesScreenAccuracyBenchmarkReached',
            )
          : L.t(
              'diogenUiMathSliderExpressionChallengesScreenMinimumSpreadReached',
            ),
  };
}

String _unusedTokens(String expression) {
  final unused = '0123456789+-*/'
      .split('')
      .where((token) => !expression.contains(token));
  return unused.isEmpty ? '—' : unused.map(_pretty).join('  ');
}

/// Partial examples teach the mechanic without spoiling the one playable board.
NativeSpatialLesson expressionChallengeLesson(ExpressionChallenge challenge) {
  final isPi = challenge == ExpressionChallenge.pi;
  return NativeSpatialLesson(
    isPi
        ? [
            (
              explanation: L.t('diogenTeachPiStart'),
              field: (_, _) =>
                  _expressionPreview(true, '3', focusFrom: 0, unused: true),
            ),
            (
              explanation: L.t('diogenTeachPiDivide'),
              field: (_, _) =>
                  _expressionPreview(true, '3+1/7', focusFrom: 2, unused: true),
            ),
          ]
        : [
            (
              explanation: L.t('diogenTeachPrimesStart'),
              field: (_, _) => _expressionPreview(false, '-1997', focusFrom: 1),
            ),
            (
              explanation: L.t('diogenTeachPrimesNext'),
              field: (_, _) =>
                  _expressionPreview(false, '-1997+1999', focusFrom: 6),
            ),
          ],
  );
}

Widget _expressionPreview(
  bool isPi,
  String expression, {
  int? focusFrom,
  bool unused = false,
}) => Center(
  child: FittedBox(
    fit: BoxFit.scaleDown,
    child: SizedBox(
      width: 280,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ExpressionField(
            isPi: isPi,
            expression: expression,
            focusFrom: focusFrom,
          ),
          if (unused)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${L.t('diogenUiMathSliderExpressionChallengesScreenUnused')}: ${_unusedTokens(expression)}',
              ),
            ),
        ],
      ),
    ),
  ),
);

class _ExpressionField extends StatelessWidget {
  const _ExpressionField({
    required this.isPi,
    required this.expression,
    this.focusFrom,
  });

  final bool isPi;
  final String expression;
  final int? focusFrom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = GamePlaySurface.boardOf(context);
    final text = expression.isEmpty ? '…' : _pretty(expression);
    final focus = focusFrom;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          isPi ? 'π ≈ 3.141592653589793' : '2005',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.cellAlt,
              borderRadius: BorderRadius.circular(12),
            ),
            child: focus == null
                ? Text(text, style: theme.textTheme.titleLarge)
                : Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: text.substring(0, focus)),
                        TextSpan(
                          text: text.substring(focus),
                          style: TextStyle(
                            backgroundColor: colors.highlight,
                            color: colors.onCell,
                          ),
                        ),
                      ],
                    ),
                    key: const Key('challenge-example-expression'),
                    style: theme.textTheme.titleLarge,
                  ),
          ),
        ),
      ],
    );
  }
}
