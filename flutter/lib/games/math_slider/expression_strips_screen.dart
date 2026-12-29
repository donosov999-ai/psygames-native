import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../diogen/modal_course.dart';
import 'expression_strips.dart';
import '../diogen/modal_routes.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class ExpressionStripsScreen extends StatefulWidget {
  const ExpressionStripsScreen({super.key});

  static String get title =>
      L.t('diogenUiMathSliderExpressionStripsScreenArithmeticStrips');

  static void open(BuildContext context) {
    openDiogenMode(context, 'expression_strips');
  }

  @override
  State<ExpressionStripsScreen> createState() => _ExpressionStripsScreenState();
}

class _ExpressionStripsScreenState extends State<ExpressionStripsScreen>
    with DiogenModalCourse<ExpressionStripsScreen> {
  @override
  String get courseId => 'expression_strips';

  @override
  int get courseLevelCount => 2;

  @override
  bool get courseBoardSolved => _deal.solved;

  @override
  void resetCourseBoard(int index) {
    _switchStage(index == 1);
  }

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
    final colors = Theme.of(context).colorScheme;
    final game = GameShell(
      hud: [courseLevelHud],
      title: ExpressionStripsScreen.title,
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
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(L.t('pgStudyPractice')),
                selected: !_challenge,
                onSelected: (_) => setState(() => _switchStage(false)),
              ),
              ChoiceChip(
                key: const Key('strips-maximum'),
                label: Text(
                  L.t('diogenUiMathSliderExpressionStripsScreenMaximum'),
                ),
                selected: _challenge,
                onSelected: (_) => setState(() => _switchStage(true)),
              ),
            ],
          ),
          Text(
            _challenge
                ? (L.t(
                    'diogenUiMathSliderExpressionStripsScreenShiftColumnsUpOrDown',
                  ))
                : L.t(
                    'diogenUiMathSliderExpressionStripsScreenShiftColumnsUpOrDown2',
                  ),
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
                  final direction = up ? L.t('a11yUp') : L.t('a11yDown');
                  return IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: '$direction · ${column + 1}',
                    onPressed: _deal.solved || !_deal.canShift(column)
                        ? null
                        : () =>
                              editCourseBoard(() => _deal.shift(column, step)),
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
                  ? (L.t(
                      'diogenUiChessDiogenChainChallengeScreenMaximumReached',
                    ))
                  : (L.t(
                      'diogenUiMathSliderArithmeticGridScreenAllEquationsAreCorrect',
                    )),
            ),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      rule: L.t(
        _challenge
            ? 'diogenUiMathSliderExpressionStripsScreenShiftColumnsUpOrDown'
            : 'diogenUiMathSliderExpressionStripsScreenShiftColumnsUpOrDown2',
      ),
      teaching: DiogenModeTeaching(
        preview: Center(
          child: Builder(builder: (context) => _stripsField(context, _deal)),
        ),
        lesson: expressionStripsLesson,
      ),
    );
  }
}

Widget _stripsField(
  BuildContext context,
  ExpressionStrips deal, {
  void Function(int, int)? onShift,
  int? highlighted,
}) {
  final colors = GamePlaySurface.boardOf(context);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Row(
      children: List.generate(ExpressionStrips.columns, (column) {
        Widget button(int step) {
          final up = step > 0;
          final direction = up ? L.t('a11yUp') : L.t('a11yDown');
          return IconButton(
            padding: EdgeInsets.zero,
            tooltip: '$direction · ${column + 1}',
            onPressed: onShift == null || deal.solved || !deal.canShift(column)
                ? null
                : () => onShift(column, step),
            icon: Icon(
              up ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
            ),
          );
        }

        return Expanded(
          child: Column(
            children: [
              if (onShift != null) button(1),
              for (var row = 0; row < deal.rows; row++)
                Container(
                  height: 44,
                  margin: const EdgeInsets.all(1),
                  alignment: Alignment.center,
                  color: column == highlighted
                      ? colors.cellAlt
                      : deal.correct(row)
                      ? colors.highlight
                      : colors.cellAlt,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(deal.symbol(row, column)),
                  ),
                ),
              if (onShift != null) button(-1),
            ],
          ),
        );
      }),
    ),
  );
}

NativeSpatialLesson expressionStripsLesson() {
  final before = ExpressionStrips.challenge();
  final after = ExpressionStrips.challenge()..shift(0, -1);
  return NativeSpatialLesson([
    (
      explanation: L.t('diogenTeachStripsRead'),
      field: (context, _) =>
          Center(child: _stripsField(context, before, highlighted: 0)),
    ),
    (
      explanation: L.t('diogenTeachStripsShift'),
      field: (context, _) =>
          Center(child: _stripsField(context, after, highlighted: 0)),
    ),
  ]);
}
