import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import 'model.dart';

class DartsBoard extends StatelessWidget {
  const DartsBoard({
    super.key,
    required this.puzzle,
    required this.marks,
    this.onTap,
  });

  final DartsPuzzle puzzle;
  final List<int> marks;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = math.min(box.maxWidth, box.maxHeight);
        final geometry = _DartGeometry(size, puzzle.rings);
        return Center(
          child: SizedBox.square(
            dimension: size,
            child: GestureDetector(
              onTapUp: onTap == null
                  ? null
                  : (event) {
                      final index = geometry.hit(event.localPosition);
                      if (index != null) onTap!(index);
                    },
              child: CustomPaint(
                painter: _DartFace(
                  geometry,
                  colors,
                  marks,
                  mistake: puzzle.complete(marks) && !puzzle.won(marks),
                ),
                child: Stack(
                  children: [
                    for (final (index, value) in puzzle.spots.indexed)
                      _label(index, value, geometry, colors),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _label(
    int index,
    int value,
    _DartGeometry geometry,
    GameColors colors,
  ) {
    final point = geometry.centerOf(index);
    final chosen = marks[index] == 1;
    final mistake = chosen && puzzle.complete(marks) && !puzzle.won(marks);
    final leg = geometry.radius * .41;
    return Positioned(
      left: point.dx - leg / 2,
      top: point.dy - leg / 2,
      width: leg,
      height: leg,
      child: Semantics(
        key: ValueKey('darts-spot-$index'),
        label: '$value',
        selected: chosen,
        button: onTap != null,
        onTap: onTap == null ? null : () => onTap!(index),
        excludeSemantics: true,
        child: IgnorePointer(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$value',
                style: TextStyle(
                  color: mistake
                      ? colors.wrongInk
                      : chosen
                      ? colors.onStrong
                      : colors.onCell,
                  fontWeight: FontWeight.w800,
                  fontSize: geometry.radius * .19,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DartGeometry {
  const _DartGeometry(this.size, this.rings);

  static const bull = .24;
  static const quadrant = math.pi / 2;

  final double size;
  final int rings;

  double get radius => size / 2 - 2;
  Offset get center => Offset(size / 2, size / 2);
  double get step => (1 - bull) / rings;
  Rect circle(double proportion) =>
      Rect.fromCircle(center: center, radius: radius * proportion);

  Offset centerOf(int index) {
    if (index == 0) return center;
    final (ring, sector) = ((index - 1) ~/ 4, (index - 1) % 4);
    return center +
        Offset.fromDirection(
          (sector + .5) * quadrant,
          radius * (bull + (ring + .5) * step),
        );
  }

  int? hit(Offset point) {
    final vector = point - center;
    final distance = vector.distance / radius;
    if (distance > 1) return null;
    if (distance <= bull) return 0;
    final angle = (vector.direction + 2 * math.pi) % (2 * math.pi);
    final ring = ((distance - bull) / step).floor().clamp(0, rings - 1);
    return 1 + ring * 4 + (angle / quadrant).floor();
  }

  Path patch(int index) {
    if (index == 0) return Path()..addOval(circle(bull));
    final (ring, sector) = ((index - 1) ~/ 4, (index - 1) % 4);
    final inner = bull + ring * step;
    final outer = inner + step;
    final angle = sector * quadrant;
    return Path()
      ..arcTo(circle(outer), angle, quadrant, true)
      ..arcTo(circle(inner), angle + quadrant, -quadrant, false)
      ..close();
  }
}

class _DartFace extends CustomPainter {
  const _DartFace(
    this.geometry,
    this.colors,
    this.marks, {
    required this.mistake,
  });

  final _DartGeometry geometry;
  final GameColors colors;
  final List<int> marks;
  final bool mistake;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    final line = Paint()
      ..color = colors.boardLineStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final (index, mark) in marks.indexed) {
      final shape = geometry.patch(index);
      fill.color = mark == 1
          ? (mistake ? colors.wrongFill : colors.selected)
          : index.isEven
          ? colors.cell
          : colors.cellAlt;
      canvas.drawPath(shape, fill);
      canvas.drawPath(shape, line);
    }
  }

  @override
  bool shouldRepaint(_DartFace oldDelegate) =>
      oldDelegate.geometry != geometry ||
      oldDelegate.colors != colors ||
      oldDelegate.marks != marks ||
      oldDelegate.mistake != mistake;
}
