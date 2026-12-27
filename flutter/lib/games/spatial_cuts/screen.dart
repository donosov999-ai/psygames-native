import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import 'grid_cuts.dart';

const fewestCutsRoute = '/games/spatial-fewest-cuts';
const tenCutsRoute = '/games/spatial-ten-pieces';
const cornerCutsRoute = '/games/spatial-polygon-corners';
const fewestCutsLevelKey = 'spatial_fewest_cuts';
const tenCutsLevelKey = 'spatial_ten_pieces';
const cornerCutsLevelKey = 'spatial_polygon_corners';

class GridCutScreen extends StatefulWidget {
  const GridCutScreen({super.key, required this.state, required this.mode});
  final SharedState state;
  final GridCutMode mode;

  @override
  State<GridCutScreen> createState() => _GridCutScreenState();
}

class GridCutField extends StatelessWidget {
  const GridCutField({
    super.key,
    required this.board,
    required this.cuts,
    required this.unit,
    this.corners = false,
    this.selected,
    this.onPick,
  });
  final GridCutBoard board;
  final Set<CutEdge> cuts;
  final double unit;
  final bool corners;
  final int? selected;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    final colors = [
      theme.primaryContainer,
      theme.secondaryContainer,
      theme.tertiaryContainer,
      theme.errorContainer,
    ];
    final regions = {
      for (final (i, cells) in cutRegions(board, cuts).indexed)
        for (final cell in cells) cell: i,
    };
    String clue(LineClue pair) => '${pair.$1}/${pair.$2}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (corners)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final pair in board.columns)
                SizedBox(
                  width: unit,
                  child: Text(clue(pair), textAlign: TextAlign.center),
                ),
              SizedBox(width: unit * .9),
            ],
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: unit * board.width,
              height: unit * board.height,
              child: GridView.builder(
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: board.width,
                ),
                itemCount: board.width * board.height,
                itemBuilder: (_, cell) {
                  if (!board.cells.contains(cell)) {
                    return const SizedBox.shrink();
                  }
                  BorderSide edge(int other, bool outer) {
                    final cut = !outer && cuts.contains(cutEdge(cell, other));
                    return BorderSide(
                      color: cut
                          ? theme.tertiary
                          : outer || !board.cells.contains(other)
                          ? theme.onSurface
                          : theme.outlineVariant,
                      width: cut ? 2.5 : .5,
                    );
                  }

                  return Material(
                    color: selected == cell
                        ? theme.inversePrimary
                        : colors[regions[cell]! % colors.length],
                    child: InkWell(
                      key: ValueKey('spatial-cut-$cell'),
                      onTap: onPick == null ? null : () => onPick!(cell),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border(
                            left: edge(cell - 1, cell % board.width == 0),
                            right: edge(
                              cell + 1,
                              cell % board.width == board.width - 1,
                            ),
                            top: edge(cell - board.width, cell < board.width),
                            bottom: edge(
                              cell + board.width,
                              cell >= board.width * (board.height - 1),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (corners)
              Column(
                children: [
                  for (final pair in board.rows)
                    SizedBox(
                      height: unit,
                      width: unit * .9,
                      child: Center(child: Text(clue(pair))),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

NativeSpatialLesson _gridCutLesson(GridCutMode mode) {
  const fewest = (
    width: 4,
    height: 3,
    target: 2,
    cells: {0, 1, 4, 5, 6, 10},
    rows: <LineClue>[],
    columns: <LineClue>[],
  );
  const ten = (
    width: 5,
    height: 2,
    target: 10,
    cells: {0, 1, 2, 3, 4, 5, 6, 7, 8, 9},
    rows: <LineClue>[],
    columns: <LineClue>[],
  );
  const corners = (
    width: 2,
    height: 2,
    target: 2,
    cells: {0, 1, 2, 3},
    rows: [(2, 10), (1, 6)],
    columns: [(2, 10), (1, 6)],
  );
  final board = switch (mode) {
    GridCutMode.fewest => fewest,
    GridCutMode.ten => ten,
    GridCutMode.corners => corners,
  };
  final across = {for (var x = 0; x < 5; x++) (x, x + 5)};
  SpatialLessonFrame frame(
    String explanation,
    Set<CutEdge> cuts, [
    int? focus,
  ]) => (
    explanation: explanation,
    field: (_, side) => Center(
      child: GridCutField(
        board: board,
        cuts: cuts,
        unit:
            side /
            math.max(
              board.width + (mode == GridCutMode.corners ? 1 : 0),
              board.height + 1,
            ),
        corners: mode == GridCutMode.corners,
        selected: focus,
      ),
    ),
  );
  return NativeSpatialLesson(switch (mode) {
    GridCutMode.fewest => [
      frame(L.t('spatialCutLessonPartial'), const {(1, 5)}, 4),
      frame(L.t('spatialCutLessonCongruent'), const {(1, 5), (4, 5)}),
    ],
    GridCutMode.ten => [
      frame(L.t('spatialTenLessonRows'), across),
      frame(L.t('spatialTenLessonSingles'), {
        ...across,
        for (var row = 0; row < 2; row++)
          for (var x = 0; x < 4; x++) (row * 5 + x, row * 5 + x + 1),
      }),
    ],
    GridCutMode.corners => [
      frame(L.t('spatialCornerLessonIsolate'), const {(0, 1)}, 0),
      frame(L.t('spatialCornerLessonCount'), const {(0, 1), (0, 2)}),
    ],
  });
}

class _GridCutScreenState extends State<GridCutScreen> {
  List<GridCutBoard> get _boards => switch (widget.mode) {
    GridCutMode.fewest => fewestCutBoards,
    GridCutMode.ten => tenCutBoards,
    GridCutMode.corners => cornerCutBoards,
  };
  String get _title => switch (widget.mode) {
    GridCutMode.fewest => L.t('spatialFewestCuts'),
    GridCutMode.ten => L.t('spatialTenCuts'),
    GridCutMode.corners => L.t('spatialCornerCuts'),
  };
  String get _rules => switch (widget.mode) {
    GridCutMode.fewest => L.t('spatialFewestCutsRules'),
    GridCutMode.ten => L.t('spatialTenCutsRules'),
    GridCutMode.corners => L.t('spatialCornerCutsRules'),
  };
  late final _ladder = LevelLadder(
    gameId: switch (widget.mode) {
      GridCutMode.fewest => fewestCutsLevelKey,
      GridCutMode.ten => tenCutsLevelKey,
      GridCutMode.corners => cornerCutsLevelKey,
    },
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  final _history = <Set<CutEdge>>[];
  Set<CutEdge> _cuts = {};
  int? _index;
  int? _selected;
  bool _won = false;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  bool _wrong = false;
  GridCutBoard get _board => _boards[_index!];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_ladder.level - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = index;
      _history.clear();
      _cuts = {};
      _selected = null;
      _won = false;
      _settled = false;
      _wrong = false;
    });
  }

  void _pick(int cell) {
    if (_won) return;
    final selected = _selected;
    setState(() {
      if (selected != null && cutNeighbors(_board, selected).contains(cell)) {
        final cut = cutEdge(selected, cell);
        _history.add(_cuts);
        _cuts = {..._cuts};
        if (!_cuts.remove(cut)) _cuts.add(cut);
        _completion.editAccepted();
      }
      _selected = selected == cell ? null : cell;
      _wrong = false;
    });
  }

  Future<void> _check() async {
    if (_won) return;
    setState(() {
      _won = gridCutsSolved(widget.mode, _board, _cuts);
      _wrong = !_won;
      _selected = null;
    });
    if (!_won) return;
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: _rules,
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: () => _gridCutLesson(widget.mode),
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    return GameShell(
      title: _title,
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      toolbar: _settled
          ? _completion.inlineResult(
              context,
              playNext: () => _start(_ladder.level - 1),
            )
          : null,
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = _board;
        final corners = widget.mode == GridCutMode.corners;
        final region = {
          for (final (i, cells) in cutRegions(board, _cuts).indexed)
            for (final cell in cells) cell: i,
        };
        return LayoutBuilder(
          builder: (context, constraints) {
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / (board.width + (corners ? .9 : 0)),
                (height - 176) / (board.height + (corners ? .6 : 0)),
              ),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(_rules, textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 6),
                  GridCutField(
                    board: board,
                    cuts: _cuts,
                    unit: unit,
                    corners: corners,
                    selected: _selected,
                    onPick: _won ? null : _pick,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${L.t('level')} ${index + 1}/${_boards.length} · '
                    '${L.t('spatialCutPieces')} ${region.values.toSet().length}/${board.target}',
                  ),
                  if (_wrong) Text(L.t('spatialCutCheckFailed')),
                  if (!_won)
                    FilledButton(
                      key: const ValueKey('spatial-cut-check'),
                      onPressed: _check,
                      child: Text(L.t('check')),
                    ),
                ],
              ),
            );
          },
        );
      },
      auxRow: index == null
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _won || _history.isEmpty
                      ? null
                      : () => setState(() {
                          _cuts = _history.removeLast();
                          _selected = null;
                          _wrong = false;
                        }),
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}
