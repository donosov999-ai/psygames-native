import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';

class DiogenGrid extends StatelessWidget {
  const DiogenGrid({
    super.key,
    required this.n,
    required this.height,
    required this.tile,
    this.top,
    this.left,
    this.onTap,
    this.selected = -1,
    this.color,
    this.border,
    this.label,
    this.cellIcon,
  });

  final int n, selected;
  final double height;
  final String Function(int) tile;
  final String Function(int)? top, left, label;
  final ValueChanged<int>? onTap;
  final Color? Function(int, ColorScheme)? color;
  final Border? Function(int, ColorScheme)? border;
  final IconData? Function(int)? cellIcon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final top = this.top, left = this.left;
    return LayoutBuilder(
      builder: (context, bounds) {
        final side = (math.min(height, bounds.maxWidth) - 16).clamp(0.0, 500.0);
        final cell = side / (n + (top != null || left != null ? 1 : 0));
        Widget clue(String text) => SizedBox(
          width: cell,
          height: cell,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(text, style: TextStyle(fontSize: cell * .27)),
            ),
          ),
        );
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (top != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (left != null) clue(''),
                    for (var c = 0; c < n; c++) clue(top(c)),
                  ],
                ),
              for (var r = 0; r < n; r++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (left != null) clue(left(r)),
                    for (var c = 0; c < n; c++)
                      Builder(
                        builder: (context) {
                          final index = r * n + c;
                          final text = tile(index);
                          final icon = cellIcon?.call(index);
                          return Semantics(
                            label:
                                label?.call(index) ??
                                L.f('diogenCell', {
                                  'row': '${r + 1}',
                                  'col': '${c + 1}',
                                  'value': text,
                                }),
                            button: onTap != null,
                            selected: index == selected,
                            child: ExcludeSemantics(
                              child: Material(
                                color: index == selected
                                    ? scheme.primaryContainer
                                    : color?.call(index, scheme) ??
                                          scheme.surfaceContainerLow,
                                child: InkWell(
                                  key: Key('diogen-cell-$index'),
                                  onTap: onTap == null
                                      ? null
                                      : () => onTap!(index),
                                  child: Container(
                                    width: cell,
                                    height: cell,
                                    decoration: BoxDecoration(
                                      border:
                                          border?.call(index, scheme) ??
                                          Border.all(
                                            color: scheme.outlineVariant,
                                            width: .5,
                                          ),
                                    ),
                                    alignment: Alignment.center,
                                    child: icon != null
                                        ? Icon(icon, size: cell * .48)
                                        : FittedBox(
                                            child: Text(
                                              text,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize:
                                                    cell *
                                                    (text.length > 2
                                                        ? .26
                                                        : .44),
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

class SegmentDigit extends StatelessWidget {
  const SegmentDigit(this.mask, {super.key});

  final int mask;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 26,
      height: 40,
      child: CustomPaint(
        painter: _SegmentPainter(mask, scheme.primary, scheme.outlineVariant),
      ),
    );
  }
}

class _SegmentPainter extends CustomPainter {
  const _SegmentPainter(this.mask, this.on, this.off);
  final int mask;
  final Color on, off;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final paint = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final lines = [
      (Offset(w * .25, h * .07), Offset(w * .75, h * .07)),
      (Offset(w * .85, h * .15), Offset(w * .85, h * .43)),
      (Offset(w * .85, h * .57), Offset(w * .85, h * .85)),
      (Offset(w * .25, h * .93), Offset(w * .75, h * .93)),
      (Offset(w * .15, h * .57), Offset(w * .15, h * .85)),
      (Offset(w * .15, h * .15), Offset(w * .15, h * .43)),
      (Offset(w * .25, h * .5), Offset(w * .75, h * .5)),
    ];
    for (final (i, (a, b)) in lines.indexed) {
      paint.color = mask & (1 << i) == 0 ? off : on;
      canvas.drawLine(a, b, paint);
    }
  }

  @override
  bool shouldRepaint(_SegmentPainter oldDelegate) =>
      mask != oldDelegate.mask ||
      on != oldDelegate.on ||
      off != oldDelegate.off;
}
