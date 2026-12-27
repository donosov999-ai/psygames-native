import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../diogen/modal_course.dart';
import 'increasing_walk.dart';

class IncreasingWalkScreen extends StatefulWidget {
  const IncreasingWalkScreen({super.key});

  static String get title =>
      L.t('diogenUiPatternIncreasingWalkScreenIncreasingSequence');

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const IncreasingWalkScreen()),
    );
  }

  @override
  State<IncreasingWalkScreen> createState() => _IncreasingWalkScreenState();
}

class _IncreasingWalkScreenState extends State<IncreasingWalkScreen> with DiogenModalCourse<IncreasingWalkScreen> {
  @override
  String get courseId => 'increasing_walk';

  @override
  int get courseLevelCount => 2;

  @override
  bool get courseBoardSolved => _round.solved;

  @override
  void resetCourseBoard(int index) {
    _round = index == 0 ? IncreasingWalk(2, 11) : IncreasingWalk(3, 32);
    _editing = true;
    _selected = 0;
    _rejected = false;
  }

  var _round = IncreasingWalk(2, 11);
  var _editing = true;
  var _selected = 0;
  var _rejected = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final path = _round.path;
    final numbers = _round.numbers;
    return GameShell(
      title: IncreasingWalkScreen.title,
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
          Text(L.t('diogenUiPatternIncreasingWalkScreenFillTheGridWithDigits')),
          const SizedBox(height: 10),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 255),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: _round.size,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  children: [
                    for (final (cell, digit) in _round.digits.indexed)
                      _buildCell(theme, cell, digit, path),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (_editing) ...[
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (var digit = 0; digit <= 9; digit++)
                  OutlinedButton(
                    key: ValueKey('walk-digit-$digit'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.all(7),
                    ),
                    onPressed: () => editCourseBoard(() {
                      _round.setDigit(_selected, digit);
                    }),
                    child: Text('$digit'),
                  ),
              ],
            ),
            FilledButton(
              key: const Key('walk-start'),
              onPressed: _round.ready
                  ? () => setState(() => _editing = false)
                  : null,
              child: Text(
                L.t('diogenUiPatternIncreasingWalkScreenStartTheWalk'),
              ),
            ),
          ] else ...[
            Text(
              '${L.t('pairsCount')} ${numbers.length}/${_round.goal}',
            ),
            Text(
              [
                ...numbers.map((value) => value.toString().padLeft(2, '0')),
                if (path.length.isOdd) '${_round.digits[path.last]}_',
              ].join('  '),
              style: theme.textTheme.titleMedium,
            ),
            Wrap(
              spacing: 6,
              children: [
                TextButton(
                  onPressed: path.isEmpty
                      ? null
                      : () => setState(() {
                          _round.undo();
                          _rejected = false;
                        }),
                  child: Text(
                    L.t('diogenUiPatternIncreasingWalkScreenUndoStep'),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _round.clearPath();
                    _rejected = false;
                    _editing = true;
                  }),
                  child: Text(
                    L.t('diogenUiPatternIncreasingWalkScreenEditDigits'),
                  ),
                ),
              ],
            ),
            if (_round.solved || _rejected)
              Semantics(
                liveRegion: true,
                child: Text(
                  _round.solved
                      ? L.t(
                          'diogenUiPatternIncreasingWalkScreenMaximumLengthReached',
                        )
                      : L.t(
                          'diogenUiPatternIncreasingWalkScreenUseANeighborAndKeep',
                        ),
                  key: ValueKey(
                    _round.solved ? 'walk-solved' : 'walk-rejected',
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildCell(ThemeData theme, int cell, int? digit, List<int> path) {
    final selected = _editing
        ? cell == _selected
        : path.isNotEmpty && path.last == cell;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        key: ValueKey('walk-cell-$cell'),
        style: OutlinedButton.styleFrom(
          backgroundColor: selected
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerLow,
          foregroundColor: selected
              ? theme.colorScheme.onPrimaryContainer
              : null,
          side: BorderSide(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: () => editCourseBoard(() {
          if (_editing) {
            _selected = cell;
          } else {
            _rejected = !_round.step(cell);
          }
        }),
        child: Text(
          digit?.toString() ?? '·',
          style: theme.textTheme.titleLarge,
        ),
      ),
    );
  }
}
