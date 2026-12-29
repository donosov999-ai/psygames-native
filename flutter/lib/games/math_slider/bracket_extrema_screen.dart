import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../diogen/modal_course.dart';
import 'bracket_extrema.dart';
import '../diogen/modal_routes.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class BracketExtremaScreen extends StatefulWidget {
  const BracketExtremaScreen({super.key});

  static String get title =>
      L.t('diogenUiMathSliderBracketExtremaScreenMinimumAndMaximum');

  static void open(BuildContext context) {
    openDiogenMode(context, 'bracket_extrema');
  }

  @override
  State<BracketExtremaScreen> createState() => _BracketExtremaScreenState();
}

class _BracketExtremaScreenState extends State<BracketExtremaScreen>
    with DiogenModalCourse<BracketExtremaScreen> {
  @override
  String get courseId => 'bracket_extrema';

  @override
  int get courseLevelCount => BracketPuzzle.boards.length;

  @override
  bool get courseBoardSolved => _rounds.values.every((round) => round.solved);

  @override
  void resetCourseBoard(int index) {
    _index = index;
    _goal = BracketGoal.minimum;
    _invalid = false;
    _rounds = _newBoard();
  }

  var _index = 0;
  var _goal = BracketGoal.minimum;
  var _invalid = false;
  late var _rounds = _newBoard();

  Map<BracketGoal, BracketRound> _newBoard() => {
    for (final goal in BracketGoal.values)
      goal: BracketRound(BracketPuzzle.boards[_index], goal),
  };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final round = _rounds[_goal]!;
    final result = round.result;

    final game = GameShell(
      hud: [courseLevelHud],
      title: BracketExtremaScreen.title,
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
            '${L.t('hud_puzzle')} ${_index + 1}/${BracketPuzzle.boards.length}',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final goal in BracketGoal.values)
                ChoiceChip(
                  key: ValueKey('extrema-${goal.name}'),
                  label: Text(
                    goal == BracketGoal.minimum
                        ? L.t('diogenUiLogicalFleetMinimum')
                        : L.t('diogenUiLogicalFleetMaximum'),
                  ),
                  avatar: _rounds[goal]!.solved ? const Icon(Icons.done) : null,
                  selected: _goal == goal,
                  onSelected: (_) => setState(() {
                    _goal = goal;
                    _invalid = false;
                  }),
                ),
            ],
          ),
          Text(
            _goal == BracketGoal.minimum
                ? L.t(
                    'diogenUiMathSliderBracketExtremaScreenGroupWithBracketsToMake',
                  )
                : L.t(
                    'diogenUiMathSliderBracketExtremaScreenGroupWithBracketsToMake2',
                  ),
          ),
          const SizedBox(height: 20),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                round.expression,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (result == null) ...[
            Text(
              L.t(
                'diogenUiMathSliderBracketExtremaScreenWhatShouldBeEvaluatedNext',
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (var index = 0; index < round.moves; index++)
                  OutlinedButton(
                    key: ValueKey('extrema-group-$index'),
                    onPressed: () => editCourseBoard(() {
                      _invalid =
                          round.group(index) == BracketMove.divisionByZero;
                    }),
                    child: Text(
                      round.choice(index),
                      textDirection: TextDirection.ltr,
                    ),
                  ),
              ],
            ),
          ],
          if (_invalid)
            Text(
              L.t(
                'diogenUiMathSliderBracketExtremaScreenDivisionByZeroIsUndefined',
              ),
              style: TextStyle(color: colors.error),
              semanticsLabel: L.t(
                'diogenUiMathSliderBracketExtremaScreenDivisionByZeroIsUndefined',
              ),
            ),
          if (result != null)
            Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '= $result    |$result| = ${result.absolute}',
                    textDirection: TextDirection.ltr,
                    style: textTheme.titleLarge,
                  ),
                  Text(
                    round.solved
                        ? L.t(
                            'diogenUiMathSliderBracketExtremaScreenGoalReached',
                          )
                        : L.t(
                            'diogenUiMathSliderBracketExtremaScreenAnotherGroupingGivesABetter',
                          ),
                    key: ValueKey(
                      round.solved ? 'extrema-solved' : 'extrema-retry',
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: round.canUndo
                    ? () => setState(() {
                        round.undo();
                        _invalid = false;
                      })
                    : null,
                child: Text(
                  L.t('diogenUiChessDiogenChainChallengeScreenUndoMove'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      rule: [
        L.t('diogenUiMathSliderBracketExtremaScreenGroupWithBracketsToMake'),
        L.t('diogenUiMathSliderBracketExtremaScreenGroupWithBracketsToMake2'),
      ].join(' '),
      teaching: DiogenModeTeaching(
        preview: Center(child: _BracketField(expression: round.expression)),
        lesson: bracketExtremaLesson,
      ),
    );
  }
}

NativeSpatialLesson bracketExtremaLesson() {
  final round = BracketRound(BracketPuzzle.boards.first, BracketGoal.minimum);
  final before = round.expression;
  final choice = round.choice(1);
  round.group(1);
  final after = round.expression;
  return NativeSpatialLesson([
    (
      explanation: L.t('diogenTeachBracketsChoose'),
      field: (_, _) => Center(
        child: _BracketField(expression: before, highlighted: choice),
      ),
    ),
    (
      explanation: L.t('diogenTeachBracketsPlaced'),
      field: (_, _) => Center(
        child: _BracketField(expression: after, highlighted: choice),
      ),
    ),
  ]);
}

class _BracketField extends StatelessWidget {
  const _BracketField({required this.expression, this.highlighted});
  final String expression;
  final String? highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = GamePlaySurface.boardOf(context);
    final value = highlighted;
    final start = value == null ? -1 : expression.indexOf(value);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.cellAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text.rich(
          TextSpan(
            text: start < 0 ? expression : expression.substring(0, start),
            children: [
              if (start >= 0) ...[
                TextSpan(
                  text: value,
                  style: TextStyle(
                    color: colors.onCell,
                    backgroundColor: colors.highlight,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextSpan(text: expression.substring(start + value!.length)),
              ],
            ],
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
      ),
    );
  }
}
