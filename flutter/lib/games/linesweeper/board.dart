import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import 'model.dart';

class LinesweeperBoard extends StatelessWidget {
  const LinesweeperBoard({
    super.key,
    required this.puzzle,
    this.path = const [],
    this.closed = false,
    this.showLimits = false,
    this.onTap,
    this.mines = const {},
    this.extraClues = const {},
    this.tapExtraClues = false,
  });

  final LinesweeperPuzzle puzzle;
  final List<int> path;
  final Set<int> mines;
  final Map<int, int> extraClues;
  final bool closed, showLimits, tapExtraClues;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final used = mines.isEmpty ? path.toSet() : mines;
    final clues = {...puzzle.clues, ...extraClues};
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(constraints.maxWidth, constraints.maxHeight);
        final unit = size / puzzle.side;
        return Center(
          child: SizedBox.square(
            dimension: size,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _LoopSurface(puzzle, colors, path, closed),
                ),
                for (final clue in clues.entries)
                  Positioned(
                    left: clue.key % puzzle.side * unit,
                    top: clue.key ~/ puzzle.side * unit,
                    width: unit,
                    height: unit,
                    child: _clue(clue.key, clue.value, used, colors, unit),
                  ),
                for (final cell in mines)
                  Positioned(
                    left: cell % puzzle.side * unit,
                    top: cell ~/ puzzle.side * unit,
                    width: unit,
                    height: unit,
                    child: Icon(
                      Icons.warning_rounded,
                      color: colors.wrongInk,
                      size: unit * .47,
                    ),
                  ),
                if (onTap != null)
                  for (var cell = 0; cell < puzzle.layout.cells.length; cell++)
                    if (!clues.containsKey(cell) ||
                        tapExtraClues && extraClues.containsKey(cell))
                      Positioned(
                        left: cell % puzzle.side * unit,
                        top: cell ~/ puzzle.side * unit,
                        width: unit,
                        height: unit,
                        child: Semantics(
                          button: true,
                          selected: used.contains(cell),
                          label:
                              '${cell ~/ puzzle.side + 1}, ${cell % puzzle.side + 1}',
                          child: GestureDetector(
                            key: ValueKey('linesweeper-cell-$cell'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onTap!(cell),
                          ),
                        ),
                      ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _clue(
    int cell,
    int value,
    Set<int> used,
    GameColors colors,
    double unit,
  ) {
    final visits = puzzle.clueCount(cell, used);
    final wrong = visits > value || showLimits && visits != value;
    return ColoredBox(
      color: wrong
          ? colors.wrongFill
          : extraClues.containsKey(cell)
          ? Color.lerp(colors.cellAlt, colors.highlight, .25)!
          : colors.cellAlt,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$value',
              style: TextStyle(
                color: wrong ? colors.wrongInk : colors.onCell,
                fontSize: unit * .43,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoopSurface extends CustomPainter {
  const _LoopSurface(this.puzzle, this.colors, this.path, this.closed);

  final LinesweeperPuzzle puzzle;
  final GameColors colors;
  final List<int> path;
  final bool closed;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / puzzle.side;
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.cell);
    final grid = Paint()..color = colors.boardLine;
    for (var at = 0; at <= puzzle.side; at++) {
      final offset = at * unit;
      canvas.drawLine(Offset(offset, 0), Offset(offset, size.height), grid);
      canvas.drawLine(Offset(0, offset), Offset(size.width, offset), grid);
    }
    if (path.isEmpty) return;
    Offset center(int cell) => Offset(
      (cell % puzzle.side + .5) * unit,
      (cell ~/ puzzle.side + .5) * unit,
    );
    final first = center(path.first);
    final trace = Path()..moveTo(first.dx, first.dy);
    for (final cell in path.skip(1)) {
      final point = center(cell);
      trace.lineTo(point.dx, point.dy);
    }
    if (closed) trace.close();
    final ink = closed ? colors.correct : colors.selected;
    canvas.drawPath(
      trace,
      Paint()
        ..color = ink
        ..strokeWidth = unit * .12
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(first, unit * .14, Paint()..color = ink);
    if (!closed && path.length > 1) {
      canvas.drawCircle(center(path.last), unit * .085, Paint()..color = ink);
    }
  }

  @override
  bool shouldRepaint(_LoopSurface old) =>
      old.puzzle != puzzle ||
      old.colors != colors ||
      old.path != path ||
      old.closed != closed;
}
