import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import 'model.dart';

class ClimbersBoard extends StatelessWidget {
  const ClimbersBoard({
    super.key,
    required this.deal,
    required this.paths,
    this.selected,
    this.rejected,
    this.onCell,
  });

  final ClimbersDeal deal;
  final List<List<int>> paths;
  final int? selected;
  final int? rejected;
  final ValueChanged<int>? onCell;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final number = <int, int>{
      for (final (path, cells) in paths.indexed)
        for (final cell in cells) cell: path,
    };
    final levels = deal.height;
    Color routeColor(int path) => Color.lerp(
      colors.boardLineStrong,
      path.isEven ? colors.selected : colors.correct,
      .35 + .13 * (path % 3),
    )!;
    return LayoutBuilder(
      builder: (_, bounds) {
        final side = math.min(bounds.maxWidth, bounds.maxHeight);
        final unit = side / levels;
        Offset center(int index) {
          final cell = deal.cells[index];
          return Offset(
            ((levels - cell.row) / 2 + cell.column) * unit,
            (cell.row + .5) * unit,
          );
        }

        return Center(
          child: SizedBox.square(
            dimension: side,
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _RouteLines(
                        lines: [
                          for (final path in paths) path.map(center).toList(),
                        ],
                        colors: [
                          for (var i = 0; i < paths.length; i++) routeColor(i),
                        ],
                        thickness: unit * .13,
                      ),
                    ),
                  ),
                ),
                for (final (i, cell) in deal.cells.indexed)
                  Positioned(
                    left: center(i).dx - unit * .405,
                    top: center(i).dy - unit * .405,
                    width: unit * .81,
                    height: unit * .81,
                    child: Builder(
                      builder: (_) {
                        final path = number[i];
                        final picked = path != null && path == selected;
                        final transferred = cell.row < deal.sideLetters.length;
                        final tint = i == rejected
                            ? colors.wrongFill
                            : path != null
                            ? Color.lerp(
                                colors.cell,
                                routeColor(path),
                                picked ? .35 : .18,
                              )!
                            : transferred
                            ? colors.cellAlt
                            : colors.cell;
                        return Material(
                          color: tint,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(unit * .1),
                            side: BorderSide(
                              color: path == null
                                  ? colors.boardLine
                                  : routeColor(path),
                              width: picked ? 2 : 1,
                            ),
                          ),
                          child: InkWell(
                            key: ValueKey('pyramid-climber-cell-$i'),
                            onTap: onCell == null ? null : () => onCell!(i),
                            child: Stack(
                              children: [
                                Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      cell.letter,
                                      style: TextStyle(
                                        color: colors.onCell,
                                        fontSize: unit * .5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                if (path != null)
                                  Positioned(
                                    right: unit * .045,
                                    bottom: unit * .025,
                                    child: Text(
                                      '${path + 1}',
                                      style: TextStyle(
                                        color: colors.onCell,
                                        fontSize: unit * .24,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RouteLines extends CustomPainter {
  _RouteLines({
    required this.lines,
    required this.colors,
    required this.thickness,
  });
  final List<List<Offset>> lines;
  final List<Color> colors;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, centers) in lines.indexed) {
      final paint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = thickness
        ..color = colors[i];
      for (var k = 1; k < centers.length; k++) {
        canvas.drawLine(centers[k - 1], centers[k], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RouteLines oldDelegate) =>
      lines != oldDelegate.lines ||
      colors != oldDelegate.colors ||
      thickness != oldDelegate.thickness;
}
