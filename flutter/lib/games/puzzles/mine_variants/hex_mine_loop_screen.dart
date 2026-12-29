import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/game_colors.dart';
import '../../../shell/game_play_surface.dart';
import '../../../shell/l10n.dart';
import '../../diogen/modal_course.dart';
import '../../spatial_hub/spatial_hud.dart';
import 'hex_mine_loop.dart';
import '../../diogen/modal_entry.dart';
import '../../spatial_hub/native_lesson.dart';

class HexMineLoopScreen extends StatefulWidget {
  const HexMineLoopScreen({super.key});

  static String get title =>
      L.t('diogenUiPuzzlesMineVariantsHexMineLoopScreenMineSearch');

  @override
  State<HexMineLoopScreen> createState() => _HexMineLoopScreenState();
}

class _HexMineLoopScreenState extends State<HexMineLoopScreen>
    with DiogenModalCourse<HexMineLoopScreen> {
  @override
  String get courseId => 'hex_mine_loop';

  @override
  int get courseLevelCount => HexMineLoop.boards.length;

  @override
  bool get courseBoardSolved => _checked == true;

  @override
  void resetCourseBoard(int index) {
    _board = index;
    _drawLoop = false;
    _mines.clear();
    _loop.clear();
    _checked = null;
  }

  var _board = 0;
  var _drawLoop = false;
  final _mines = <HexCell>{};
  final _loop = <HexEdge>{};
  bool? _checked;

  void _edit(VoidCallback change) => editCourseBoard(() {
    change();
    final board = HexMineLoop.boards[_board];
    // Leave open paths neutral: the player is still drawing.
    _checked = _mines.isNotEmpty && board.isSingleLoop(_loop)
        ? board.solves(_mines, _loop)
        : null;
  });

  @override
  Widget build(BuildContext context) {
    final board = HexMineLoop.boards[_board];
    final theme = Theme.of(context);
    final palette = GamePlaySurface.boardOf(context);
    final check = _checked;
    final game = GameShell(
      title: HexMineLoopScreen.title,
      hud: [spatialLevelHud(_board, courseLevelCount)],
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
        padding: const EdgeInsets.all(12),
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              ChoiceChip(
                selectedColor: palette.selected,
                labelStyle: TextStyle(
                  color: _drawLoop ? palette.onCell : palette.onStrong,
                ),
                avatar: Icon(
                  Icons.flag_outlined,
                  color: _drawLoop ? palette.onCell : palette.onStrong,
                ),
                showCheckmark: false,
                label: Text(
                  '${L.t('diogenUiPuzzlesMineVariantsHexMineLoopScreenMines')} · ${_mines.length}',
                ),
                selected: !_drawLoop,
                onSelected: (_) => setState(() => _drawLoop = false),
              ),
              ChoiceChip(
                key: const Key('hex-mines-edge-mode'),
                selectedColor: palette.selected,
                labelStyle: TextStyle(
                  color: _drawLoop ? palette.onStrong : palette.onCell,
                ),
                avatar: Icon(
                  Icons.timeline,
                  color: _drawLoop ? palette.onStrong : palette.onCell,
                ),
                showCheckmark: false,
                label: Text(
                  '${L.t('diogenUiPuzzlesMineVariantsHexMineLoopScreenEdges')} · ${_loop.length}',
                ),
                selected: _drawLoop,
                onSelected: (_) => setState(() => _drawLoop = true),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final vertices = [
                for (final cell in board.cells) ...HexMineLoop.vertices(cell),
              ];
              final minX = vertices.map((vertex) => vertex.$1).reduce(math.min);
              final maxX = vertices.map((vertex) => vertex.$1).reduce(math.max);
              final minY = vertices.map((vertex) => vertex.$2).reduce(math.min);
              final maxY = vertices.map((vertex) => vertex.$2).reduce(math.max);
              final unit = math.min(
                78.0,
                (constraints.maxWidth - 32) / (maxX - minX),
              );
              final yUnit = unit / math.sqrt(3);
              const margin = 16.0;
              final size = Size(
                (maxX - minX) * unit + margin * 2,
                (maxY - minY) * yUnit + margin * 2,
              );
              Offset position(HexVertex vertex) => Offset(
                (vertex.$1 - minX) * unit + margin,
                (vertex.$2 - minY) * yUnit + margin,
              );
              return Align(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.cellAlt,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: palette.boardLine),
                  ),
                  child: SizedBox.fromSize(
                    size: size,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _LoopPainter(
                              board,
                              palette,
                              position,
                              _loop.toSet(),
                              _mines.toSet(),
                              showEdges: _drawLoop,
                            ),
                          ),
                        ),
                        for (final cell in board.cells)
                          _hotspot(
                            position(HexMineLoop.center(cell)),
                            math.min(46, unit * 1.65),
                            ValueKey('hex-mines-cell-${cell.$1}-${cell.$2}'),
                            _drawLoop || board.clues.containsKey(cell)
                                ? null
                                : () => _edit(() {
                                    if (!_mines.remove(cell)) _mines.add(cell);
                                  }),
                            label: L.f(
                              'diogenUiPuzzlesMineVariantsHexMineLoopScreenCell',
                              {'v0': '${cell.$1}', 'v1': '${cell.$2}'},
                            ),
                            selected: _mines.contains(cell),
                            child: board.clues.containsKey(cell)
                                ? DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: palette.cell,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: palette.boardLineStrong,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: SizedBox.square(
                                      dimension: math.min(36, unit * .9),
                                      child: Center(
                                        child: Text(
                                          '${board.clues[cell]}',
                                          style: theme.textTheme.titleLarge
                                              ?.copyWith(
                                                color: palette.onCell,
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                      ),
                                    ),
                                  )
                                : _mines.contains(cell)
                                ? Icon(
                                    Icons.flag,
                                    color: palette.highlight,
                                    size: 26,
                                  )
                                : null,
                          ),
                        if (_drawLoop)
                          for (final edge in board.edges.keys)
                            _hotspot(
                              (position(edge.$1) + position(edge.$2)) / 2,
                              math.min(28, unit * 0.95),
                              ValueKey(
                                'hex-mines-edge-${edge.$1.$1},${edge.$1.$2}:${edge.$2.$1},${edge.$2.$2}',
                              ),
                              () => _edit(() {
                                if (!_loop.remove(edge)) _loop.add(edge);
                              }),
                              label: L.f(
                                'diogenUiPuzzlesMineVariantsHexMineLoopScreenEdge',
                                {'v0': '${edge.$1}', 'v1': '${edge.$2}'},
                              ),
                              selected: _loop.contains(edge),
                            ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          if (check != null)
            Semantics(
              liveRegion: true,
              child: Text(
                check
                    ? L.t(
                        'diogenUiPuzzlesMineVariantsHexMineLoopScreenLoopAndMinesFound',
                      )
                    : L.t(
                        'diogenUiPuzzlesMineVariantsHexMineLoopScreenCheckTheCluesAndMine',
                      ),
                key: ValueKey(check ? 'hex-mines-solved' : 'hex-mines-improve'),
              ),
            ),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      teaching: DiogenModeTeaching(
        preview: _fitHexMine(
          _HexMineField(board: board, mines: _mines, edges: _loop),
        ),
        lesson: hexMineLoopLesson,
      ),
    );
  }

  Widget _hotspot(
    Offset position,
    double size,
    Key key,
    VoidCallback? onTap, {
    required String label,
    required bool selected,
    Widget? child,
  }) => Positioned(
    left: position.dx - size / 2,
    top: position.dy - size / 2,
    width: size,
    height: size,
    child: Semantics(
      label: label,
      selected: selected,
      button: onTap != null,
      child: GestureDetector(
        key: key,
        behavior: onTap == null
            ? HitTestBehavior.deferToChild
            : HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(child: child),
      ),
    ),
  );
}

class _LoopPainter extends CustomPainter {
  const _LoopPainter(
    this.board,
    this.colors,
    this.position,
    this.selected,
    this.mines, {
    required this.showEdges,
  });

  final HexMineLoop board;
  final GameColors colors;
  final Offset Function(HexVertex) position;
  final Set<HexEdge> selected;
  final Set<HexCell> mines;
  final bool showEdges;

  @override
  void paint(Canvas canvas, Size size) {
    for (final cell in board.cells) {
      final path = Path()
        ..addPolygon(HexMineLoop.vertices(cell).map(position).toList(), true);
      canvas.drawPath(
        path,
        Paint()
          ..color = board.clues.containsKey(cell)
              ? Color.lerp(colors.cell, colors.link, .12)!
              : mines.contains(cell)
              ? Color.lerp(colors.cell, colors.highlight, .22)!
              : colors.cell,
      );
    }
    for (final edge in board.edges.keys) {
      canvas.drawLine(
        position(edge.$1),
        position(edge.$2),
        Paint()
          ..color = colors.boardLine
          ..strokeWidth = 1.8,
      );
      if (showEdges && !selected.contains(edge)) {
        final midpoint = (position(edge.$1) + position(edge.$2)) / 2;
        canvas.drawCircle(
          midpoint,
          2.6,
          Paint()..color = colors.boardLineStrong,
        );
      }
    }
    for (final edge in selected) {
      canvas.drawLine(
        position(edge.$1),
        position(edge.$2),
        Paint()
          ..color = colors.inkPlaced
          ..strokeWidth = 5.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LoopPainter oldDelegate) =>
      oldDelegate.board != board ||
      oldDelegate.colors != colors ||
      oldDelegate.selected != selected ||
      oldDelegate.mines != mines ||
      oldDelegate.showEdges != showEdges;
}

Widget _fitHexMine(Widget field) => FittedBox(
  fit: BoxFit.scaleDown,
  child: SizedBox(width: 320, child: field),
);

NativeSpatialLesson hexMineLoopLesson() {
  final board = HexMineLoop.boards.first;
  final edge = HexMineLoop.cellEdges((0, -1))
      .singleWhere((edge) => board.edges[edge]!.contains((0, 0)));
  return NativeSpatialLesson([
    (
      explanation: L.t('diogenTeachHexMineNeighbor'),
      field: (_, _) => _fitHexMine(
        _HexMineField(board: board, mines: const {(0, 0)}, edges: const {}),
      ),
    ),
    (
      explanation: L.t('diogenTeachHexMineBorder'),
      field: (_, _) => _fitHexMine(
        _HexMineField(board: board, mines: const {(0, 0)}, edges: {edge}),
      ),
    ),
  ]);
}

class _HexMineField extends StatelessWidget {
  const _HexMineField({
    required this.board,
    required this.mines,
    required this.edges,
  });
  final HexMineLoop board;
  final Set<HexCell> mines;
  final Set<HexEdge> edges;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = GamePlaySurface.boardOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final vertices = [
          for (final cell in board.cells) ...HexMineLoop.vertices(cell),
        ];
        final minX = vertices.map((vertex) => vertex.$1).reduce(math.min);
        final maxX = vertices.map((vertex) => vertex.$1).reduce(math.max);
        final minY = vertices.map((vertex) => vertex.$2).reduce(math.min);
        final maxY = vertices.map((vertex) => vertex.$2).reduce(math.max);
        final unit = math.min(
          48.0,
          (constraints.maxWidth - 28) / (maxX - minX),
        );
        final yUnit = unit / math.sqrt(3);
        const margin = 14.0;
        final size = Size(
          (maxX - minX) * unit + 28,
          (maxY - minY) * yUnit + 28,
        );
        Offset position(HexVertex vertex) => Offset(
          (vertex.$1 - minX) * unit + margin,
          (vertex.$2 - minY) * yUnit + margin,
        );
        return Align(
          child: SizedBox.fromSize(
            size: size,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _LoopPainter(
                      board,
                      colors,
                      position,
                      edges,
                      mines,
                      showEdges: edges.isNotEmpty,
                    ),
                  ),
                ),
                for (final cell in board.cells)
                  _hotspot(
                    position(HexMineLoop.center(cell)),
                    math.min(46, unit * 1.65),
                    ValueKey('hex-mines-cell-${cell.$1}-${cell.$2}'),
                    null,
                    label: L.f(
                      'diogenUiPuzzlesMineVariantsHexMineLoopScreenCell',
                      {'v0': '${cell.$1}', 'v1': '${cell.$2}'},
                    ),
                    selected: mines.contains(cell),
                    child: board.clues.containsKey(cell)
                        ? Text(
                            '${board.clues[cell]}',
                            style: theme.textTheme.titleMedium,
                          )
                        : mines.contains(cell)
                        ? Icon(Icons.flag, color: colors.wrong, size: 21)
                        : null,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _hotspot(
    Offset position,
    double size,
    Key key,
    VoidCallback? onTap, {
    required String label,
    required bool selected,
    Widget? child,
  }) => Positioned(
    left: position.dx - size / 2,
    top: position.dy - size / 2,
    width: size,
    height: size,
    child: Semantics(
      label: label,
      selected: selected,
      button: onTap != null,
      child: GestureDetector(
        key: key,
        behavior: onTap == null
            ? HitTestBehavior.deferToChild
            : HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(child: child),
      ),
    ),
  );
}
