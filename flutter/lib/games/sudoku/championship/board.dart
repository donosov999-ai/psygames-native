import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shell/game_colors.dart';
import '../../../shell/game_play_surface.dart';
import '../../../shell/l10n.dart';
import '../marks.dart';
import 'puzzle.dart';

class ChampionshipBoard extends StatelessWidget {
  const ChampionshipBoard({
    super.key,
    required this.puzzle,
    required this.values,
    required this.notes,
    required this.selected,
    required this.grid,
    required this.onCell,
    required this.onGrid,
  });

  final ChampionshipPuzzle puzzle;
  final List<int> values;
  final List<int> notes;
  final int selected;
  final int grid;
  final ValueChanged<int> onCell;
  final ValueChanged<int> onGrid;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final conflicts = puzzle.conflicts(values);
    final selectedIsland = puzzle.islands
        .where((island) => island.contains(selected))
        .firstOrNull;
    final perimeter =
        selectedIsland?.expand(orthogonalNeighbors).toSet() ?? <int>{};
    if (selectedIsland != null) perimeter.removeAll(selectedIsland);
    Color background(int cell) {
      if (conflicts.contains(cell)) return colors.wrongFill;
      if (cell == selected) return colors.selected;
      if (selected >= 0 &&
          ((puzzle.variant == ChampionshipVariant.linked &&
                  cell % 36 == selected % 36) ||
              puzzle.peers[selected].contains(cell) ||
              (selectedIsland?.contains(cell) ?? false))) {
        return Color.lerp(colors.cell, colors.selected, .16)!;
      }
      if (perimeter.contains(cell)) {
        return Color.lerp(colors.cell, colors.highlight, .24)!;
      }
      if (puzzle.islands.any((island) => island.contains(cell))) {
        return Color.lerp(colors.cell, colors.link, .13)!;
      }
      if (puzzle.variant == ChampionshipVariant.flower && cell ~/ 7 % 2 == 0) {
        return colors.cellAlt;
      }
      return colors.cell;
    }

    Color? foreground(int cell) => conflicts.contains(cell)
        ? colors.wrongInk
        : cell == selected
        ? colors.onStrong
        : null;

