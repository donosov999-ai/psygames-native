import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../sudoku/keypad.dart';
import '../diogen/modal_course.dart';
import 'prime_combinations.dart';
import '../diogen/modal_routes.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class PrimeCombinationsScreen extends StatefulWidget {
  const PrimeCombinationsScreen({super.key});

  static String get title =>
      L.t('diogenUiMathSliderPrimeCombinationsScreenPrimeCombinations');

  static void open(BuildContext context) {
    openDiogenMode(context, 'prime_combinations');
  }

  @override
  State<PrimeCombinationsScreen> createState() =>
      _PrimeCombinationsScreenState();
}

class _PrimeCombinationsScreenState extends State<PrimeCombinationsScreen>
    with DiogenModalCourse<PrimeCombinationsScreen> {
  @override
  String get courseId => 'prime_combinations';

  @override
  int get courseLevelCount => 1;

  @override
  bool get courseBoardSolved => _result?.length == PrimeCombinations.maximum;

  @override
  void resetCourseBoard(int index) {
    _entries.fillRange(0, _entries.length, '');
    _active = 0;
    _result = null;
  }

  final _entries = List.filled(4, '');
  var _active = 0;
  List<int>? _result;

  void _update(String next) {
    editCourseBoard(() {
      _entries[_active] = next;
      final numbers = _entries.map(int.tryParse).toList();
      _result =
          numbers.every(
            (number) =>
                number != null && number.abs() <= PrimeCombinations.inputLimit,
          )
          ? PrimeCombinations.generate(numbers.cast<int>())
          : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final solved = result?.length == PrimeCombinations.maximum;
    final current = _entries[_active];
    final digits = current.startsWith('-')
        ? current.length - 1
        : current.length;
    final game = GameShell(
      title: PrimeCombinationsScreen.title,
      hud: [courseLevelHud],
      onBack: () => Navigator.of(context).pop(),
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
      field: (context, _) => CenteredGameField.list(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            L.t(
              'diogenUiMathSliderPrimeCombinationsScreenEnterFourIntegersFrom999',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (index, entry) in _entries.indexed)
                ChoiceChip(
                  key: ValueKey('prime-combinations-slot-$index'),
                  label: Text(entry.isEmpty ? '—' : entry.replaceAll('-', '−')),
                  selected: index == _active,
                  onSelected: (_) => setState(() => _active = index),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SudokuKeys(
            values: sudokuDecimalDigits,
            digitKey: sudokuDigitKeys('prime-combinations'),
            enabled: !solved,
            onDigit: (d) {
              if (digits < 3) _update('$current$d');
            },
            onErase: () {
              if (current.isNotEmpty) {
                _update(current.substring(0, current.length - 1));
              }
            },
            onPaint: (_) {},
          ),
          Center(
            child: OutlinedButton(
              key: const Key('prime-combinations-sign'),
              onPressed: solved
                  ? null
                  : () => _update(
                      current.startsWith('-')
                          ? current.substring(1)
                          : '-$current',
                    ),
              child: const Text('±'),
            ),
          ),
          if (result != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                solved
                    ? L.t(
                        'diogenUiMathSliderPrimeCombinationsScreenAll12PrimesFound',
                      )
                    : '${L.t('diogenUiMathSliderPrimeCombinationsScreenPrimesFound')} ${result.length}/12',
                key: ValueKey(
                  solved
                      ? 'prime-combinations-solved'
                      : 'prime-combinations-improve',
                ),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (result.isNotEmpty)
              Text(
                result.join('  ·  '),
                key: const Key('prime-combinations-results'),
              ),
          ],
        ],
      ),
    );
    return courseShell(
      context,
      game,
      teaching: DiogenModeTeaching(
        preview: Center(child: _primeEntries(_entries)),
        lesson: primeCombinationsLesson,
      ),
    );
  }
}

Widget _primeEntries(
  List<String> entries, {
  int? active,
  ValueChanged<int>? onCell,
}) => Wrap(
  spacing: 8,
  runSpacing: 4,
  children: [
    for (final (index, entry) in entries.indexed)
      if (onCell != null)
        ChoiceChip(
          key: ValueKey('prime-combinations-slot-$index'),
          label: Text(entry.isEmpty ? '—' : entry.replaceAll('-', '−')),
          selected: index == active,
          onSelected: (_) => onCell(index),
        )
      else
        Chip(label: Text(entry.isEmpty ? '—' : entry.replaceAll('-', '−'))),
  ],
);

NativeSpatialLesson primeCombinationsLesson() => NativeSpatialLesson([
  (
    explanation: L.t('diogenTeachPrimeEntries'),
    field: (_, _) => Center(child: _primeEntries(['2', '4', '7', ''])),
  ),
  (
    explanation: L.t('diogenTeachPrimeDistinct'),
    field: (_, _) => Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _primeEntries(['2', '4', '7', '10']),
          const Text('2 + 7 − 4 = 5', textDirection: TextDirection.ltr),
          Text(
            PrimeCombinations.generate([2, 4, 7, 10]).join('  ·  '),
            textDirection: TextDirection.ltr,
          ),
        ],
      ),
    ),
  ),
]);
