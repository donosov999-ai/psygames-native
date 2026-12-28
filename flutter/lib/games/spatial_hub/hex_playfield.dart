import 'package:flutter/material.dart';

/// A point-up axial grid. All hit targets and overlays use the same centers.
class SpatialHexGrid {
  const SpatialHexGrid(this.width, this.height, this.unit);
  final int width, height;
  final double unit;

  static const rowSpacing = .87;
  double get columns => width + (height - 1) / 2;
  double get rows => 1 + (height - 1) * rowSpacing;
  Size get size => Size(columns * unit, rows * unit);

  Rect at(int cell) {
    final row = cell ~/ width;
    return Offset((cell % width + row / 2) * unit, row * rowSpacing * unit) &
        Size.square(unit);
  }
}

class SpatialHexTile extends StatelessWidget {
  const SpatialHexTile({
    super.key,
    required this.tapKey,
    required this.fill,
    required this.edge,
    this.onTap,
    this.child,
    this.highlighted = false,
  });
  final Key tapKey;
  final Color fill, edge;
  final VoidCallback? onTap;
  final Widget? child;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(1.4),
    child: ClipPath(
      clipper: const _TileClip(),
      child: CustomPaint(
        foregroundPainter: _TileEdge(edge, highlighted ? 3.6 : 1.8),
        child: Material(
          color: fill,
          child: InkWell(
            key: tapKey,
            onTap: onTap,
            child: Center(child: child),
          ),
        ),
      ),
    ),
  );
}

Path _hexPath(Size size) => Path()
  ..moveTo(size.width / 2, 0)
  ..lineTo(size.width, size.height / 4)
  ..lineTo(size.width, size.height * 3 / 4)
  ..lineTo(size.width / 2, size.height)
  ..lineTo(0, size.height * 3 / 4)
  ..lineTo(0, size.height / 4)
  ..close();

class _TileClip extends CustomClipper<Path> {
  const _TileClip();
  @override
  Path getClip(Size size) => _hexPath(size);
  @override
  bool shouldReclip(_TileClip oldClipper) => false;
}

class _TileEdge extends CustomPainter {
  const _TileEdge(this.color, this.width);
  final Color color;
  final double width;
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    _hexPath(size),
    Paint()
      ..color = color
      ..strokeWidth = width
      ..style = PaintingStyle.stroke,
  );
  @override
  bool shouldRepaint(_TileEdge oldDelegate) =>
      oldDelegate.color != color || oldDelegate.width != width;
}
