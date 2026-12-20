import 'package:flutter/material.dart';

import 'klondike.dart';

class SuitGlyph extends StatelessWidget {
  const SuitGlyph({
    super.key,
    required this.suit,
    required this.size,
    required this.color,
  });

  final Suit suit;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: Key('suit-${suit.name}'),
    size: Size.square(size),
    painter: _SuitPainter(suit, color),
  );
}

class _SuitPainter extends CustomPainter {
  const _SuitPainter(this.suit, this.color);

  final Suit suit;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final w = size.width;
    final h = size.height;
    Offset p(double x, double y) => Offset(x * w, y * h);
    Path heart() {
      return Path()
        ..moveTo(p(.5, .92).dx, p(.5, .92).dy)
        ..cubicTo(.42 * w, .82 * h, .06 * w, .61 * h, .06 * w, .35 * h)
        ..cubicTo(.06 * w, .07 * h, .38 * w, .02 * h, .5 * w, .25 * h)
        ..cubicTo(.62 * w, .02 * h, .94 * w, .07 * h, .94 * w, .35 * h)
        ..cubicTo(.94 * w, .61 * h, .58 * w, .82 * h, .5 * w, .92 * h)
        ..close();
    }

    switch (suit) {
      case Suit.hearts:
        canvas.drawPath(heart(), paint);
      case Suit.diamonds:
        canvas.drawPath(
          Path()
            ..moveTo(p(.5, .03).dx, p(.5, .03).dy)
            ..lineTo(p(.92, .5).dx, p(.92, .5).dy)
            ..lineTo(p(.5, .97).dx, p(.5, .97).dy)
            ..lineTo(p(.08, .5).dx, p(.08, .5).dy)
            ..close(),
          paint,
        );
      case Suit.spades:
        canvas.save();
        canvas.translate(0, h * .92);
        canvas.scale(1, -.92);
        canvas.drawPath(heart(), paint);
        canvas.restore();
        canvas.drawPath(
          Path()
            ..moveTo(p(.45, .58).dx, p(.45, .58).dy)
            ..lineTo(p(.38, .94).dx, p(.38, .94).dy)
            ..lineTo(p(.62, .94).dx, p(.62, .94).dy)
            ..lineTo(p(.55, .58).dx, p(.55, .58).dy)
            ..close(),
          paint,
        );
      case Suit.clubs:
        for (final center in [p(.5, .25), p(.27, .52), p(.73, .52)]) {
          canvas.drawCircle(center, w * .22, paint);
        }
        canvas.drawPath(
          Path()
            ..moveTo(p(.45, .5).dx, p(.45, .5).dy)
            ..lineTo(p(.38, .94).dx, p(.38, .94).dy)
            ..lineTo(p(.62, .94).dx, p(.62, .94).dy)
            ..lineTo(p(.55, .5).dx, p(.55, .5).dy)
            ..close(),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(_SuitPainter oldDelegate) =>
      oldDelegate.suit != suit || oldDelegate.color != color;
}
