import 'package:flutter/material.dart';

/// Draws the printed segment outline in its supplied orientation. A flat edge
/// is a required joint. A round segment has no joints.
class RetrogradeSegmentPainter extends CustomPainter {
  const RetrogradeSegmentPainter({
    required this.mask,
    required this.foreground,
    required this.filled,
  });

  final int mask;
  final Color foreground;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide;
    if (unit == 0) return;
    final radius = Radius.circular(unit * .29);
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = foreground
      ..strokeWidth = unit * .035
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke;
    if (mask == 0) {
      canvas.drawCircle(center, radius.x, paint);
      return;
    }
    final north = mask & 1 != 0;
    final east = mask & 2 != 0;
    final south = mask & 4 != 0;
    final west = mask & 8 != 0;
    final vertical = north || south;
    final halfWidth = unit * (vertical ? .25 : .32);
    final halfHeight = unit * (vertical ? .32 : .25);
    final rect = Rect.fromLTRB(
      west ? 0 : center.dx - halfWidth,
      north ? 0 : center.dy - halfHeight,
      east ? size.width : center.dx + halfWidth,
      south ? size.height : center.dy + halfHeight,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        rect,
        topLeft: north || west ? Radius.zero : radius,
        topRight: north || east ? Radius.zero : radius,
        bottomLeft: south || west ? Radius.zero : radius,
        bottomRight: south || east ? Radius.zero : radius,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(RetrogradeSegmentPainter old) =>
      mask != old.mask || foreground != old.foreground || filled != old.filled;
}
