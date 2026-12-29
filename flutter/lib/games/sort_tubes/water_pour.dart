import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'model.dart';

class TubeTransfer {
  const TubeTransfer({
    required this.from,
    required this.to,
    required this.before,
    required this.after,
    required this.hidden,
    required this.progress,
  });

  static const duration = Duration(milliseconds: 560);
  static const flowStart = .34;
  static const flowEnd = .77;

  final int from, to;
  final TubeField before, after;
  final Set<int> hidden;
  final Animation<double> progress;

  int get amount => before.tubes[from].length - after.tubes[from].length;
  double get transferred =>
      ((progress.value - flowStart) / (flowEnd - flowStart))
          .clamp(0.0, 1.0)
          .toDouble() *
      amount;

  double get lift {
    final t = progress.value;
    if (t < flowStart) return Curves.easeOutCubic.transform(t / flowStart);
    if (t > flowEnd) {
      return 1 - Curves.easeInOut.transform((t - flowEnd) / (1 - flowEnd));
    }
    return 1;
  }
}

Color waterColor(Color color) {
  final hsl = HSLColor.fromColor(color);
  return hsl
      .withSaturation(math.max(hsl.saturation, .72))
      .withLightness(hsl.lightness.clamp(.37, .60))
      .toColor();
}

class WaterStream extends CustomPainter {
  const WaterStream({
    required this.spout,
    required this.surface,
    required this.color,
    required this.width,
    required this.flow,
  });

  final Offset spout, surface;
  final Color color;
  final double width, flow;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(spout.dx, spout.dy)
      ..quadraticBezierTo(
        surface.dx,
        spout.dy + (surface.dy - spout.dy) * .38,
        surface.dx,
        surface.dy,
      );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
    canvas.save();
    canvas.translate(-width * .18, 0);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: .46)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * .26
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
    canvas.drawOval(
      Rect.fromCenter(
        center: surface,
        width: width * (2.4 + .4 * math.sin(flow * math.pi * 5)),
        height: width * .76,
      ),
      Paint()..color = Color.lerp(color, Colors.white, .25)!,
    );
    for (var i = 0; i < 3; i++) {
      final phase = (flow * 4 + i / 3) % 1;
      canvas.drawCircle(
        surface + Offset((i - 1) * width * (.6 + phase), -width * phase * 2),
        width * (.17 + .12 * (1 - phase)),
        Paint()..color = color.withValues(alpha: 1 - phase),
      );
    }
  }

  @override
  bool shouldRepaint(WaterStream oldDelegate) =>
      spout != oldDelegate.spout ||
      surface != oldDelegate.surface ||
      color != oldDelegate.color ||
      width != oldDelegate.width ||
      flow != oldDelegate.flow;
}

class WaterGlass extends CustomPainter {
  const WaterGlass({required this.edge});

  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final silhouette = Path()
      ..moveTo(w * .19, h * .033)
      ..lineTo(w * .81, h * .033)
      ..cubicTo(w * .9, h * .033, w * .9, h * .059, w * .85, h * .077)
      ..quadraticBezierTo(w * .825, h * .088, w * .825, h * .112)
      ..lineTo(w * .825, h * .85)
      ..cubicTo(w * .825, h * 1.001, w * .175, h * 1.001, w * .175, h * .85)
      ..lineTo(w * .175, h * .112)
      ..quadraticBezierTo(w * .175, h * .088, w * .15, h * .077)
      ..cubicTo(w * .1, h * .059, w * .1, h * .033, w * .19, h * .033)
      ..close();
    canvas.drawPath(
      silhouette,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: .25),
            Colors.transparent,
            Colors.transparent,
            edge.withValues(alpha: .22),
          ],
          stops: const [0, .31, .76, 1],
        ).createShader(Rect.fromLTRB(w * .175, 0, w * .825, h)),
    );
    final stroke = (w * .033).clamp(1.4, 3.0);
    canvas.drawPath(
      silhouette,
      Paint()
        ..color = edge.withValues(alpha: .70)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawLine(
      Offset(w * .24, h * .053),
      Offset(w * .37, h * .053),
      Paint()
        ..color = edge.withValues(alpha: .65)
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(WaterGlass oldDelegate) => edge != oldDelegate.edge;
}
