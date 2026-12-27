import 'package:flutter/material.dart';

import 'model.dart';

class MatchGlyphs extends StatelessWidget {
  const MatchGlyphs({super.key, required this.symbols});

  final Map<String, List<MatchStroke>> symbols;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final entry in symbols.entries)
            Semantics(
              label: '${entry.key}: ${entry.value.length}',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomPaint(
                      size: const Size(22, 36),
                      painter: _MatchGlyphPainter(
                        entry.value,
                        colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('${entry.key} · ${entry.value.length}'),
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
  const _MatchGlyphPainter(this.strokes, this.color);

  final List<MatchStroke> strokes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2;
    for (final (x1, y1, x2, y2) in strokes) {
      final start = Offset(
        2 + x1 * (size.width - 4),
        2 + y1 * (size.height - 4),
      );
      final end = Offset(2 + x2 * (size.width - 4), 2 + y2 * (size.height - 4));
      final gap = (end - start) * 0.12;
      canvas.drawLine(start + gap, end - gap, paint);
    }
  }

  @override
  bool shouldRepaint(_MatchGlyphPainter oldDelegate) =>
      oldDelegate.strokes != strokes || oldDelegate.color != color;
}
