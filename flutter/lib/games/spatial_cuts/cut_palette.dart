import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';

/// Distinguishes cut regions while keeping their common paper surface visible.
Color cutRegionFill(GameColors colors, int index, {bool selected = false}) {
  final ink = [colors.link, colors.highlight, colors.correct, colors.notesInk];
  if (index == 0 && !selected) return colors.cell;
  return Color.alphaBlend(
    ink[index % ink.length].withValues(alpha: selected ? .38 : .22),
    colors.cell,
  );
}
