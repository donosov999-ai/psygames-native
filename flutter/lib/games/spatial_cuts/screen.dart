import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/course.dart';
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
  bool _wrong = false;
  GridCutBoard get _board => _boards[_index!];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_ladder.level - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _ladder.startIndependentAttempt();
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
    await _ladder.win(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: _rules,
    prepare: (level) => _start(level - 1),
    game: _game(context),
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
        final theme = Theme.of(context).colorScheme;
        final colors = [
          theme.primaryContainer,
          theme.secondaryContainer,
          theme.tertiaryContainer,
          theme.errorContainer,
        ];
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
                  if (corners)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final (pieces, angles) in board.columns)
                          SizedBox(
                            width: unit,
                            child: Text(
                              '$pieces/$angles',
                              textAlign: TextAlign.center,
                            ),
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
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: board.width,
                              ),
                          itemCount: board.width * board.height,
                          itemBuilder: (context, cell) {
                            if (!board.cells.contains(cell)) {
                              return const SizedBox.shrink();
                            }
                            BorderSide edge(int next, bool outer) {
                              final cut =
                                  !outer && _cuts.contains(cutEdge(cell, next));
                              return BorderSide(
                                color:
                                    cut || outer || !board.cells.contains(next)
                                    ? theme.onSurface
                                    : theme.outlineVariant,
                                width: cut ? 2.5 : .5,
                              );
                            }

                            return Material(
                              color: _selected == cell
                                  ? theme.inversePrimary
                                  : colors[region[cell]! % colors.length],
                              child: InkWell(
                                key: ValueKey('spatial-cut-$cell'),
                                onTap: _won ? null : () => _pick(cell),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    border: Border(
                                      left: edge(
                                        cell - 1,
                                        cell % board.width == 0,
                                      ),
                                      right: edge(
                                        cell + 1,
                                        cell % board.width == board.width - 1,
                                      ),
                                      top: edge(
                                        cell - board.width,
                                        cell < board.width,
                                      ),
                                      bottom: edge(
                                        cell + board.width,
                                        cell >=
                                            board.width * (board.height - 1),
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
                            for (final (pieces, angles) in board.rows)
                              SizedBox(
                                height: unit,
                                width: unit * .9,
                                child: Center(child: Text('$pieces/$angles')),
                              ),
                          ],
                        ),
                    ],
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
                      child: Text(L.t('spatialPuzzleCheck')),
                    ),
                  if (_settled)
                    TextButton(
                      onPressed: () => _start(
                        index == _boards.length - 1 ? index : index + 1,
                      ),
                      child: Text(
                        L.t(
                          index == _boards.length - 1 ? 'retry' : 'nextLabel',
                        ),
                      ),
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
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}
