import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../diogen/modal_course.dart';
import 'hex_mine_loop.dart';

class HexMineLoopScreen extends StatefulWidget {
  const HexMineLoopScreen({super.key});

  static String get title =>
      L.t('diogenUiPuzzlesMineVariantsHexMineLoopScreenMineSearch');

  @override
  State<HexMineLoopScreen> createState() => _HexMineLoopScreenState();
}

class _HexMineLoopScreenState extends State<HexMineLoopScreen> with DiogenModalCourse<HexMineLoopScreen> {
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
    _checked = null;
  });

  @override
  Widget build(BuildContext context) {
    final board = HexMineLoop.boards[_board];
    final theme = Theme.of(context);
    final check = _checked;
    final game = GameShell(
      title: HexMineLoopScreen.title,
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
            L.t(
              'diogenUiPuzzlesMineVariantsHexMineLoopScreenEachClueCountsBothAdjacent',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(
                  L.t('diogenUiPuzzlesMineVariantsHexMineLoopScreenMines'),
                ),
                selected: !_drawLoop,
                onSelected: (_) => setState(() => _drawLoop = false),
              ),
              ChoiceChip(
                key: const Key('hex-mines-edge-mode'),
                label: Text(
                  L.t('diogenUiPuzzlesMineVariantsHexMineLoopScreenEdges'),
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
                            theme.colorScheme,
                            position,
                            _loop.toSet(),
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
                              ? Text(
                                  '${board.clues[cell]}',
                                  style: theme.textTheme.titleMedium,
                                )
                              : _mines.contains(cell)
                              ? Icon(
                                  Icons.flag,
                                  color: theme.colorScheme.error,
                                  size: 21,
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
              );
            },
          ),
          Text(
            '${L.t('diogenUiPuzzlesMineVariantsHexMineLoopScreenMines')} ${_mines.length}   ·   ${L.t('diogenUiPuzzlesMineVariantsHexMineLoopScreenEdges')} ${_loop.length}',
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('hex-mines-check'),
            onPressed: _mines.isEmpty || _loop.isEmpty
                ? null
                : () => editCourseBoard(() => _checked = board.solves(_mines, _loop)),
            child: Text(
              L.t('check'),
            ),
          ),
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
    return courseShell(context, game);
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
  const _LoopPainter(this.board, this.colors, this.position, this.selected);

  final HexMineLoop board;
  final ColorScheme colors;
  final Offset Function(HexVertex) position;
  final Set<HexEdge> selected;

  @override
  void paint(Canvas canvas, Size size) {
    for (final cell in board.cells) {
      final path = Path()
        ..addPolygon(HexMineLoop.vertices(cell).map(position).toList(), true);
      canvas.drawPath(
        path,
        Paint()
          ..color = board.clues.containsKey(cell)
              ? colors.surfaceContainerHighest
              : colors.surfaceContainerLow,
      );
    }
    for (final edge in board.edges.keys) {
      canvas.drawLine(
        position(edge.$1),
        position(edge.$2),
        Paint()
          ..color = colors.outlineVariant
          ..strokeWidth = 1.25,
      );
    }
    for (final edge in selected) {
      canvas.drawLine(
        position(edge.$1),
        position(edge.$2),
        Paint()
          ..color = colors.primary
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LoopPainter oldDelegate) =>
      oldDelegate.board != board ||
      oldDelegate.colors != colors ||
      oldDelegate.selected != selected;
}
