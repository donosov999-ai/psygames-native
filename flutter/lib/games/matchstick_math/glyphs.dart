import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import 'model.dart';

class MatchGlyphs extends StatelessWidget {
  const MatchGlyphs({super.key, required this.symbols, this.sequence});

  final Map<String, List<MatchStroke>> symbols;
  final String? sequence;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Wrap(
        spacing: sequence == null ? 6 : 4,
        runSpacing: 4,
        children: [
          for (final symbol in sequence?.split('') ?? symbols.keys)
            Semantics(
              label: '$symbol: ${symbols[symbol]!.length}',
              excludeSemantics: true,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: sequence == null ? 5 : 3,
                  vertical: 3,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomPaint(
                      size: Size(
                        sequence == null ? 24 : 25,
                        sequence == null ? 36 : 39,
                      ),
                      painter: _MatchGlyphPainter(symbols[symbol]!, colors),
                    ),
                    if (sequence == null) ...[
                      const SizedBox(height: 4),
                      Text('$symbol · ${symbols[symbol]!.length}'),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MatchGlyphPainter extends CustomPainter {
  const _MatchGlyphPainter(this.strokes, this.roles);

  final List<MatchStroke> strokes;
  final GameColors roles;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x1, y1, x2, y2) in strokes) {
      final start = Offset(
        2 + x1 * (size.width - 4),
        2 + y1 * (size.height - 4),
      );
      final end = Offset(2 + x2 * (size.width - 4), 2 + y2 * (size.height - 4));
      final gap = (end - start) * .085;
      drawWoodenMatch(canvas, start + gap, end - gap, 2.6, roles);
    }
  }

  @override
  bool shouldRepaint(_MatchGlyphPainter oldDelegate) =>
      oldDelegate.strokes != strokes || oldDelegate.roles != roles;
}

void drawWoodenMatch(
  Canvas canvas,
  Offset from,
  Offset to,
  double width,
  GameColors roles, {
  bool active = false,
}) {
  final direction = to - from;
  final length = direction.distance;
  if (length <= 0) return;
  final along = direction / length;
  final across = Offset(-along.dy, along.dx);
  final outline = Color.lerp(StonePuzzlePalette.pitEdge, roles.onCell, .26)!;
  final wood = Color.lerp(roles.cell, roles.reward, .58)!;
  final paint = Paint()..strokeCap = StrokeCap.round;
  canvas.drawLine(
    from,
    to,
    paint
      ..color = outline
      ..strokeWidth = width * 1.21,
  );
  canvas.drawLine(
    from,
    to,
    paint
      ..color = wood
      ..strokeWidth = width,
  );
  final light = across * (-width * .19);
  canvas.drawLine(
    from + light,
    to - along * width + light,
    paint
      ..color = roles.cell.withValues(alpha: .72)
      ..strokeWidth = width * .20,
  );
  canvas.drawCircle(to, width * .76, paint..color = outline);
  canvas.drawCircle(
    to,
    width * .62,
    paint..color = active ? roles.selected : roles.wrong,
  );
  canvas.drawCircle(
    to + light,
    width * .20,
    paint..color = roles.cell.withValues(alpha: .78),
  );
}

class MatchSlotPainter extends CustomPainter {
  const MatchSlotPainter(
    this.roles, {
    required this.vertical,
    required this.occupied,
    required this.selected,
    required this.available,
  });

  final GameColors roles;
  final bool vertical, occupied, selected, available;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final breadth = vertical ? size.width : size.height;
    final width = (breadth * .26).clamp(2.6, 7.0);
    final extent = (vertical ? size.height : size.width) * .39;
    final axis = vertical ? Offset(0, extent) : Offset(extent, 0);
    if (selected || available) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center,
            width: size.width - 1,
            height: size.height - 1,
          ),
          const Radius.circular(7),
        ),
        Paint()..color = roles.selected.withValues(alpha: selected ? .21 : .10),
      );
    }
    if (occupied) {
      drawWoodenMatch(
        canvas,
        center - axis,
        center + axis,
        width,
        roles,
        active: selected,
      );
    } else {
      final paint = Paint()
        ..color = available ? roles.selected : roles.boardLine;
      for (final x in [-.85, -.42, 0.0, .42, .85]) {
        canvas.drawCircle(center + axis * x, available ? 1.5 : 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(MatchSlotPainter old) =>
      old.roles != roles ||
      old.vertical != vertical ||
      old.occupied != occupied ||
      old.selected != selected ||
      old.available != available;
}
