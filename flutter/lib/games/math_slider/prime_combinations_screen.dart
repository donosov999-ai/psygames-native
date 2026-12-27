import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../diogen/modal_course.dart';
import 'prime_combinations.dart';

class PrimeCombinationsScreen extends StatefulWidget {
  const PrimeCombinationsScreen({super.key});

  static String get title =>
      L.t('diogenUiMathSliderPrimeCombinationsScreenPrimeCombinations');

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const PrimeCombinationsScreen()),
    );
  }

  @override
  State<PrimeCombinationsScreen> createState() =>
      _PrimeCombinationsScreenState();
}

class _PrimeCombinationsScreenState extends State<PrimeCombinationsScreen> with DiogenModalCourse<PrimeCombinationsScreen> {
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
      _result = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _entries.map(int.tryParse).toList();
    final ready = parsed.every(
      (number) =>
          number != null && number.abs() <= PrimeCombinations.inputLimit,
    );
    final result = _result;
    final solved = result?.length == PrimeCombinations.maximum;
    final current = _entries[_active];
    final digits = current.startsWith('-')
        ? current.length - 1
        : current.length;
    return GameShell(
      title: PrimeCombinationsScreen.title,
      onBack: () => Navigator.of(context).pop(),
      levelMap: courseReady && coursePersonal,
      playLevel: courseReady && coursePersonal ? pickCourseLevel : null,
      toolbar: courseResult(context),
      pauseActions: [PauseAction(
        label: L.t('restart'), icon: Icons.refresh, onPressed: restartCourse,
      )],
      field: (context, _) => ListView(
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
          Directionality(
            textDirection: TextDirection.ltr,
            child: Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final digit in '0123456789'.split(''))
                  OutlinedButton(
                    key: ValueKey('prime-combinations-digit-$digit'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.all(7),
                    ),
                    onPressed: digits == 3
                        ? null
                        : () => _update('$current$digit'),
                    child: Text(digit),
                  ),
                OutlinedButton(
                  onPressed: () => _update(
                    current.startsWith('-')
                        ? current.substring(1)
                        : '-$current',
                  ),
                  child: const Text('±'),
                ),
                IconButton(
                  tooltip: L.t(
                    'diogenUiCounterGrowthGridScreenDeleteLastSymbol',
                  ),
                  onPressed: current.isEmpty
                      ? null
                      : () => _update(current.substring(0, current.length - 1)),
                  icon: const Icon(Icons.backspace_outlined),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('prime-combinations-check'),
            onPressed: ready
                ? () => editCourseBoard(() {
                    _result = PrimeCombinations.generate(parsed.cast<int>());
                  })
                : null,
            child: Text(L.t('check')),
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
  }
}