    return LayoutBuilder(
      builder: (context, box) {
        if (puzzle.variant == ChampionshipVariant.flower) {
          final radius = math
              .min(box.maxWidth / 14, (box.maxHeight - 4) / 14)
              .clamp(4.0, 60.0);
          return Center(child: _flower(radius, colors, background, foreground));
        }
        if (puzzle.variant == ChampionshipVariant.polyomino) {
          final side = math.min(box.maxWidth, box.maxHeight);
          return Center(
            child: _square(0, 9, side, colors, background, foreground),
          );
        }
        final mini = math.min(box.maxWidth / 3.7, box.maxHeight * .22);
        final main = math.min(
          box.maxWidth,
          math.max(1.0, box.maxHeight - mini - 42),
        );
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var board = 0; board < 3; board++)
                    Semantics(
                      button: true,
                      selected: board == grid,
                      label: switch (board) {
                        0 => L.t('sudokuLinkedLeft'),
                        1 => L.t('sudokuLinkedCenter'),
                        _ => L.t('sudokuLinkedRight'),
                      },
                      child: GestureDetector(
                        key: Key('championship-grid-$board'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onGrid(board),
                        child: Column(
                          children: [
                            Text(
                              switch (board) {
                                0 => '−1',
                                1 => L.t('sudokuLinkedCenter'),
                                _ => '+1',
                              },
                              style: TextStyle(
                                fontWeight: board == grid
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            IgnorePointer(
                              child: ExcludeSemantics(
                                child: _square(
                                  board * 36,
                                  6,
                                  mini,
                                  colors,
                                  background,
                                  foreground,
                                  miniature: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _square(grid * 36, 6, main, colors, background, foreground),
            ],
          ),
        );
      },
    );
  }

  Widget _square(
    int offset,
    int n,
    double side,
    GameColors colors,
    Color Function(int) background,
    Color? Function(int) foreground, {
    bool miniature = false,
  }) {
    final unit = side / n;
    return SizedBox.square(
      dimension: side,
      child: Column(
        children: [
          for (var row = 0; row < n; row++)
            Row(
              children: [
                for (var column = 0; column < n; column++)
                  _squareCell(
                    offset + row * n + column,
                    n,
                    row,
                    column,
                    unit,
                    colors,
                    background,
                    foreground,
                    miniature,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _squareCell(
    int cell,
    int n,
    int row,
    int col,
    double unit,
    GameColors colors,
    Color Function(int) background,
    Color? Function(int) foreground,
    bool miniature,
  ) {
    final local = cell % 36;
    final left = n == 6 && cell < 36 && puzzle.leftMask[local];
    final right = n == 6 && cell >= 72 && puzzle.rightMask[local];
    final island = puzzle.islands
        .where((group) => group.contains(cell))
        .firstOrNull;
    BorderSide edge(int neighbor, {required bool block, bool outside = false}) {
      if (island != null && (outside || !island.contains(neighbor))) {
        return BorderSide(color: colors.link, width: miniature ? .8 : 1.8);
      }
      return BorderSide(
        color: block ? colors.boardLineStrong : colors.boardLine,
        width: block ? 1.6 : .45,
      );
    }

    final border = Border(
      left: edge(cell - 1, block: col % 3 == 0, outside: col == 0),
      top: edge(
        cell - n,
        block: row % (n == 6 ? 2 : 3) == 0,
        outside: row == 0,
      ),
      right: col == n - 1 || (island != null && !island.contains(cell + 1))
          ? edge(cell + 1, block: true, outside: col == n - 1)
          : BorderSide.none,
      bottom: row == n - 1 || (island != null && !island.contains(cell + n))
          ? edge(cell + n, block: true, outside: row == n - 1)
          : BorderSide.none,
    );
    final body = SizedBox.square(
      dimension: unit,
      child: DecoratedBox(
        decoration: BoxDecoration(color: background(cell), border: border),
        child: Stack(
          alignment: Alignment.center,
          children: [
            _number(cell, unit, colors, foreground(cell)),
            if (left || right)
              Positioned(
                top: 1,
                left: 2,
                child: Text(
                  miniature
                      ? '•'
                      : left
                      ? '−'
                      : '+',
                  style: TextStyle(
                    fontSize: unit * .27,
                    fontWeight: FontWeight.bold,
                    color: foreground(cell) ?? colors.inkPlaced,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (miniature) return body;
    return _tap(
      cell,
      body,
      marker: left
          ? '−1'
          : right
          ? '+1'
          : '',
    );
  }

  Widget _number(int cell, double unit, GameColors colors, Color? foreground) {
    final value = values[cell];
    final hints = pencilDigits(notes[cell], max: puzzle.digits);
    return Text(
      value == 0 ? hints.join(' ') : '$value',
      maxLines: 2,
      textAlign: TextAlign.center,
      style: TextStyle(
        height: 1,
        fontSize: unit * (value == 0 ? .23 : .57),
        color:
            foreground ??
            (puzzle.givens[cell] != 0
                ? colors.onCell
                : value == 0
                ? colors.notesInk
                : colors.inkPlaced),
        fontWeight: puzzle.givens[cell] != 0
            ? FontWeight.w700
            : FontWeight.w500,
      ),
    );
  }

  Widget _tap(int cell, Widget child, {String marker = ''}) => Semantics(
    button: true,
    selected: cell == selected,
    label:
        L.f('sudokuChampionshipCell', {
          'n': '${cell + 1}',
          'value': values[cell] == 0 ? '–' : '${values[cell]}',
        }) +
        (marker.isEmpty ? '' : ' $marker'),
    onTap: () => onCell(cell),
    child: ExcludeSemantics(
      child: GestureDetector(
        key: Key('championship-cell-$cell'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onCell(cell),
        child: child,
      ),
    ),
  );

  Widget _flower(
    double radius,
    GameColors colors,
    Color Function(int) background,
    Color? Function(int) foreground,
  ) {
    final halfWidth = radius * math.sqrt(3) / 2;
    final centers = [
      for (final cell in flowerCells)
        Offset((cell.q + cell.r / 2) * halfWidth * 2, cell.r * radius * 1.5),
    ];
    final origin = Offset(
      centers.map((p) => p.dx).reduce(math.min) - halfWidth - 1,
      centers.map((p) => p.dy).reduce(math.min) - radius - 1,
    );
    final bounds = Size(
      centers.map((p) => p.dx).reduce(math.max) + halfWidth - origin.dx + 1,
      centers.map((p) => p.dy).reduce(math.max) + radius - origin.dy + 1,
    );
    final positions = centers.map((p) => p - origin).toList();
    return SizedBox.fromSize(
      size: bounds,
      child: Stack(
        children: [
          for (final (cell, at) in positions.indexed)
            Positioned(
              left: at.dx - halfWidth,
              top: at.dy - radius,
              width: halfWidth * 2,
              height: radius * 2,
              child: ClipPath(
                clipper: const _HexClip(),
                child: _tap(
                  cell,
                  ColoredBox(
                    color: background(cell),
                    child: Center(
                      child: _number(
                        cell,
                        radius * 1.6,
                        colors,
                        foreground(cell),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _FlowerBorders(positions, radius, colors.boardLine),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

List<Offset> _hexVertices(Size size) => [
  Offset(size.width / 2, 0),
  Offset(size.width, size.height / 4),
  Offset(size.width, size.height * 3 / 4),
  Offset(size.width / 2, size.height),
  Offset(0, size.height * 3 / 4),
  Offset(0, size.height / 4),
];

class _HexClip extends CustomClipper<Path> {
  const _HexClip();
  @override
  Path getClip(Size size) => Path()..addPolygon(_hexVertices(size), true);
  @override
  bool shouldReclip(_HexClip oldClipper) => false;
}

class _FlowerBorders extends CustomPainter {
  const _FlowerBorders(this.centers, this.radius, this.color);
  final List<Offset> centers;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final halfWidth = radius * math.sqrt(3) / 2;
    final vertices = _hexVertices(Size(halfWidth * 2, radius * 2));
    final pen = Paint()..color = color;
    for (final (i, center) in centers.indexed) {
      final p = flowerCells[i];
      final upperLeft = center - Offset(halfWidth, radius);
      for (var edge = 0; edge < 6; edge++) {
        final delta = hexNeighbors[(edge + 5) % 6];
        final other = flowerCellIndex[(q: p.q + delta.q, r: p.r + delta.r)];
        if (other != null && other < i) continue;
        pen.strokeWidth = other == null || other ~/ 7 != i ~/ 7 ? 2.15 : .65;
        canvas.drawLine(
          upperLeft + vertices[edge],
          upperLeft + vertices[(edge + 1) % 6],
          pen,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FlowerBorders oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.color != color;
}
