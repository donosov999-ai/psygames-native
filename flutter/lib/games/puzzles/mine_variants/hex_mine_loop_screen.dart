import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import 'hex_mine_loop.dart';

String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

class HexMineLoopScreen extends StatefulWidget {
  const HexMineLoopScreen({super.key});

  static String get title => _label('Поиск мин', 'Mine search');

  @override
  State<HexMineLoopScreen> createState() => _HexMineLoopScreenState();
}

class _HexMineLoopScreenState extends State<HexMineLoopScreen> {
  var _board = 0;
  var _drawLoop = false;
  final _mines = <HexCell>{};
  final _loop = <HexEdge>{};
  bool? _checked;

  void _edit(VoidCallback change) => setState(() {
    change();
    _checked = null;
  });

  @override
  Widget build(BuildContext context) {
    final board = HexMineLoop.boards[_board];
    final theme = Theme.of(context);
    final check = _checked;
    return GameShell(
      title: HexMineLoopScreen.title,
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < HexMineLoop.boards.length; i++)
                ChoiceChip(
                  key: ValueKey('hex-mines-stage-$i'),
                  label: Text('${_label('Поле', 'Board')} ${i + 1}'),
                  selected: _board == i,
                  onSelected: (selected) {
                    if (!selected) return;
                    _edit(() {
                      _board = i;
                      _drawLoop = false;
                      _mines.clear();
                      _loop.clear();
                    });
                  },
                ),
            ],
          ),
          Text(
            _label(
              'Каждая подсказка считает и соседние мины, и рёбра линии вокруг своей соты. Построй один замкнутый контур. Внутри него и снаружи должно быть поровну мин.',
              'Each clue counts both adjacent mines and loop edges around its hex. Draw one closed loop with equal numbers of mines inside and outside.',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(_label('Мины', 'Mines')),
                selected: !_drawLoop,
                onSelected: (_) => setState(() => _drawLoop = false),
              ),
              ChoiceChip(
                key: const Key('hex-mines-edge-mode'),
                label: Text(_label('Рёбра', 'Edges')),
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
                          label: _label(
                            'Сота ${cell.$1}, ${cell.$2}',
                            'Cell ${cell.$1}, ${cell.$2}',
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
                            label: _label(
                              'Ребро ${edge.$1} — ${edge.$2}',
                              'Edge ${edge.$1} — ${edge.$2}',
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
            '${_label('Мины', 'Mines')} ${_mines.length}   ·   ${_label('Рёбра', 'Edges')} ${_loop.length}',
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('hex-mines-check'),
            onPressed: _mines.isEmpty || _loop.isEmpty
                ? null
                : () => setState(() => _checked = board.solves(_mines, _loop)),
            child: Text(_label('Проверить', 'Check')),
          ),
          if (check != null)
            Semantics(
              liveRegion: true,
              child: Text(
                check
                    ? _label('Контур и мины найдены', 'Loop and mines found')
                    : _label(
                        'Проверь подсказки и баланс мин',
                        'Check the clues and mine balance',
                      ),
                key: ValueKey(check ? 'hex-mines-solved' : 'hex-mines-improve'),
              ),
            ),
        ],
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
