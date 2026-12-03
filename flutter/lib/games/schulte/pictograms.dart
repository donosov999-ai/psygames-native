import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The Schulte set is drawn locally: IDs are stable and never depend on OS emoji.
class SchultePictogram extends StatelessWidget {
  const SchultePictogram({
    super.key,
    required this.id,
    required this.size,
    required this.label,
  });
  final int id;
  final double size;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: CustomPaint(
      size: Size.square(size),
      painter: _PictogramPainter(
        id,
        IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
}

class _PictogramPainter extends CustomPainter {
  const _PictogramPainter(this.id, this.color);
  final int id;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32, size.height / 32);
    final ink = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void line(double x, double y, double x2, double y2) =>
        canvas.drawLine(Offset(x, y), Offset(x2, y2), ink);
    void circle(double x, double y, double r) =>
        canvas.drawCircle(Offset(x, y), r, ink);
    void box(double x, double y, double w, double h, [double radius = 1]) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(radius),
          ),
          ink,
        );
    void path(List<Offset> pts, {bool close = false}) {
      final p = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final pt in pts.skip(1)) {
        p.lineTo(pt.dx, pt.dy);
      }
      if (close) p.close();
      canvas.drawPath(p, ink);
    }

    void arc(
      double x,
      double y,
      double w,
      double h,
      double start,
      double sweep,
    ) => canvas.drawArc(Rect.fromLTWH(x, y, w, h), start, sweep, false, ink);
    switch (id) {
      case 0: // house
        path([const Offset(3, 14), const Offset(16, 3), const Offset(29, 14)]);
        path([
          const Offset(6, 13),
          const Offset(6, 28),
          const Offset(26, 28),
          const Offset(26, 13),
        ]);
        box(13, 19, 6, 9);
      case 1: // key
        circle(10, 11, 6);
        line(14, 15, 27, 28);
        line(23, 24, 26, 21);
        line(26, 27, 29, 24);
      case 2: // broadleaf tree
        circle(16, 11, 8);
        line(16, 19, 16, 29);
        line(10, 29, 22, 29);
        line(12, 13, 16, 17);
        line(20, 12, 16, 17);
      case 3: // cup
        path([
          const Offset(5, 11),
          const Offset(7, 25),
          const Offset(22, 25),
          const Offset(24, 11),
        ], close: true);
        arc(20, 12, 10, 9, -math.pi / 2, math.pi);
        line(4, 28, 25, 28);
        line(12, 7, 12, 4);
        line(18, 7, 18, 4);
      case 4: // apple
        path([
          const Offset(16, 11),
          const Offset(11, 8),
          const Offset(6, 10),
          const Offset(5, 16),
          const Offset(7, 23),
          const Offset(11, 28),
          const Offset(16, 26),
          const Offset(21, 28),
          const Offset(25, 23),
          const Offset(27, 16),
          const Offset(26, 10),
          const Offset(21, 8),
          const Offset(16, 11),
        ], close: true);
        line(16, 9, 17, 4);
        path([
          const Offset(17, 7),
          const Offset(22, 4),
          const Offset(24, 5),
          const Offset(20, 8),
        ]);
      case 5: // sun
        circle(16, 16, 6);
        for (var n = 0; n < 8; n++) {
          final a = n * math.pi / 4;
          line(
            16 + 9 * math.cos(a),
            16 + 9 * math.sin(a),
            16 + 12 * math.cos(a),
            16 + 12 * math.sin(a),
          );
        }
      case 6: // crescent moon
        final p = Path()
          ..moveTo(21, 3)
          ..cubicTo(9, 3, 4, 10, 5, 18)
          ..cubicTo(6, 27, 17, 31, 25, 24)
          ..cubicTo(17, 24, 12, 19, 13, 13)
          ..cubicTo(13, 8, 16, 5, 21, 3)
          ..close();
        canvas.drawPath(p, ink);
      case 7: // fish
        final p = Path()
          ..moveTo(4, 16)
          ..quadraticBezierTo(12, 6, 23, 11)
          ..lineTo(29, 7)
          ..lineTo(29, 25)
          ..lineTo(23, 21)
          ..quadraticBezierTo(12, 26, 4, 16)
          ..close();
        canvas.drawPath(p, ink);
        circle(11, 14, 1);
        arc(15, 13, 6, 8, 1.1, 2.1);
      case 8: // umbrella
        arc(3, 5, 26, 24, math.pi, math.pi);
        path([
          const Offset(3, 17),
          const Offset(9, 14),
          const Offset(16, 17),
          const Offset(23, 14),
          const Offset(29, 17),
        ]);
        line(16, 16, 16, 26);
        arc(16, 23, 7, 6, 0, math.pi);
      case 9: // bicycle
        circle(7, 23, 5);
        circle(25, 23, 5);
        path([
          const Offset(7, 23),
          const Offset(12, 13),
          const Offset(19, 23),
          const Offset(7, 23),
        ]);
        line(19, 23, 23, 12);
        line(23, 12, 26, 12);
        line(11, 12, 15, 12);
        line(23, 12, 25, 23);
      case 10: // rocket
        final p = Path()
          ..moveTo(16, 3)
          ..cubicTo(23, 7, 25, 15, 22, 22)
          ..lineTo(10, 22)
          ..cubicTo(7, 15, 9, 7, 16, 3)
          ..close();
        canvas.drawPath(p, ink);
        circle(16, 12, 3);
        path([const Offset(10, 19), const Offset(6, 24), const Offset(10, 24)]);
        path([
          const Offset(22, 19),
          const Offset(26, 24),
          const Offset(22, 24),
        ]);
        line(13, 25, 13, 29);
        line(19, 25, 19, 29);
      case 11: // flower
        circle(16, 12, 3);
        for (var n = 0; n < 5; n++) {
          final a = n * math.pi * 2 / 5;
          circle(16 + 6 * math.cos(a), 12 + 6 * math.sin(a), 3);
        }
        line(16, 21, 16, 29);
        path([
          const Offset(16, 26),
          const Offset(10, 23),
          const Offset(9, 24),
          const Offset(16, 28),
        ]);
      case 12: // fir
        path([
          const Offset(16, 3),
          const Offset(9, 13),
          const Offset(12, 13),
          const Offset(6, 21),
          const Offset(10, 21),
          const Offset(5, 27),
          const Offset(27, 27),
          const Offset(22, 21),
          const Offset(26, 21),
          const Offset(20, 13),
          const Offset(23, 13),
        ], close: true);
        line(16, 27, 16, 30);
      case 13: // cloud
        final p = Path()
          ..moveTo(8, 24)
          ..cubicTo(1, 24, 2, 15, 8, 14)
          ..cubicTo(9, 7, 19, 5, 22, 12)
          ..cubicTo(30, 10, 32, 23, 24, 24)
          ..close();
        canvas.drawPath(p, ink);
      case 14: // star
        final points = <Offset>[];
        for (var n = 0; n < 10; n++) {
          final a = -math.pi / 2 + n * math.pi / 5;
          final r = n.isEven ? 13.0 : 5.7;
          points.add(Offset(16 + r * math.cos(a), 16 + r * math.sin(a)));
        }
        path(points, close: true);
      case 15: // school
        path([const Offset(4, 12), const Offset(16, 4), const Offset(28, 12)]);
        box(6, 12, 20, 16);
        box(13, 19, 6, 9);
        box(8, 15, 3, 3);
        box(21, 15, 3, 3);
        line(16, 4, 16, 1);
      case 16: // car
        path([
          const Offset(3, 22),
          const Offset(5, 15),
          const Offset(10, 14),
          const Offset(13, 9),
          const Offset(21, 9),
          const Offset(25, 15),
          const Offset(28, 17),
          const Offset(29, 22),
        ], close: true);
        circle(9, 24, 3);
        circle(23, 24, 3);
        line(10, 15, 25, 15);
      case 17: // headphones
        arc(4, 4, 24, 24, math.pi, math.pi);
        box(4, 15, 5, 11, 2);
        box(23, 15, 5, 11, 2);
      case 18: // book
        path([
          const Offset(3, 6),
          const Offset(10, 6),
          const Offset(16, 9),
          const Offset(22, 6),
          const Offset(29, 6),
          const Offset(29, 25),
          const Offset(22, 25),
          const Offset(16, 28),
          const Offset(10, 25),
          const Offset(3, 25),
        ], close: true);
        line(16, 9, 16, 28);
        line(6, 11, 11, 11);
        line(21, 11, 26, 11);
      case 19: // airplane
        path([
          const Offset(2, 18),
          const Offset(12, 15),
          const Offset(13, 4),
          const Offset(16, 2),
          const Offset(19, 4),
          const Offset(20, 15),
          const Offset(30, 18),
          const Offset(30, 21),
          const Offset(19, 20),
          const Offset(18, 26),
          const Offset(22, 28),
          const Offset(22, 30),
          const Offset(16, 29),
          const Offset(10, 30),
          const Offset(10, 28),
          const Offset(14, 26),
          const Offset(13, 20),
          const Offset(2, 21),
        ], close: true);
      case 20: // ice cream
        arc(7, 3, 18, 18, math.pi, math.pi);
        path([
          const Offset(7, 12),
          const Offset(25, 12),
          const Offset(16, 29),
        ], close: true);
        line(11, 18, 19, 24);
        line(21, 18, 14, 25);
      case 21: // paw
        circle(8, 11, 3);
        circle(14, 7, 3);
        circle(21, 8, 3);
        circle(26, 13, 3);
        final p = Path()
          ..moveTo(7, 24)
          ..cubicTo(7, 19, 12, 15, 16, 15)
          ..cubicTo(21, 15, 25, 19, 25, 24)
          ..cubicTo(24, 28, 20, 28, 16, 26)
          ..cubicTo(12, 28, 8, 28, 7, 24)
          ..close();
        canvas.drawPath(p, ink);
      case 22: // diamond
        path([
          const Offset(4, 11),
          const Offset(10, 4),
          const Offset(22, 4),
          const Offset(28, 11),
          const Offset(16, 28),
        ], close: true);
        line(4, 11, 28, 11);
        line(10, 4, 12, 11);
        line(22, 4, 20, 11);
        line(12, 11, 16, 28);
        line(20, 11, 16, 28);
      case 23: // alarm clock
        circle(16, 17, 10);
        line(16, 11, 16, 17);
        line(16, 17, 21, 20);
        line(7, 8, 4, 5);
        line(25, 8, 28, 5);
        line(9, 25, 7, 28);
        line(23, 25, 25, 28);
      case 24: // anchor
        circle(16, 5, 3);
        line(16, 8, 16, 27);
        line(10, 12, 22, 12);
        arc(5, 13, 22, 14, 0, math.pi);
        path([const Offset(5, 20), const Offset(3, 25), const Offset(9, 24)]);
        path([
          const Offset(27, 20),
          const Offset(29, 25),
          const Offset(23, 24),
        ]);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PictogramPainter oldDelegate) =>
      oldDelegate.id != id || oldDelegate.color != color;
}
