import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import 'garland.dart';
import 'model.dart';
import 'piece_art.dart';

class GarlandField extends StatelessWidget {
  const GarlandField(
    this.round,
    this.side, {
    super.key,
    this.onCell,
    this.sizeLimit = 390,
  });

  final GarlandRound round;
  final GarlandSide side;
  final ValueChanged<Cell>? onCell;
  final double sizeLimit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final puzzle = round.level;
      final colors = GamePlaySurface.boardOf(context);
      final extras = round.extraFor(side);
      final sideSize = min(sizeLimit, min(bounds.maxWidth, bounds.maxHeight));
      final cellSize = sideSize / max(puzzle.width, puzzle.height);
      final owners = {
        for (final entry in round.board(side).placed.entries)
          for (final cell in entry.value) cell: entry.key,
      };

      Widget cell(Cell point) {
        final piece = owners[point];
        final number = extras[point] ?? puzzle.printed[point];
        final extra = extras.containsKey(point);
        return GestureDetector(
          key: ValueKey('garland-cell-${point.x}-${point.y}'),
          onTap: onCell == null ? null : () => onCell!(point),
          child: Container(
            width: cellSize,
            height: cellSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: piece != null
                  ? Color.lerp(colors.cell, placementPieceColor(piece), .62)
                  : extra
                  ? colors.reward.withValues(alpha: .30)
                  : colors.cell,
              border: Border.all(color: colors.boardLineStrong, width: .55),
            ),
            child: number == null
                ? null
                : Text(
                    '$number',
                    style: TextStyle(
                      color: colors.onCell,
                      fontSize: cellSize * .43,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
        );
      }

      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var y = 0; y < puzzle.height; y++)
              Row(
                textDirection: TextDirection.ltr,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var x = 0; x < puzzle.width; x++) cell(Cell(x, y)),
                ],
              ),
          ],
        ),
      );
    },
  );
}

class GarlandClueBadge extends StatelessWidget {
  const GarlandClueBadge(this.clues, {super.key});

  final Map<Cell, int> clues;

  @override
  Widget build(BuildContext context) {
    final width = clues.keys.map((cell) => cell.x + 1).reduce(max);
    final height = clues.keys.map((cell) => cell.y + 1).reduce(max);
    final colors = GamePlaySurface.boardOf(context);
    const tile = 17.0;
    return SizedBox(
      width: width * tile,
      height: height * tile,
      child: Stack(
        children: [
          for (final MapEntry(key: cell, value: clue) in clues.entries)
            Positioned(
              left: cell.x * tile,
              top: cell.y * tile,
              child: Container(
                width: tile,
                height: tile,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.reward.withValues(alpha: .30),
                  border: Border.all(color: colors.boardLineStrong, width: .6),
                ),
                child: Text(
                  '$clue',
                  style: TextStyle(color: colors.onCell, fontSize: 10),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
