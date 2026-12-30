import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import 'model.dart';
import 'piece_art.dart';
import 'statue_park.dart';

class StatueParkField extends StatelessWidget {
  const StatueParkField({
    super.key,
    required this.puzzle,
    this.areas = const [],
    this.pieces = const [],
    this.onCell,
  });

  final StatueParkPuzzle puzzle;
  final List<Set<Cell>> areas;
  final List<StatuePiece> pieces;
  final ValueChanged<Cell>? onCell;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: LayoutBuilder(
      builder: (context, bounds) {
        final edge = puzzle.quadrants == null ? 0.0 : .38;
        final cellSize = min(
          56.0,
          min(
            bounds.maxWidth / (puzzle.width + 2 * edge),
            bounds.maxHeight / (puzzle.height + 2 * edge),
          ),
        );
        final margin = edge * cellSize;
        final owners = {
          for (final (index, piece) in pieces.indexed)
            for (final cell in piece.cells) cell: index,
        };
        final membership = {
          for (final (index, area) in areas.indexed)
            for (final cell in area) cell: index,
        };
        final colors = GamePlaySurface.boardOf(context);
        Widget ruleSign(double column, double row) => Positioned(
          left: margin + column * cellSize - cellSize * .15,
          top: margin + row * cellSize - cellSize * .15,
          child: Container(
            alignment: Alignment.center,
            height: cellSize * .3,
            width: cellSize * .3,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              color: colors.cellAlt,
            ),
            child: Text(
              '=',
              style: TextStyle(
                fontSize: cellSize * .24,
                height: 1,
                color: colors.onCell,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        );

        return Center(
          child: SizedBox(
            width: cellSize * puzzle.width + margin * 2,
            height: cellSize * puzzle.height + margin * 2,
            child: Stack(
              children: [
                Positioned(
                  left: margin,
                  top: margin,
                  child: Column(
                    children: [
                      for (var y = 0; y < puzzle.height; y++)
                        Row(
                          children: [
                            for (var x = 0; x < puzzle.width; x++)
                              _cell(Cell(x, y), cellSize, membership, owners),
                          ],
                        ),
                    ],
                  ),
                ),
                IgnorePointer(
                  child: Stack(
                    children: [
                      for (final seam in puzzle.seams.where(
                        (seam) => seam.equal,
                      )) ...[
                        if (seam.first.y == seam.second.y)
                          if ((seam.first.x - seam.second.x).abs() == 1)
                            ruleSign(
                              max(seam.first.x, seam.second.x).toDouble(),
                              seam.first.y + .5,
                            )
                          else ...[
                            ruleSign(0, seam.first.y + .5),
                            ruleSign(
                              puzzle.width.toDouble(),
                              seam.first.y + .5,
                            ),
                          ]
                        else if ((seam.first.y - seam.second.y).abs() == 1)
                          ruleSign(
                            seam.first.x + .5,
                            max(seam.first.y, seam.second.y).toDouble(),
                          )
                        else ...[
                          ruleSign(seam.first.x + .5, 0),
                          ruleSign(seam.first.x + .5, puzzle.height.toDouble()),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _cell(
    Cell cell,
    double size,
    Map<Cell, int> membership,
    Map<Cell, int> owners,
  ) => Builder(
    builder: (context) {
      final colors = GamePlaySurface.boardOf(context);
      final area = membership[cell];
      final owner = owners[cell];
      final black = puzzle.blackCircles.contains(cell);
      final white = puzzle.whiteCircles.contains(cell);
      BorderSide side(Cell neighbor) {
        final boundary = area != membership[neighbor];
        return BorderSide(
          color: boundary ? colors.boardLineStrong : colors.boardLine,
          width: boundary ? 1.4 : .45,
        );
      }

      return GestureDetector(
        key: ValueKey('statue-cell-${cell.x}-${cell.y}'),
        onTap: onCell == null ? null : () => onCell!(cell),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: owner != null
                ? Color.lerp(colors.cell, placementPieceColor(owner), .62)
                : area == null || area.isEven
                ? colors.cell
                : colors.cellAlt,
            border: Border(
              top: side(cell + const Cell(0, -1)),
              bottom: side(cell + const Cell(0, 1)),
              left: side(cell + const Cell(-1, 0)),
              right: side(cell + const Cell(1, 0)),
            ),
          ),
          child: black || white
              ? Container(
                  width: size * .28,
                  height: size * .28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: black
                        ? colors.stimulusField
                        : const Color(0xFFF8F6F1),
                    border: Border.all(color: colors.onCell, width: 1.1),
                  ),
                )
              : null,
        ),
      );
    },
  );
}

class StatueShapeBadge extends StatelessWidget {
  const StatueShapeBadge(this.cells, {super.key});
  final Piece cells;

  @override
  Widget build(BuildContext context) {
    final size =
        30.0 /
        max(
          cells.map((cell) => cell.x + 1).reduce(max),
          cells.map((cell) => cell.y + 1).reduce(max),
        );
    final colors = GamePlaySurface.boardOf(context);
    return SizedBox.square(
      dimension: 32,
      child: Stack(
        children: [
          for (final cell in cells)
            Positioned(
              left: cell.x * size,
              top: cell.y * size,
              child: ColoredBox(
                color: colors.inkPlaced,
                child: SizedBox.square(dimension: size - 1),
              ),
            ),
        ],
      ),
    );
  }
}
