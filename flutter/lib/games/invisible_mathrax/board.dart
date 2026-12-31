import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import '../diogen/logic_model.dart';
import 'model.dart';

class InvisibleMathraxBoard extends StatelessWidget {
  const InvisibleMathraxBoard({
    super.key,
    required this.deal,
    required this.values,
    this.invisible = const {},
    this.conflicts = const {},
    this.selected,
    this.onCell,
  });

  final InvisibleMathraxDeal deal;
  final List<int> values;
  final Set<int> invisible;
  final Set<int> conflicts;
  final int? selected;
  final ValueChanged<int>? onCell;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final edge = deal.size;
    return LayoutBuilder(
      builder: (_, bounds) {
        final side = math.min(bounds.maxWidth, bounds.maxHeight);
        final step = side / edge;
        return Center(
          child: SizedBox.square(
            dimension: side,
            child: Stack(
              children: [
                for (final (cell, value) in values.indexed)
                  Positioned(
                    left: cell % edge * step,
                    top: cell ~/ edge * step,
                    width: step,
                    height: step,
                    child: Material(
                      color: conflicts.contains(cell)
                          ? colors.wrongFill
                          : selected == cell
                          ? Color.lerp(colors.cell, colors.selected, .35)!
                          : invisible.contains(cell) ||
                                deal.givens.containsKey(cell)
                          ? colors.cellAlt
                          : colors.cell,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(color: colors.boardLine),
                      ),
                      child: InkWell(
                        key: ValueKey('invisible-mathrax-cell-$cell'),
                        onTap: onCell == null ? null : () => onCell!(cell),
                        child: Stack(
                          children: [
                            if (value != unentered)
                              Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '$value',
                                    style: TextStyle(
                                      color: colors.onCell,
                                      fontWeight: FontWeight.w700,
                                      fontSize: step * .5,
                                    ),
                                  ),
                                ),
                              ),
                            if (invisible.contains(cell))
                              Positioned(
                                left: step * .08,
                                top: step * .39,
                                child: Icon(
                                  Icons.visibility_off_outlined,
                                  key: ValueKey('invisible-mathrax-mark-$cell'),
                                  color: colors.onCell,
                                  size: step * .22,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                for (final clue in deal.clues)
                  Positioned(
                    left: (clue.corner % edge + .75) * step,
                    top: (clue.corner ~/ edge + .75) * step,
                    width: step * .5,
                    height: step * .5,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.cellAlt,
                          border: Border.all(color: colors.boardLineStrong),
                        ),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                clue.label,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  color: colors.onCell,
                                  fontWeight: FontWeight.w800,
                                  fontSize: step * .22,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
