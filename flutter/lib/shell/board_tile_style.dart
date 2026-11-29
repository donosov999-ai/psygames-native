import 'package:flutter/material.dart';

import 'game_colors.dart';
import 'game_play_surface.dart';

/// Same tile treatment for native grids and canvas-backed puzzle adapters.
class BoardTileStyle {
  const BoardTileStyle(this.colors);
  factory BoardTileStyle.of(BuildContext context) =>
      BoardTileStyle(GamePlaySurface.boardOf(context));

  static const radius = 8.0;
  static const gap = 4.0;
  final GameColors colors;

  Color fill({bool selected = false}) => selected
      ? Color.alphaBlend(colors.selected.withValues(alpha: .20), colors.cell)
      : colors.cell;

  BorderSide edge({bool selected = false}) => BorderSide(
    color: selected ? colors.selected : colors.boardLine,
    width: selected ? 2.5 : 1,
  );
}
