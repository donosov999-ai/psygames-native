import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import 'model.dart';
import 'pento_paint.dart';
import 'pentonuri.dart';
import 'piece_art.dart';

class PentoPaintField extends StatelessWidget {
  const PentoPaintField(this.board, {super.key, this.onCell});
  final PentoPaintBoard board;
  final ValueChanged<Cell>? onCell;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: LayoutBuilder(
      builder: (context, limits) {
        final puzzle = board.puzzle;
        final rows = puzzle is PentoPaintPuzzle
            ? puzzle.rows
            : List<List<int>>.filled(puzzle.height, const []);
        final columns = puzzle is PentoPaintPuzzle
            ? puzzle.columns
            : const <List<int>>[];
        final left = rows.fold(0, (n, clue) => max(n, clue.length)) * .46;
        final top = columns.fold(0, (n, clue) => max(n, clue.length)) * .44;
        final size = min(
          48.0,
          min(
            limits.maxWidth / (puzzle.width + left),
            limits.maxHeight / (puzzle.height + top),
          ),
        );
        final colors = GamePlaySurface.boardOf(context);
        final owners = {
          for (final (index, cell) in board.moves.indexed) cell: index ~/ 5,
        };
        Widget number(int value) => Text(
          '$value',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.onCell,
            fontSize: size * .37,
            fontWeight: FontWeight.w700,
            height: 1.03,
          ),
        );

        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: size * left),
                  for (final clue in columns)
                    SizedBox(
                      width: size,
                      height: size * top,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [for (final value in clue) number(value)],
                      ),
                    ),
                ],
              ),
              for (final (y, clue) in rows.indexed)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: size * left,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          for (final value in clue)
                            SizedBox(width: size * .46, child: number(value)),
                        ],
                      ),
                    ),
                    for (var x = 0; x < puzzle.width; x++)
                      _cell(Cell(x, y), size, owners),
                  ],
                ),
            ],
          ),
        );
      },
    ),
  );

  Widget _cell(Cell cell, double size, Map<Cell, int> owners) => Builder(
    builder: (context) {
      final colors = GamePlaySurface.boardOf(context);
      final owner = owners[cell];
      final marked = board.marks[cell];
      final puzzle = board.puzzle;
      final label = puzzle is PentonuriPuzzle ? puzzle.labels[cell] : null;
      final fill = switch ((owner, marked)) {
        (final int region, _) => Color.lerp(
          colors.cell,
          placementPieceColor(region),
          .62,
        )!,
        (null, true) => colors.inkPlaced,
        _ => colors.cell,
      };
      return GestureDetector(
        key: ValueKey('pento-paint-cell-${cell.x}-${cell.y}'),
        onTap: onCell == null ? null : () => onCell!(cell),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: colors.boardLineStrong, width: .6),
          ),
          child: label != null
              ? Text(
                  label,
                  style: TextStyle(
                    color: fill.computeLuminance() > .19
                        ? const Color(0xFF102133)
                        : const Color(0xFFF8F6F1),
                    fontWeight: FontWeight.w800,
                    fontSize: size * (label.length >= 3 ? .29 : .42),
                  ),
                )
              : marked == false
              ? Icon(Icons.close, size: size * .46, color: colors.onCell)
              : null,
        ),
      );
    },
  );
}
