import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import 'model.dart';
import 'partition.dart';
import 'piece_art.dart';
import 'planet_rings.dart';

class PlanetRingsField extends StatefulWidget {
  const PlanetRingsField({
    super.key,
    required this.rings,
    required this.labels,
    this.groups = const {},
    this.onCell,
    this.onTurn,
  });

  final PlanetRings rings;
  final Map<Cell, String> labels;
  final Map<Cell, int> groups;
  final ValueChanged<Cell>? onCell;
  final void Function(int ring, int shift)? onTurn;

  @override
  State<PlanetRingsField> createState() => _PlanetRingsFieldState();
}

class _PlanetRingsFieldState extends State<PlanetRingsField> {
  int? _turning;
  double? _lastAngle;
  double _sweep = 0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final side = min(400.0, min(bounds.maxWidth, bounds.maxHeight));
      final center = Offset(side / 2, side / 2);
      final radius = side * .48;
      final angle = 2 * pi / widget.rings.sectors;

      final painter = _RingsPainter(
        widget.rings,
        widget.groups,
        GamePlaySurface.boardOf(context),
        _turning,
        _sweep,
      );

      Widget clue(Cell local, String label) {
        final fill = painter.fillFor(local);
        final ink = fill.computeLuminance() > .19
            ? const Color(0xFF102133)
            : const Color(0xFFF8F6F1);
        final decorative =
            int.tryParse(label) == null && !pentominoShapes.containsKey(label);
        final mid =
            center +
            Offset.fromDirection(
              painter.startAngle(local) + angle / 2,
              radius * (_hole + _band * (local.y + .5)),
            );
        return Positioned(
          left: mid.dx - radius * .16,
          top: mid.dy - radius * .10,
          width: radius * .32,
          height: radius * .20,
          child: IgnorePointer(
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: decorative ? Color.lerp(ink, fill, .56) : ink,
                  fontSize: (radius * .14).clamp(10.0, 25.0),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        );
      }

      int? ringAt(Offset offset) {
        final portion = (offset - center).distance / radius;
        if (portion < _hole || portion >= 1) return null;
        return ((portion - _hole) / _band).floor();
      }

      return Center(
        child: GestureDetector(
          key: const ValueKey('planet-rings-field'),
          onTapUp: widget.onCell == null
              ? null
              : (details) {
                  final ring = ringAt(details.localPosition);
                  if (ring == null) return;
                  final physical =
                      ((((details.localPosition - center).direction + pi / 2) %
                                  (2 * pi)) /
                              angle)
                          .floor();
                  widget.onCell!(
                    Cell(
                      (physical - widget.rings.offsets[ring]) %
                          widget.rings.sectors,
                      ring,
                    ),
                  );
                },
          onPanStart: widget.onTurn == null
              ? null
              : (details) {
                  _turning = ringAt(details.localPosition);
                  _lastAngle = (details.localPosition - center).direction;
                  _sweep = 0;
                },
          onPanUpdate: widget.onTurn == null
              ? null
              : (details) {
                  if (_turning == null) return;
                  final next = (details.localPosition - center).direction;
                  final delta = (next - _lastAngle! + pi) % (2 * pi) - pi;
                  setState(() {
                    _sweep += delta;
                    _lastAngle = next;
                  });
                },
          onPanEnd: widget.onTurn == null
              ? null
              : (_) {
                  final ring = _turning;
                  final shift = (_sweep / angle).round();
                  setState(() {
                    _turning = null;
                    _lastAngle = null;
                    _sweep = 0;
                  });
                  if (ring != null && shift != 0) widget.onTurn!(ring, shift);
                },
          onPanCancel: widget.onTurn == null
              ? null
              : () => setState(() {
                  _turning = null;
                  _lastAngle = null;
                  _sweep = 0;
                }),
          child: SizedBox.square(
            dimension: side,
            child: Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: painter)),
                for (final entry in widget.labels.entries)
                  clue(entry.key, entry.value),
              ],
            ),
          ),
        ),
      );
    },
  );
}

const _hole = .19;
const _band = (1 - _hole) / 3;

class _RingsPainter extends CustomPainter {
  const _RingsPainter(
    this.rings,
    this.groups,
    this.colors,
    this.turning,
    this.sweep,
  );

  final PlanetRings rings;
  final Map<Cell, int> groups;
  final GameColors colors;
  final int? turning;
  final double sweep;

  double startAngle(Cell local) =>
      -pi / 2 +
      rings.aligned(local).x * 2 * pi / rings.sectors +
      (turning == local.y ? sweep : 0);

  Color fillFor(Cell local) {
    final base = local.y.isEven ? colors.cell : colors.cellAlt;
    return switch (groups[local]) {
      null => base,
      -1 => colors.inkPlaced,
      final int index => Color.lerp(base, placementPieceColor(index), .65)!,
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * .48;
    final angle = 2 * pi / rings.sectors;
    final border = Paint()
      ..color = colors.boardLineStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9;
    for (final local in rings.cells) {
      final start = startAngle(local);
      final inner = radius * (_hole + _band * local.y);
      final outer = inner + radius * _band;
      final ring = Path()
        ..arcTo(
          Rect.fromCircle(center: center, radius: outer),
          start,
          angle,
          true,
        )
        ..arcTo(
          Rect.fromCircle(center: center, radius: inner),
          start + angle,
          -angle,
          false,
        )
        ..close();
      canvas.drawPath(ring, Paint()..color = fillFor(local));
      canvas.drawPath(ring, border);
    }
  }

  @override
  bool shouldRepaint(_RingsPainter oldDelegate) =>
      rings != oldDelegate.rings ||
      groups != oldDelegate.groups ||
      colors != oldDelegate.colors ||
      turning != oldDelegate.turning ||
      sweep != oldDelegate.sweep;
}
