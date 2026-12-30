import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import '../card_solitaire/klondike.dart';
import '../card_solitaire/screen.dart' show CardFace;
import 'model.dart';

class PokerDividerBoard extends StatelessWidget {
  const PokerDividerBoard({
    super.key,
    required this.deal,
    required this.regions,
    this.selection = const {},
    this.invalid = false,
    this.onCell,
  });

  final PokerDividerDeal deal;
  final List<int> regions;
  final Set<int> selection;
  final bool invalid;
  final ValueChanged<int>? onCell;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    const aspect = 1.19;
    return LayoutBuilder(
      builder: (_, constraints) {
        final step = math.min(
          constraints.maxWidth / deal.width,
          constraints.maxHeight / (aspect * deal.height),
        );
        final height = step * aspect;
        final outline = BorderSide(color: colors.boardLineStrong, width: 1.6);
        return Center(
          child: SizedBox(
            width: step * deal.width,
            height: height * deal.height,
            child: Stack(
              children: [
                for (final (cell, card) in deal.cards.indexed)
                  Positioned(
                    left: cell % deal.width * step,
                    top: cell ~/ deal.width * height,
                    width: step,
                    height: height,
                    child: Builder(
                      builder: (_) {
                        final active = selection.contains(cell);
                        final region = regions[cell];
                        final grouped = region >= 0;
                        bool shares(int other) =>
                            (active && selection.contains(other)) ||
                            (grouped && regions[other] == region);
                        final fill = switch ((active, grouped)) {
                          (true, _) =>
                            invalid
                                ? colors.wrongFill
                                : Color.lerp(
                                    colors.cellAlt,
                                    colors.selected,
                                    .42,
                                  )!,
                          (_, true) => Color.lerp(
                            colors.cellAlt,
                            colors.correct,
                            .12 + .06 * (region % 4),
                          )!,
                          _ => colors.cell,
                        };
                        return Material(
                          color: fill,
                          child: InkWell(
                            key: ValueKey('poker-divider-cell-$cell'),
                            onTap: onCell == null ? null : () => onCell!(cell),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border(
                                  top:
                                      cell >= deal.width &&
                                          shares(cell - deal.width)
                                      ? BorderSide.none
                                      : outline,
                                  right:
                                      cell % deal.width < deal.width - 1 &&
                                          shares(cell + 1)
                                      ? BorderSide.none
                                      : outline,
                                  bottom:
                                      cell + deal.width < deal.cards.length &&
                                          shares(cell + deal.width)
                                      ? BorderSide.none
                                      : outline,
                                  left:
                                      cell % deal.width > 0 && shares(cell - 1)
                                      ? BorderSide.none
                                      : outline,
                                ),
                              ),
                              child: Stack(
                                children: [
                                  Center(
                                    child: CardFace(
                                      card: PlayingCard(
                                        const [
                                          Suit.spades,
                                          Suit.diamonds,
                                          Suit.clubs,
                                          Suit.hearts,
                                        ][card.suit - 1],
                                        card.rank == 14 ? 1 : card.rank,
                                      ),
                                      width: step * .75,
                                      height: height * .82,
                                    ),
                                  ),
                                  if (grouped)
                                    Positioned(
                                      right: step * .04,
                                      bottom: height * .025,
                                      child: Text(
                                        '${region + 1}',
                                        style: TextStyle(
                                          fontSize: step * .22,
                                          fontWeight: FontWeight.bold,
                                          color: colors.onCell,
                                        ),
                                      ),
                                    ),
                                ],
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
