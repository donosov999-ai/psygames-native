import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import 'model.dart';

class DominoHitoriBoard extends StatelessWidget {
  const DominoHitoriBoard({
    super.key,
    required this.puzzle,
    this.shaded = const {},
    this.onTap,
  });

  final DominoHitoriPuzzle puzzle;
  final Set<int> shaded;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = GamePlaySurface.boardOf(context);
    final components = puzzle.dominoComponents(shaded).toList();
    final joined = {
      for (final part in components.where((part) => part.length == 2))
        for (final cell in part)
          cell: part.firstWhere((other) => other != cell),
    };
    final invalid = {
      for (final part in components.where((part) => part.length > 2)) ...part,
    };
    final duplicates = puzzle.duplicates(shaded);
    return LayoutBuilder(
      builder: (context, constraints) {
        final extent = math.min(constraints.maxWidth, constraints.maxHeight);
        final side = extent / puzzle.side;
        return Center(
          child: SizedBox.square(
            dimension: extent,
            child: Stack(
              children: [
                for (var index = 0; index < puzzle.numbers.length; index++)
                  Positioned(
                    left: index % puzzle.side * side,
                    top: index ~/ puzzle.side * side,
                    width: side,
                    height: side,
                    child: _Tile(
                      index: index,
                      side: side,
                      width: puzzle.side,
                      number: puzzle.numbers[index],
                      partner: joined[index],
                      shaded: shaded.contains(index),
                      invalid: invalid.contains(index),
                      duplicate: duplicates.contains(index),
                      onTap: onTap == null ? null : () => onTap!(index),
                      stone: theme.selected,
                      paper: theme.cell,
                      border: theme.boardLineStrong,
                      text: theme.onCell,
                      highlight: theme.wrongFill,
                      warning: theme.wrongInk,
                      darkInk: theme.onStrong,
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

class _Tile extends StatelessWidget {
  const _Tile({
    required this.index,
    required this.side,
    required this.width,
    required this.number,
    required this.partner,
    required this.shaded,
    required this.invalid,
    required this.duplicate,
    required this.onTap,
    required this.stone,
    required this.paper,
    required this.border,
    required this.text,
    required this.highlight,
    required this.warning,
    required this.darkInk,
  });

  final int index, width, number;
  final int? partner;
  final double side;
  final bool shaded, invalid, duplicate;
  final VoidCallback? onTap;
  final Color stone, paper, border, text, highlight, warning, darkInk;

  @override
  Widget build(BuildContext context) {
    final edge = BorderSide(color: border, width: .75);
    final showDuplicate = duplicate && !shaded;
    return Semantics(
      label: '$number',
      selected: shaded,
      button: onTap != null,
      child: Material(
        color: invalid
            ? highlight
            : shaded
            ? stone
            : paper,
        child: InkWell(
          key: ValueKey('domino-hitori-cell-$index'),
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: partner == index - width ? BorderSide.none : edge,
                right: partner == index + 1 ? BorderSide.none : edge,
                bottom: partner == index + width ? BorderSide.none : edge,
                left: partner == index - 1 ? BorderSide.none : edge,
              ),
            ),
            child: Center(
              child: Text(
                '$number',
                style: TextStyle(
                  color: invalid || showDuplicate
                      ? warning
                      : shaded
                      ? darkInk
                      : text,
                  fontSize: side * .43,
                  fontWeight: showDuplicate ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
