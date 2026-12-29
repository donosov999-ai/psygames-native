import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';

/// A die-like arrangement shared by all domino games. Arithmetic variants
/// can keep digits where they form part of an expression.
class DominoFace extends StatelessWidget {
  const DominoFace({
    super.key,
    required this.value,
    required this.colors,
    this.asDigit = false,
  });

  final int? value;
  final GameColors colors;
  final bool asDigit;

  @override
  Widget build(BuildContext context) {
    final pips = value;
    if (pips == null) return Icon(Icons.add, size: 13, color: colors.muted);
    if (asDigit || pips > 6) {
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$pips',
            style: TextStyle(
              color: colors.onCell,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
    }
    return Semantics(
      label: '$pips',
      child: CustomPaint(
        painter: _Pips(pips, colors.onCell),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _Pips extends CustomPainter {
  const _Pips(this.value, this.ink);

  final int value;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = size.shortestSide;
    final center = size.center(Offset.zero);
    final brush = Paint()..color = ink;
    for (final point in [
      if (value.isOdd) Offset.zero,
      if (value >= 2) ...const [Offset(-.24, -.24), Offset(.24, .24)],
      if (value >= 4) ...const [Offset(.24, -.24), Offset(-.24, .24)],
      if (value == 6) ...const [Offset(-.24, 0), Offset(.24, 0)],
    ]) {
      canvas.drawCircle(center + point * edge, edge * .082, brush);
    }
  }

  @override
  bool shouldRepaint(_Pips old) => value != old.value || ink != old.ink;
}
