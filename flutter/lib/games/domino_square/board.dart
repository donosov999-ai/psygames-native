import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import '../domino_construction/model.dart';
import '../puzzles/domino_face.dart';
import '../puzzles/domino_layout.dart';
import 'model.dart';

class WorldDominoBoard extends StatelessWidget {
  const WorldDominoBoard({
    super.key,
    required this.board,
    required this.keyPrefix,
    this.first,
    this.onCell,
  });

  final DominoLayout board;
  final String keyPrefix;
  final int? first;
  final ValueChanged<int>? onCell;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final step = math.min(
          constraints.maxWidth / board.width,
          constraints.maxHeight / board.height,
        );
        final border = BorderSide(color: colors.boardLineStrong, width: 1.35);
        final slotDivider = board is DominoConstruction
            ? BorderSide(color: colors.boardLineStrong.withValues(alpha: .34))
            : BorderSide.none;
        return Center(
          child: SizedBox(
            width: step * board.width,
            height: step * board.height,
            child: Stack(
              children: [
                for (var cell = 0; cell < board.cellCount; cell++)
                  if (board is! DominoConstruction || !board.locked(cell))
                    Positioned(
                      left: cell % board.width * step,
                      top: cell ~/ board.width * step,
                      width: step,
                      height: step,
                      child: Builder(
                        builder: (_) {
                          final current = board;
                          final placedPartner = current.partnerAt(cell);
                          final outlinePartner = current is DominoConstruction
                              ? current.slotPartner(cell)
                              : placedPartner;
                          final clue = current is DominoConstruction
                              ? current.deal.clues[cell]
                              : null;
                          final pip = current.pipAt(cell) ?? clue;
                          final circle =
                              current is DominoSquare &&
                              current.deal.singletons.containsKey(cell);
                          final conflict = switch (current) {
                            DominoConstruction model => model.edgeConflict(
                              cell,
                            ),
                            DominoSquare model =>
                              pip != null &&
                                  (model.lineHasRepeat(
                                        cell ~/ current.width,
                                        vertical: false,
                                      ) ||
                                      model.lineHasRepeat(
                                        cell % current.width,
                                        vertical: true,
                                      )),
                            _ => false,
                          };
                          final fill = conflict
                              ? colors.wrongFill
                              : first == cell
                              ? Color.lerp(colors.cell, colors.selected, .32)!
                              : board.locked(cell) ||
                                    (clue != null && placedPartner == null)
                              ? colors.cellAlt
                              : placedPartner != null
                              ? Color.lerp(colors.cell, colors.selected, .15)!
                              : colors.cell;
                          return Material(
                            color: fill,
                            child: InkWell(
                              key: ValueKey('$keyPrefix-cell-$cell'),
                              onTap: onCell == null || board.locked(cell)
                                  ? null
                                  : () => onCell!(cell),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  border: Border(
                                    top: outlinePartner == cell - board.width
                                        ? BorderSide.none
                                        : border,
                                    right: outlinePartner == cell + 1
                                        ? slotDivider
                                        : border,
                                    bottom: outlinePartner == cell + board.width
                                        ? slotDivider
                                        : border,
                                    left: outlinePartner == cell - 1
                                        ? BorderSide.none
                                        : border,
                                  ),
                                ),
                                child: Center(
                                  child: circle
                                      ? Container(
                                          width: step * .52,
                                          height: step * .52,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: colors.boardLineStrong,
                                              width: 1.6,
                                            ),
                                          ),
                                          child: DominoFace(
                                            value: pip,
                                            colors: colors,
                                            asDigit: true,
                                          ),
                                        )
                                      : pip == null
                                      ? null
                                      : DominoFace(
                                          value: pip,
                                          colors: colors,
                                          asDigit: true,
                                        ),
                                ),
                              ),
                            ),
                          );
                        },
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
