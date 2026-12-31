import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import 'model.dart';

class SuguruDiceBoard extends StatelessWidget {
  const SuguruDiceBoard({
    super.key,
    required this.deal,
    required this.digits,
    required this.regions,
    this.selected,
    this.pending = const {},
    this.rejected = false,
    this.onCell,
  });

  final SuguruDiceDeal deal;
  final List<int> digits;
  final List<int> regions;
  final int? selected;
  final Set<int> pending;
  final bool rejected;
  final ValueChanged<int>? onCell;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final width = deal.width;
    final faulty = <int>{
      for (final region in regions.toSet().where((id) => id >= 0))
        if (_oppositesWrong(region)) region,
    };
    return LayoutBuilder(
      builder: (_, limits) {
        final unit = math.min(
          limits.maxWidth / width,
          limits.maxHeight / deal.height,
        );
        final edge = BorderSide(color: colors.boardLineStrong, width: 1.1);
        final seam = BorderSide(color: colors.boardLine, width: .6);
        return Center(
          child: SizedBox(
            width: unit * width,
            height: unit * deal.height,
            child: Stack(
              children: [
                for (final i in deal.active)
                  Positioned(
                    left: i % width * unit,
                    top: i ~/ width * unit,
                    width: unit,
                    height: unit,
                    child: Builder(
                      builder: (_) {
                        final id = regions[i];
                        final draft = pending.contains(i);
                        final fixed = deal.givens.containsKey(i);
                        bool shares(int other) =>
                            (id >= 0 && regions[other] == id) ||
                            (draft && pending.contains(other));
                        final fill =
                            deal.duplicate(i, digits) ||
                                faulty.contains(id) ||
                                draft && rejected
                            ? colors.wrongFill
                            : i == selected || draft
                            ? Color.lerp(colors.cell, colors.selected, .36)!
                            : id >= 0
                            ? Color.lerp(
                                colors.cellAlt,
                                colors.correct,
                                .15 + .055 * (id % 4),
                              )!
                            : fixed
                            ? colors.cellAlt
                            : colors.cell;
                        return Material(
                          color: fill,
                          child: InkWell(
                            key: ValueKey('suguru-dice-cell-$i'),
                            onTap: onCell == null ? null : () => onCell!(i),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border(
                                  top: i >= width && shares(i - width)
                                      ? seam
                                      : edge,
                                  bottom:
                                      i + width < deal.cellCount &&
                                          shares(i + width)
                                      ? seam
                                      : edge,
                                  right: i % width < width - 1 && shares(i + 1)
                                      ? seam
                                      : edge,
                                  left: i % width > 0 && shares(i - 1)
                                      ? seam
                                      : edge,
                                ),
                              ),
                              child: Stack(
                                children: [
                                  if (digits[i] > 0)
                                    Center(
                                      child: Text(
                                        '${digits[i]}',
                                        style: TextStyle(
                                          color: colors.onCell,
                                          fontSize: unit * .53,
                                          fontWeight: fixed
                                              ? FontWeight.w900
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  if (id >= 0)
                                    Positioned(
                                      bottom: unit * .045,
                                      right: unit * .055,
                                      child: Text(
                                        String.fromCharCode(65 + id),
                                        style: TextStyle(
                                          color: colors.onCell,
                                          fontSize: unit * .22,
                                          fontWeight: FontWeight.bold,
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

  bool _oppositesWrong(int id) {
    final members = deal.cellsFor(regions, id);
    if (members.any((i) => digits[i] < 1)) return false;
    final fold = deal.fold(members);
    return fold == null || !deal.formsDie(fold, digits);
  }
}
