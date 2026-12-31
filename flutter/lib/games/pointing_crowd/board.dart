import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import '../../shell/game_colors.dart';
import '../spatial_hub/hex_playfield.dart';
import 'model.dart';

class PointingCrowdBoard extends StatelessWidget {
  const PointingCrowdBoard({
    super.key,
    required this.puzzle,
    this.marked = const {},
    this.onMark,
  });

  final PointingCrowdPuzzle puzzle;
  final Set<int> marked;
  final ValueChanged<int>? onMark;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final points = [
      for (final cell in puzzle.layout.cells)
        Offset(cell.x + cell.y / 2, cell.y * SpatialHexGrid.rowSpacing),
    ];
    final left = points.map((p) => p.dx).reduce(math.min);
    final top = points.map((p) => p.dy).reduce(math.min);
    final width = points.map((p) => p.dx).reduce(math.max) - left + 1;
    final height = points.map((p) => p.dy).reduce(math.max) - top + 1;
    return LayoutBuilder(
      builder: (context, bounds) {
        final unit = math.min(
          bounds.maxWidth / width,
          bounds.maxHeight / height,
        );
        return Center(
          child: SizedBox(
            width: width * unit,
            height: height * unit,
            child: Stack(
              children: [
                for (final (cell, point) in points.indexed)
                  Positioned.fromRect(
                    rect:
                        (point - Offset(left, top)) * unit & Size.square(unit),
                    child: _tile(cell, unit, marked.isNotEmpty, colors),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tile(int cell, double unit, bool started, GameColors colors) {
    final arrow = puzzle.arrows[cell];
    final direction = arrow == null ? null : _arrows[arrow.index];
    final good = arrow != null && started && puzzle.satisfied(cell, marked);
    final tied = arrow != null && started && puzzle.tiesAtArrow(cell, marked);
    final active = marked.contains(cell);
    return Semantics(
      label: '${cell + 1}${direction == null ? '' : ' $direction'}',
      selected: active,
      child: SpatialHexTile(
        tapKey: ValueKey('crowd-cell-$cell'),
        fill: arrow == null
            ? colors.cell
            : good
            ? Color.lerp(colors.cell, colors.correct, .24)!
            : tied
            ? colors.wrongFill
            : colors.cellAlt,
        edge: good
            ? colors.correct
            : tied
            ? colors.wrongInk
            : colors.boardLineStrong,
        onTap: arrow == null && onMark != null ? () => onMark!(cell) : null,
        child: arrow == null
            ? active
                  ? Icon(
                      Icons.circle,
                      key: ValueKey('crowd-mark-$cell'),
                      size: unit * .36,
                      color: colors.selected,
                    )
                  : null
            : Transform.rotate(
                angle: arrow.index * math.pi / 3,
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: unit * .54,
                  color: good
                      ? colors.correct
                      : tied
                      ? colors.wrongInk
                      : colors.onCell,
                ),
              ),
      ),
    );
  }

  static const _arrows = ['→', '↘', '↙', '←', '↖', '↗'];
}
