import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/l10n.dart';
import '../diogen/modal_course.dart';
import 'paired_expressions.dart';
import '../diogen/modal_routes.dart';
import '../spatial_hub/spatial_hud.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class PairedExpressionsScreen extends StatefulWidget {
  const PairedExpressionsScreen({super.key});

  static String get title =>
      L.t('diogenUiMathSliderPairedExpressionsScreenNumberFromAndE');

  static void open(BuildContext context) {
    openDiogenMode(context, 'paired_expressions');
  }

  @override
  State<PairedExpressionsScreen> createState() =>
      _PairedExpressionsScreenState();
}

class _PairedExpressionsScreenState extends State<PairedExpressionsScreen>
    with DiogenModalCourse<PairedExpressionsScreen> {
  @override
  String get courseId => 'paired_expressions';

  @override
  int get courseLevelCount => PairedExpressions.stages.length;

  @override
  bool get courseBoardSolved => _result == PairedResult.solved;

  @override
  void resetCourseBoard(int index) {
    _stage = index;
    _pattern = '';
    _result = null;
  }

  var _stage = 0;
  var _pattern = '';
  PairedResult? _result;

  String _pretty(String expression) =>
      expression.replaceAll('-', '−').replaceAll('*', '×').replaceAll('/', '÷');

  @override
  Widget build(BuildContext context) {
    final stage = PairedExpressions.stages[_stage];
    final colors = GamePlaySurface.boardOf(context);
    final textTheme = Theme.of(context).textTheme;
    final checked = _result;
    final values = checked == null ? null : stage.evaluate(_pattern);
    final usedDigits = '?'.allMatches(_pattern).length;
    final moreDigits = usedDigits < PairedExpressions.pi.length;

    void change(String pattern) {
      editCourseBoard(() {
        _pattern = pattern;
        final result = stage.result(pattern);
        // An unfinished expression is ordinary input, not a wrong answer.
        _result = result == PairedResult.invalid ? null : result;
      });
    }

    final game = GameShell(
      title: PairedExpressionsScreen.title,
      hud: [spatialLevelHud(_stage, courseLevelCount)],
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
        padding: const EdgeInsets.all(16),
        children: [
          Directionality(
            textDirection: TextDirection.ltr,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.cellAlt,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: colors.boardLine),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      L.f(
                        'diogenUiMathSliderPairedExpressionsScreenBothLinesMustEqual',
                        {'v0': '${stage.target}'},
                      ),
                      textAlign: TextAlign.center,
                      style: textTheme.labelLarge?.copyWith(
                        color: colors.onCell,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final (name, digits, answer) in [
                      ('π', PairedExpressions.pi, values?.pi),
                      ('e', PairedExpressions.e, values?.e),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.cell,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: name == 'π'
                                        ? colors.selected
                                        : colors.cellAlt,
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: Text(
                                    name,
                                    style: textTheme.titleLarge?.copyWith(
                                      color: name == 'π'
                                          ? colors.onStrong
                                          : colors.inkPlaced,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${_pattern.isEmpty ? '·' : _pretty(PairedExpressions.spell(_pattern, digits))}'
                                    '${answer == null ? '' : ' = $answer'}',
                                    style: textTheme.titleLarge?.copyWith(
                                      color: colors.onCell,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    Text(
                      '${L.t('diogenUiMathSliderPairedExpressionsScreenSymbols')}: ${_pattern.length}/${stage.budget}',
                      textAlign: TextAlign.end,
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.notesInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 7,
            runSpacing: 4,
            children: [
              FilledButton(
                key: const Key('paired-next-digit'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(74, 46),
                  backgroundColor: colors.selected,
                  foregroundColor: colors.onStrong,
                ),
                onPressed: moreDigits && _pattern.length < 96
                    ? () => change('$_pattern?')
                    : null,
                child: Text(
                  moreDigits
                      ? '${L.t('diogenUiMathSliderEqualExpressionStripsScreenDigit')} ${PairedExpressions.pi[usedDigits]} / ${PairedExpressions.e[usedDigits]}'
                      : L.t(
                          'diogenUiMathSliderPairedExpressionsScreenNoMoreDigits',
                        ),
                ),
              ),
              for (final token in ['+', '-', '*', '/', '(', ')'])
                OutlinedButton(
                  key: ValueKey('paired-symbol-$token'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.all(8),
                    backgroundColor: colors.cell,
                    foregroundColor: colors.onCell,
                    side: BorderSide(color: colors.boardLine),
                  ),
                  onPressed: _pattern.length < 96
                      ? () => change('$_pattern$token')
                      : null,
                  child: Text(_pretty(token)),
                ),
              IconButton(
                tooltip: L.t('diogenUiCounterGrowthGridScreenDeleteLastSymbol'),
                onPressed: _pattern.isEmpty
                    ? null
                    : () => change(_pattern.substring(0, _pattern.length - 1)),
                icon: const Icon(Icons.backspace_outlined),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: _pattern.isEmpty ? null : () => change(''),
              child: Text(L.t('clear')),
            ),
          ),
          if (checked == PairedResult.overBudget ||
              checked == PairedResult.solved)
            Semantics(
              liveRegion: true,
              child: Text(
                L.t(
                  checked == PairedResult.solved
                      ? 'diogenUiMathSliderPairedExpressionsScreenBothLinesAreCorrect'
                      : 'diogenUiMathSliderPairedExpressionsScreenBothResultsMatchFindA',
                ),
                key: ValueKey('paired-${checked!.name}'),
              ),
            ),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      rule: L.f(
        'diogenUiMathSliderPairedExpressionsScreenBuildOnePatternUsingThe',
        {'v0': '${stage.target}'},
      ),
      teaching: DiogenModeTeaching(
        preview: Center(
          child: Builder(
            builder: (context) => _pairedField(context, _pattern, stage),
          ),
        ),
        lesson: pairedExpressionsLesson,
      ),
    );
  }
}

String _pairedPretty(String expression) =>
    expression.replaceAll('-', '−').replaceAll('*', '×').replaceAll('/', '÷');

Widget _pairedField(
  BuildContext context,
  String pattern,
  PairedExpressions stage, {
  bool evaluated = false,
}) {
  final colors = GamePlaySurface.boardOf(context);
  final textTheme = Theme.of(context).textTheme;
  final values = evaluated ? stage.evaluate(pattern) : null;
  return Directionality(
    textDirection: TextDirection.ltr,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: colors.cellAlt,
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
                  '$name   ${pattern.isEmpty ? '·' : _pairedPretty(PairedExpressions.spell(pattern, digits))}'
                  '${answer == null ? '' : ' = $answer'}',
                  style: textTheme.titleLarge,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

NativeSpatialLesson pairedExpressionsLesson() {
  final stage = PairedExpressions.stages.first;
  return NativeSpatialLesson([
    (
      explanation: L.t('diogenTeachPairedDigits'),
      field: (context, _) => Center(child: _pairedField(context, '?', stage)),
    ),
    (
      explanation: L.t('diogenTeachPairedDifferent'),
      field: (context, _) =>
          Center(child: _pairedField(context, '?+?', stage, evaluated: true)),
    ),
  ]);
}
