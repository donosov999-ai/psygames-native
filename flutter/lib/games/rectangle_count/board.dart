import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import 'model.dart';

class RectangleCountBoard extends StatelessWidget {
  const RectangleCountBoard({super.key, required this.figure, this.highlight});

  final RectangleFigure figure;
  final GridRectangle? highlight;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final cell = math.min(
          box.maxWidth / (figure.width + .5),
          box.maxHeight / (figure.height + .5),
        );
        if (cell <= 0 || !cell.isFinite) return const SizedBox.shrink();
        return Center(
          child: SizedBox(
            width: cell * (figure.width + .5),
            height: cell * (figure.height + .5),
            child: CustomPaint(
              painter: _FigurePainter(
                figure: figure,
                highlight: highlight,
                cell: cell,
                line: colors.onCell,
                fill: colors.cell,
                selected: colors.selected,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FigurePainter extends CustomPainter {
  const _FigurePainter({
    required this.figure,
    required this.highlight,
    required this.cell,
    required this.line,
    required this.fill,
    required this.selected,
  });

  final RectangleFigure figure;
  final GridRectangle? highlight;
  final double cell;
  final Color line, fill, selected;

  Offset point(int row, int column) =>
      Offset((column + .25) * cell, (row + .25) * cell);

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()..color = fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(cell * .22)),
      background,
    );
    if (highlight case final area?) {
      canvas.drawRect(
        Rect.fromPoints(
          point(area.top, area.left),
          point(area.bottom, area.right),
        ),
        Paint()..color = selected.withValues(alpha: .32),
      );
    }
    final ink = Paint()
      ..color = line
      ..strokeWidth = (cell * .055).clamp(1.5, 4)
      ..strokeCap = StrokeCap.round;
    for (final edge in figure.horizontal) {
      canvas.drawLine(
        point(edge.row, edge.column),
        point(edge.row, edge.column + 1),
        ink,
      );
    }
    for (final edge in figure.vertical) {
      canvas.drawLine(
        point(edge.row, edge.column),
        point(edge.row + 1, edge.column),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      old.figure != figure ||
      old.highlight != highlight ||
      old.cell != cell ||
      old.line != line ||
      old.fill != fill ||
      old.selected != selected;
}
