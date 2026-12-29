import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../sudoku/keypad.dart';
import '../diogen/modal_course.dart';
import 'increasing_walk.dart';
import '../diogen/modal_routes.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class IncreasingWalkScreen extends StatefulWidget {
  const IncreasingWalkScreen({super.key});

  static String get title =>
      L.t('diogenUiPatternIncreasingWalkScreenIncreasingSequence');

  static void open(BuildContext context) {
    openDiogenMode(context, 'increasing_walk');
  }

  @override
  State<IncreasingWalkScreen> createState() => _IncreasingWalkScreenState();
}

class _IncreasingWalkScreenState extends State<IncreasingWalkScreen>
    with DiogenModalCourse<IncreasingWalkScreen> {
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
    final game = GameShell(
      hud: [courseLevelHud],
      title: IncreasingWalkScreen.title,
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
            SudokuKeys(
              values: sudokuDecimalDigits,
              digitKey: sudokuDigitKeys('walk'),
              onDigit: (d) =>
                  editCourseBoard(() => _round.setDigit(_selected, d)),
              onErase: () =>
                  editCourseBoard(() => _round.setDigit(_selected, null)),
              onPaint: (_) {},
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
            Text('${L.t('pairsCount')} ${numbers.length}/${_round.goal}'),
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
    return courseShell(
      context,
      game,
      teaching: DiogenModeTeaching(
        preview: Builder(builder: (context) => _walkField(context, _round)),
        lesson: increasingWalkLesson,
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

NativeSpatialLesson increasingWalkLesson() {
  IncreasingWalk at(List<int> steps) {
    final round = IncreasingWalk(2, 11);
    for (var i = 0; i < 4; i++) {
      round.setDigit(i, i);
    }
    for (final cell in steps) {
      if (!round.step(cell)) throw StateError('Invalid walk lesson step');
    }
    return round;
  }

  final before = at([0, 0]);
  final after = at([0, 0, 0, 1]);
  Widget diagram(BuildContext context, IncreasingWalk round) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _walkField(context, round),
        Text(
          round.numbers.map((n) => n.toString().padLeft(2, '0')).join('  →  '),
          textDirection: TextDirection.ltr,
        ),
      ],
    ),
  );
  return NativeSpatialLesson([
    (
      explanation: L.t('diogenTeachWalkRepeat'),
      field: (context, _) => diagram(context, before),
    ),
    (
      explanation: L.t('diogenTeachWalkIncrease'),
      field: (context, _) => diagram(context, after),
    ),
  ]);
}

Widget _walkField(BuildContext context, IncreasingWalk round) {
  final path = round.path;
  final theme = Theme.of(context);
  final colors = GamePlaySurface.boardOf(context);
  return Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 255),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: round.size,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          children: [
            for (final (cell, digit) in round.digits.indexed)
              _walkCell(theme, colors, digit, path.lastOrNull == cell),
          ],
        ),
      ),
    ),
  );
}

Widget _walkCell(
  ThemeData theme,
  GameColors colors,
  int? digit,
  bool selected,
) {
  final label = Text(
    digit?.toString() ?? '·',
    style: theme.textTheme.titleLarge,
  );
  return Semantics(
    selected: selected,
    child: Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? colors.highlight : colors.cell,
        borderRadius: BorderRadius.circular(10),
      ),
      child: label,
    ),
  );
}
