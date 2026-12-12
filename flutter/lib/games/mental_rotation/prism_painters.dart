import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'prism_net.dart';

const _edge = Color(0xFF533D70);
const _cap = Color(0xFFEDE0FA);
const _side = Color(0xFFCAB6E5);

void _face(
  Canvas canvas,
  List<Offset> points,
  Color fill,
  String mark,
  double em,
) {
  final path = Path()..addPolygon(points, true);
  canvas.drawPath(path, Paint()..color = fill);
  canvas.drawPath(
    path,
    Paint()
      ..color = _edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9,
  );
  final center = points.reduce((a, b) => a + b) / points.length.toDouble();
  final text = TextPainter(
    text: TextSpan(
      text: mark,
      style: TextStyle(color: _edge, fontSize: em, fontWeight: FontWeight.w800),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
}

/// A rectangular strip with regular polygon caps hinged to its long edges.
class PrismNetPainter extends CustomPainter {
  const PrismNetPainter(this.task);

  final PrismNetTask task;

  @override
  void paint(Canvas canvas, Size size) {
    final n = task.band.length;
    final radius = 0.5 / math.sin(math.pi / n);
    final apothem = 0.5 / math.tan(math.pi / n);
    final span = radius + apothem;
    const stripHeight = 1.15;
    final netHeight = 2 * span + stripHeight;
    final unit = math.min(
      (size.width - 8) / (n + 2 * radius),
      (size.height - 8) / netHeight,
    );
    final origin = Offset(
      (size.width - n * unit) / 2,
      (size.height - stripHeight * unit) / 2,
    );
    final em = math.max(6.0, unit * 0.52);

    for (var i = 0; i < n; i++) {
      final left = origin + Offset(i * unit, 0);
      _face(
        canvas,
        [
          left,
          left + Offset(unit, 0),
          left + Offset(unit, unit * stripHeight),
          left + Offset(0, unit * stripHeight),
        ],
        _side,
        task.band[i],
        em,
      );
    }
    void cap(int slot, String mark, bool top) {
      final center =
          origin +
          Offset(
            (slot + 0.5) * unit,
            (top ? -apothem : stripHeight + apothem) * unit,
          );
      final start = (top ? math.pi / 2 : -math.pi / 2) - math.pi / n;
      _face(
        canvas,
        [
          for (var i = 0; i < n; i++)
            center +
                Offset.fromDirection(
                  start + 2 * math.pi * i / n,
                  radius * unit,
                ),
        ],
        _cap,
        mark,
        em,
      );
    }

    cap(task.topAt, task.top, true);
    cap(task.bottomAt, task.bottom, false);
  }

  @override
  bool shouldRepaint(PrismNetPainter oldDelegate) => oldDelegate.task != task;
}

class MarkedPrismPainter extends CustomPainter {
  const MarkedPrismPainter(this.option);

  final PrismOption option;

  @override
  void paint(Canvas canvas, Size size) {
    final n = option.band.length;
    final center = Offset(size.width / 2, size.height * 0.32);
    final radius = size.shortestSide * 0.43;
    final depth = Offset(0, size.shortestSide * 0.37);
    final points = [
      for (var i = 0; i < n; i++)
        center +
            Offset(
              radius * math.sin((i - 0.5) * 2 * math.pi / n),
              radius * 0.43 * math.cos((i - 0.5) * 2 * math.pi / n),
            ),
    ];
    for (final i in visiblePrismSides(n)) {
      final a = points[i];
      final b = points[(i + 1) % n];
      _face(
        canvas,
        [a, b, b + depth, a + depth],
        _side,
        option.band[i],
        math.max(
          6.0,
          math.min(size.shortestSide * 0.18, (a.dx - b.dx).abs() * 0.8),
        ),
      );
    }
    _face(canvas, points, _cap, option.cap, size.shortestSide * 0.22);
  }

  @override
  bool shouldRepaint(MarkedPrismPainter oldDelegate) =>
      oldDelegate.option != option;
}
