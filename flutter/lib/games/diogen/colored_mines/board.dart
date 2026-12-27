import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shell/l10n.dart';
import '../grid_puzzles.dart';

class ColoredMineBoard extends StatelessWidget {
  const ColoredMineBoard({
    super.key,
    required this.deal,
    required this.values,
    required this.height,
    required this.onTap,
  });

  final MinePuzzle deal;
  final List<int> values;
  final double height;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, bounds) {
        final side = (math.min(height, bounds.maxWidth) - 16).clamp(0.0, 460.0);
        final gutter = deal.n >= 6 ? 3.0 : 5.0;
        return Center(
          child: SizedBox.square(
            dimension: side,
            child: GridView.count(
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: deal.n,
              mainAxisSpacing: gutter,
              crossAxisSpacing: gutter,
              children: [
                for (final (index, value) in values.indexed)
                  _cell(index, value, scheme),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _cell(int index, int value, ColorScheme scheme) {
    final clue = deal.clues[index];
    final background = clue != null
        ? scheme.surfaceContainerHighest
        : switch (value) {
            1 => scheme.tertiaryContainer,
            2 => scheme.primaryContainer,
            _ => scheme.surfaceContainerLow,
          };
    final border = switch (value) {
      1 => scheme.tertiary,
      2 => scheme.primary,
      _ => scheme.outlineVariant,
    };
    final label = clue == null
        ? ['·', '▲', '◆', '×'][value]
        : '▲ ${clue.a}, ◆ ${clue.b}';
    return Semantics(
      label: L.f('diogenCell', {
        'row': '${index ~/ deal.n + 1}',
        'col': '${index % deal.n + 1}',
        'value': label,
      }),
      button: clue == null,
      onTap: clue == null ? () => onTap(index) : null,
      excludeSemantics: true,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(deal.n >= 6 ? 6 : 9),
          side: BorderSide(
            color: border,
            width: value == 1 || value == 2 ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('diogen-cell-$index'),
          onTap: clue == null ? () => onTap(index) : null,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: clue == null
                    ? Text(
                        label,
                        style: TextStyle(
                          fontSize: 26,
                          color: switch (value) {
                            1 => scheme.onTertiaryContainer,
                            2 => scheme.onPrimaryContainer,
                            3 => scheme.onSurfaceVariant,
                            _ => scheme.outline,
                          },
                        ),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _count(
                            '▲',
                            clue.a,
                            scheme.tertiary,
                            scheme.onSurface,
                          ),
                          _count('◆', clue.b, scheme.primary, scheme.onSurface),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _count(String shape, int count, Color color, Color foreground) =>
      Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: shape,
              style: TextStyle(color: color, fontSize: 13),
            ),
            TextSpan(text: '  $count'),
          ],
        ),
        style: TextStyle(
          fontSize: 19,
          height: 1.06,
          color: foreground,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        textDirection: TextDirection.ltr,
      );
}
