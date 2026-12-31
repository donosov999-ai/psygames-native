import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import 'model.dart';
import 'partition.dart';
import 'piece_art.dart';

class DeshonField extends StatelessWidget {
  const DeshonField(this.board, {super.key, this.onCell});

  final DeshonBoard board;
  final ValueChanged<Cell>? onCell;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final puzzle = board.puzzle;
      final colors = GamePlaySurface.boardOf(context);
      final size = min(
        52.0,
        min(
          box.maxWidth / (puzzle.width + 2),
          box.maxHeight / (puzzle.height + 2),
        ),
      );
      final owners = {
        for (final (index, cell) in board.moves.indexed) cell: index ~/ 5,
      };
      final clues = {
        for (final clue in puzzle.paths) _outside(clue.entry): clue.length,
      };
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var y = -1; y <= puzzle.height; y++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var x = -1; x <= puzzle.width; x++)
                    if (puzzle.contains(Cell(x, y)))
                      _cell(Cell(x, y), size, owners)
                    else
                      SizedBox.square(
                        dimension: size,
                        child: Center(
                          child: switch (clues[Cell(x, y)]) {
                            final int length => Text(
                              '$length',
                              style: TextStyle(
                                color: colors.inkPlaced,
                                fontWeight: FontWeight.w700,
                                fontSize: size * .46,
                              ),
                            ),
                            null => null,
                          },
                        ),
                      ),
                ],
              ),
          ],
        ),
      );
    },
  );

  Cell _outside(Cell entry) {
    if (entry.y == 0) return Cell(entry.x, -1);
    if (entry.y == board.puzzle.height - 1) {
      return Cell(entry.x, board.puzzle.height);
    }
    return Cell(entry.x == 0 ? -1 : board.puzzle.width, entry.y);
  }

  Widget _cell(Cell cell, double size, Map<Cell, int> owners) => Builder(
    builder: (context) {
      final colors = GamePlaySurface.boardOf(context);
      final owner = owners[cell];
      BorderSide side(Cell neighbor) => BorderSide(
        color: owner != null && owner == owners[neighbor]
            ? colors.boardLine
            : colors.boardLineStrong,
        width: owner != null && owner == owners[neighbor] ? .35 : .9,
      );
      final label = board.puzzle.letters[cell];
      return GestureDetector(
        key: ValueKey('deshon-cell-${cell.x}-${cell.y}'),
        onTap: onCell == null ? null : () => onCell!(cell),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: owner == null
                ? colors.cell
                : Color.lerp(colors.cell, placementPieceColor(owner), .54),
            border: Border(
              top: side(cell + const Cell(0, -1)),
              bottom: side(cell + const Cell(0, 1)),
              left: side(cell + const Cell(-1, 0)),
              right: side(cell + const Cell(1, 0)),
            ),
          ),
          child: label == null
              ? null
              : Text(
                  label,
                  style: TextStyle(
                    color: colors.onCell,
                    fontSize: size * .46,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
      );
    },
  );
}

class DeshonShapeLegend extends StatelessWidget {
  const DeshonShapeLegend(this.letters, {super.key});

  final Iterable<String> letters;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final letter in letters.toSet())
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(letter, style: TextStyle(color: colors.onCell)),
              const SizedBox(width: 5),
              SizedBox(
                width: 36,
                height: 36,
                child: Stack(
                  children: [
                    for (final cell in pentominoShapes[letter]!)
                      Positioned(
                        left: cell.x * 7,
                        top: cell.y * 7,
                        child: ColoredBox(
                          color: colors.inkPlaced,
                          child: const SizedBox.square(dimension: 6),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}
