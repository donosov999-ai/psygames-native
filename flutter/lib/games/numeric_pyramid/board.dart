import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import '../diogen/logic_model.dart';
import 'model.dart';

class NumericPyramidBoard extends StatelessWidget {
  const NumericPyramidBoard({
    super.key,
    required this.puzzle,
    required this.values,
    this.selected = -1,
    this.marks = const [],
    this.onTap,
  });

  final NumericPyramidPuzzle puzzle;
  final List<int> values;
  final int selected;
  final List<int> marks;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final side = puzzle.height;
    final overQuota = <int>{
      if (puzzle.mode == NumericPyramidMode.parity)
        for (final digit in puzzle.domain)
          if (values.where((v) => v == digit).length > (side + 1) ~/ 2) digit,
    };
    return LayoutBuilder(
      builder: (_, bounds) {
        final extent = math.min(bounds.maxWidth, bounds.maxHeight);
        final unit = extent / side;
        Offset center(int cell) {
          final p = puzzle.layout.cells[cell];
          return Offset(((side - p.y) / 2 + p.x) * unit, (p.y + .5) * unit);
        }

        return Center(
          child: SizedBox.square(
            dimension: extent,
            child: Stack(
              children: [
                for (final (cell, value) in values.indexed)
                  Positioned(
                    left: center(cell).dx - unit * .48,
                    top: center(cell).dy - unit * .48,
                    width: unit * .96,
                    height: unit * .96,
                    child: Builder(
                      builder: (_) {
                        final fixed = puzzle.givens[cell] != unentered;
                        final shadow = puzzle.shadedCell(cell);
                        final wrong =
                            value != unentered &&
                            (puzzle.localConflict(cell, values) ||
                                overQuota.contains(value));
                        final fill = wrong
                            ? colors.wrongFill
                            : selected == cell
                            ? Color.lerp(colors.cell, colors.selected, .37)!
                            : shadow
                            ? Color.lerp(
                                colors.cellAlt,
                                colors.boardLineStrong,
                                .24,
                              )!
                            : fixed
                            ? colors.cellAlt
                            : colors.cell;
                        return Material(
                          color: fill,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(unit * .07),
                            side: BorderSide(
                              color:
                                  puzzle.layout.cells[cell].y <
                                      puzzle.projectedRows
                                  ? colors.boardLineStrong
                                  : colors.boardLine,
                              width: shadow ? 1.55 : 1,
                            ),
                          ),
                          child: InkWell(
                            key: ValueKey('diogen-logic-cell-$cell'),
                            onTap: onTap == null ? null : () => onTap!(cell),
                            child: Stack(
                              children: [
                                Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      value == unentered
                                          ? (cell < marks.length
                                                ? [
                                                    for (final (i, digit)
                                                        in puzzle
                                                            .domain
                                                            .indexed)
                                                      if (marks[cell] &
                                                              (1 << i) !=
                                                          0)
                                                        '$digit',
                                                  ].join(' ')
                                                : '')
                                          : '$value',
                                      style: TextStyle(
                                        color: colors.onCell,
                                        fontWeight: FontWeight.w700,
                                        fontSize:
                                            unit *
                                            (value == unentered ? .28 : .52),
                                      ),
                                    ),
                                  ),
                                ),
                                if (shadow)
                                  Positioned(
                                    right: unit * .08,
                                    top: unit * .08,
                                    child: Icon(
                                      Icons.tonality,
                                      size: unit * .18,
                                      color: colors.onCell,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                for (final (a, b) in puzzle.dots)
                  Positioned(
                    left: (center(a).dx + center(b).dx) / 2 - unit * .1,
                    top: (center(a).dy + center(b).dy) / 2 - unit * .1,
                    width: unit * .2,
                    height: unit * .2,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFFFFFFF),
                          border: Border.all(color: colors.boardLineStrong),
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
