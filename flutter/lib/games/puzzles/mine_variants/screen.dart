import 'package:flutter/material.dart';

import '../../../shell/aurora_scope.dart';
import '../../../shell/game_play_surface.dart';
import '../../../shell/game_rules.dart';

import '../../../shell/puzzle_cover_art.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../diogen/modal_course.dart';
import '../../sudoku/keypad.dart';
import 'hex_mine_loop_screen.dart';
import 'model.dart';
import '../../diogen/modal_routes.dart';
import '../../diogen/modal_entry.dart';
import '../../spatial_hub/native_lesson.dart';

class MineVariantScreen extends StatefulWidget {
  const MineVariantScreen({super.key, required this.magic});

  final bool magic;

  static String title(bool magic) =>
      magic ? L.t('diogenUiMagicMines') : L.t('diogenUiNumberNeighbors');

  static void choose(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final magic in [true, false])
              ListTile(
                leading: PuzzleCover(magic ? '053' : '066', size: 40),
                title: Text(title(magic)),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  openDiogenMode(
                    context,
                    magic ? 'magic_mines' : 'number_neighbors',
                  );
                },
              ),
            ListTile(
              leading: const PuzzleCover('122', size: 40),
              title: Text(HexMineLoopScreen.title),
              onTap: () {
                Navigator.of(sheetContext).pop();
                openDiogenMode(context, 'hex_mine_loop');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  State<MineVariantScreen> createState() => _MineVariantScreenState();
}

class _MineVariantScreenState extends State<MineVariantScreen>
    with DiogenModalCourse<MineVariantScreen> {
  @override
  String get courseId => widget.magic ? 'magic_mines' : 'number_neighbors';

  @override
  int get courseLevelCount => 1;

  @override
  bool get courseBoardSolved =>
      widget.magic ? _magic.solved : _neighbors.solved;

  @override
  void resetCourseBoard(int index) {
    _magic.cells.fillRange(0, _magic.cells.length, -1);
    _neighbors.cells.fillRange(0, _neighbors.cells.length, -1);
    _selected = 0;
  }

  final _magic = MagicMines();
  final _neighbors = NumberNeighbors();
  var _selected = 0;

  @override
  Widget build(BuildContext context) {
    final magic = widget.magic;
    final side = magic ? MagicMines.side : NumberNeighbors.side;
    final cells = magic ? _magic.cells : _neighbors.cells;
    final won = magic ? _magic.solved : _neighbors.solved;
    final labels = magic
        ? MagicMines.symbols
        : const ['0', '1', '2', '3', '4', '5', '6', '7', '8'];
    final colors = GamePlaySurface.boardOf(context);
    final rules = magic
        ? (L.t('diogenUiPuzzlesMineVariantsPlaceOneOfEachSymbol'))
        : (L.t('diogenUiPuzzlesMineVariantsFillAsManyCellsAs'));
    final game = GameShell(
      hud: [courseLevelHud],
      title: MineVariantScreen.title(magic),
      onRules: () => showGameRules(
        context,
        title: MineVariantScreen.title(magic),
        ruleText: rules,
      ),
      levelMap: courseReady && coursePersonal,
      playLevel: courseReady && coursePersonal ? pickCourseLevel : null,
      toolbar:
          courseResult(context) ??
          (!magic && !won
              ? Builder(
                  builder: (context) => Theme(
                    data: AuroraFrame.of(context) ?? Theme.of(context),
                    child: SudokuKeys(
                      values: const [1, 2, 3, 4, 5, 6, 7, 8, 0],
                      firstRowCount: 5,
                      selectedValues: _selected < 0 ? const {} : {_selected},
                      eraseSelected: _selected < 0,
                      digitKey: sudokuDigitKeys('number-neighbors'),
                      eraseKey: const ValueKey('number-neighbors-erase'),
                      onDigit: (value) => setState(() => _selected = value),
                      onErase: () => setState(() => _selected = -1),
                      onPaint: (_) {},
                    ),
                  ),
                )
              : null),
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
          if (!magic)
            Text(
              '${_neighbors.count}/${NumberNeighbors.goal}',
              textAlign: TextAlign.center,
            ),
          const SizedBox(height: 8),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: side,
                  mainAxisSpacing: 3,
                  crossAxisSpacing: 3,
                ),
                itemCount: cells.length,
                itemBuilder: (context, cell) {
                  final clue = magic ? _magic.clue(cell) : null;
                  final value = cells[cell];
                  return Material(
                    color: clue == null
                        ? value >= 0
                              ? colors.cellAlt
                              : colors.cell
                        : Color.lerp(colors.cell, colors.highlight, .28),
                    shape: RoundedRectangleBorder(
                      side: BorderSide(color: colors.boardLine),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: InkWell(
                      key: ValueKey('$courseId-cell-$cell'),
                      onTap: won || clue != null
                          ? null
                          : () => editCourseBoard(() {
                              if (magic) {
                                _magic.place(cell, _selected);
                              } else {
                                cells[cell] = _selected;
                              }
                            }),
                      child: Center(
                        child: Text(
                          clue != null
                              ? '$clue'
                              : value < 0
                              ? '·'
                              : labels[value],
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(color: colors.onCell),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          if (magic)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              children: [
                for (var i = 0; i < labels.length; i++)
                  ChoiceChip(
                    label: Text(labels[i]),
                    selected: _selected == i,
                    onSelected: (_) => setState(() => _selected = i),
                  ),
                ChoiceChip(
                  label: Text(L.t('a11yErase')),
                  selected: _selected == -1,
                  onSelected: (_) => setState(() => _selected = -1),
                ),
              ],
            ),
          if (won) Text(L.t('pentoSolved')),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      teaching: DiogenModeTeaching(
        preview: _fitMineField(
          _MineVariantField(
            side: side,
            cells: cells,
            labels: labels,
            clueAt: magic ? _magic.clue : null,
          ),
        ),
        lesson: () => mineVariantLesson(magic),
      ),
    );
  }
}

Widget _fitMineField(Widget field) => FittedBox(
  fit: BoxFit.scaleDown,
  child: SizedBox(width: 330, child: field),
);

NativeSpatialLesson mineVariantLesson(bool magic) {
  final side = magic ? MagicMines.side : NumberNeighbors.side;
  final initial = magic
      ? (MagicMines()..place(1, 0)).cells
      : (NumberNeighbors().cells..[0] = 0);
  final updated = [...initial];
  if (magic) {
    updated[5] = 1;
  } else {
    updated[0] = 1;
    updated[5] = 1;
  }
  final captions = magic
      ? [L.t('diogenTeachMagicCorner'), L.t('diogenTeachMagicNeighbor')]
      : [L.t('diogenTeachNeighborsAlone'), L.t('diogenTeachNeighborsTwo')];
  return NativeSpatialLesson([
    for (final (i, cells) in [initial, updated].indexed)
      (
        explanation: captions[i],
        field: (_, _) => _fitMineField(
          _MineVariantField(
            side: side,
            cells: cells,
            labels: magic ? MagicMines.symbols : List.generate(9, (n) => '$n'),
            clueAt: magic ? MagicMines().clue : null,
            marked: magic ? {0, 1, 5} : {0, 5},
          ),
        ),
      ),
  ]);
}

class _MineVariantField extends StatelessWidget {
  const _MineVariantField({
    required this.side,
    required this.cells,
    required this.labels,
    this.clueAt,
    this.marked = const {},
  });
  final int side;
  final List<int> cells;
  final List<String> labels;
  final int? Function(int)? clueAt;
  final Set<int> marked;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: side,
            mainAxisSpacing: 3,
            crossAxisSpacing: 3,
          ),
          itemCount: cells.length,
          itemBuilder: (context, cell) {
            final clue = clueAt?.call(cell);
            final value = cells[cell];
            return Material(
              color: marked.contains(cell)
                  ? colors.highlight
                  : clue == null
                  ? colors.cellAlt
                  : colors.cellAlt,
              child: InkWell(
                child: Center(
                  child: Text(
                    clue != null
                        ? '$clue'
                        : value < 0
                        ? '·'
                        : labels[value],
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
