import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/game_rules.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import 'grid_cuts.dart';
import 'cut_palette.dart';

const fewestCutsRoute = '/games/spatial-fewest-cuts';
const tenCutsRoute = '/games/spatial-ten-pieces';
const cornerCutsRoute = '/games/spatial-polygon-corners';
const fewestCutsLevelKey = 'spatial_fewest_cuts';
const tenCutsLevelKey = 'spatial_ten_pieces';
const cornerCutsLevelKey = 'spatial_polygon_corners';

({int left, int top, int width, int height}) _gridBounds(
  GridCutBoard board,
  bool tight,
) {
  if (!tight) {
    return (left: 0, top: 0, width: board.width, height: board.height);
  }
  final xs = board.cells.map((cell) => cell % board.width);
  final ys = board.cells.map((cell) => cell ~/ board.width);
  final left = xs.reduce(math.min);
  final top = ys.reduce(math.min);
  return (
    left: left,
    top: top,
    width: xs.reduce(math.max) - left + 1,
    height: ys.reduce(math.max) - top + 1,
  );
}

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
    this.tight = false,
    this.selected,
    this.onPick,
  });
  final GridCutBoard board;
  final Set<CutEdge> cuts;
  final double unit;
  final bool corners;
  final bool tight;
  final int? selected;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    final theme = GamePlaySurface.boardOf(context);
    final bounds = _gridBounds(board, tight);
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
              width: unit * bounds.width,
              height: unit * bounds.height,
              child: GridView.builder(
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: bounds.width,
                ),
                itemCount: bounds.width * bounds.height,
                itemBuilder: (_, index) {
                  final cell =
                      (index ~/ bounds.width + bounds.top) * board.width +
                      index % bounds.width +
                      bounds.left;
                  if (!board.cells.contains(cell)) {
                    return const SizedBox.shrink();
                  }
                  BorderSide edge(int other, bool outer) {
                    final cut = !outer && cuts.contains(cutEdge(cell, other));
                    return BorderSide(
                      color: cut
                          ? theme.highlight
                          : outer || !board.cells.contains(other)
                          ? theme.boardLineStrong
                          : theme.boardLine,
                      width: cut
                          ? 2.5
                          : outer || !board.cells.contains(other)
                          ? 1.25
                          : .6,
                    );
                  }

                  return Material(
                    color: selected == cell
                        ? Color.alphaBlend(
                            theme.selected.withValues(alpha: .32),
                            theme.cell,
                          )
                        : cutRegionFill(theme, regions[cell]!),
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
                        child: selected == cell
                            ? Center(
                                child: Icon(
                                  Icons.adjust,
                                  color: theme.selected,
                                  size: (unit * .29).clamp(11.0, 26.0),
                                ),
                              )
                            : null,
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
  String get _ruleKey => switch (widget.mode) {
    GridCutMode.fewest => 'spatialFewestCutsRules',
    GridCutMode.ten => 'spatialTenCutsRules',
    GridCutMode.corners => 'spatialCornerCutsRules',
  };
  String get _rules => L.t(_ruleKey);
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
  bool get _tight => widget.mode == GridCutMode.fewest;
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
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
    });
  }

  Future<void> _pick(int cell) async {
    if (_won) return;
    final selected = _selected;
    final move =
        selected != null && cutNeighbors(_board, selected).contains(cell);
    setState(() {
      if (move) {
        final cut = cutEdge(selected, cell);
        _history.add(_cuts);
        _cuts = {..._cuts};
        if (!_cuts.remove(cut)) _cuts.add(cut);
        _won = gridCutsSolved(widget.mode, _board, _cuts);
      }
      _selected = _won || selected == cell ? null : cell;
    });
    if (!move) return;
    if (_won) {
      await _saveWin();
    } else {
      _completion.editAccepted();
    }
  }

  Future<void> _saveWin() async {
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
      onRules: () => showGameRules(context, title: _title, ruleKey: _ruleKey),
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
        final bounds = _gridBounds(board, _tight);
        final pieceCount = cutRegions(board, _cuts).length;
        return LayoutBuilder(
          builder: (context, constraints) {
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 20) /
                    (bounds.width + (corners ? .9 : 0)),
                math.min(
                  _tight ? 92.0 : double.infinity,
                  (height - 148) / (bounds.height + (corners ? .6 : 0)),
                ),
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
                    tight: _tight,
                    selected: _selected,
                    onPick: _won ? null : _pick,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${L.t('level')} ${index + 1}/${_boards.length} · '
                    '${L.t('spatialCutPieces')} $pieceCount/${board.target}',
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
