import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../diogen/modal_course.dart';
import 'paired_expressions.dart';

class PairedExpressionsScreen extends StatefulWidget {
  const PairedExpressionsScreen({super.key});

  static String get title =>
      L.t('diogenUiMathSliderPairedExpressionsScreenNumberFromAndE');

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const PairedExpressionsScreen()),
    );
  }

  @override
  State<PairedExpressionsScreen> createState() =>
      _PairedExpressionsScreenState();
}

class _PairedExpressionsScreenState extends State<PairedExpressionsScreen> with DiogenModalCourse<PairedExpressionsScreen> {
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
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final checked = _result;
    final values = checked == null ? null : stage.evaluate(_pattern);
    final usedDigits = '?'.allMatches(_pattern).length;
    final moreDigits = usedDigits < PairedExpressions.pi.length;

    void change(String pattern) {
      editCourseBoard(() {
        _pattern = pattern;
        _result = null;
      });
    }

    final game = GameShell(
      title: PairedExpressionsScreen.title,
      levelMap: courseReady && coursePersonal,
      playLevel: courseReady && coursePersonal ? pickCourseLevel : null,
      toolbar: courseResult(context),
      pauseActions: [PauseAction(
        label: L.t('restart'), icon: Icons.refresh, onPressed: restartCourse,
      )],
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            L.f(
              'diogenUiMathSliderPairedExpressionsScreenBuildOnePatternUsingThe',
              {'v0': '${stage.target}'},
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${L.t('diogenUiMathSliderPairedExpressionsScreenSymbols')}: ${_pattern.length}/${stage.budget}',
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
                  ),
                  onPressed: _pattern.length < 96
                      ? () => change('$_pattern$token')
                      : null,
                  child: Text(_pretty(token)),
                ),
              IconButton(
                tooltip: L.t(
                  'diogenUiCounterGrowthGridScreenDeleteLastSymbol',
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
                    : () => editCourseBoard(() => _result = stage.result(_pattern)),
                child: Text(
                  L.t('check'),
                ),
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
                PairedResult.invalid => L.t(
                  'diogenUiMathSliderPairedExpressionsScreenCheckTheBracketsNumbersAnd',
                ),
                PairedResult.different => L.f(
                  'diogenUiMathSliderPairedExpressionsScreenBothLinesMustEqual',
                  {'v0': '${stage.target}'},
                ),
                PairedResult.overBudget => L.t(
                  'diogenUiMathSliderPairedExpressionsScreenBothResultsMatchFindA',
                ),
                PairedResult.solved => L.t(
                  'diogenUiMathSliderPairedExpressionsScreenBothLinesAreCorrect',
                ),
              }, key: ValueKey('paired-${checked.name}')),
            ),
        ],
      ),
    );
    return courseShell(context, game, rule: L.f('diogenUiMathSliderPairedExpressionsScreenBuildOnePatternUsingThe', {'v0': '${stage.target}'}));
  }
}
