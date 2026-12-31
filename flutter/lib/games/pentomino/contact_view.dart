import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import 'contact_packing.dart';
import 'model.dart';
import 'piece_art.dart';

class ContactClues extends StatelessWidget {
  const ContactClues({super.key, required this.puzzle, required this.cellSize});

  final ContactPuzzle puzzle;
  final double cellSize;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: Size(puzzle.width * cellSize, puzzle.height * cellSize),
      painter: _CluePainter(
        puzzle,
        cellSize,
        GamePlaySurface.boardOf(context).inkPlaced,
      ),
    ),
  );
}

class _CluePainter extends CustomPainter {
  const _CluePainter(this.puzzle, this.cellSize, this.ink);
  final ContactPuzzle puzzle;
  final double cellSize;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = ink
      ..strokeWidth = math.max(2.5, cellSize * .08)
      ..strokeCap = StrokeCap.round;
    Offset point(Cell cell) => Offset(cell.x * cellSize, cell.y * cellSize);
    for (final vertex in puzzle.dots) {
      canvas.drawCircle(point(vertex), math.max(3, cellSize * .09), pen);
    }
    for (final edge in puzzle.borders) {
      final start = point(edge.vertex);
      final delta = edge.horizontal ? Offset(cellSize, 0) : Offset(0, cellSize);
      canvas.drawLine(start + delta * .12, start + delta * .88, pen);
    }
  }

  @override
  bool shouldRepaint(_CluePainter oldDelegate) =>
      puzzle != oldDelegate.puzzle ||
      cellSize != oldDelegate.cellSize ||
      ink != oldDelegate.ink;
}

class PlacementPreview extends StatelessWidget {
  const PlacementPreview(
    this.puzzle, {
    super.key,
    this.placed = const {},
    this.highlight,
    this.showPieces = false,
  });

  final PlacementPuzzle puzzle;
  final Map<int, Set<Cell>> placed;
  final int? highlight;
  final bool showPieces;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final height = math.min(constraints.maxHeight, 174.0);
      final tray = showPieces ? math.min(38.0, height * .30) : 0.0;
      final size = math.min(
        constraints.maxWidth / puzzle.width,
        (height - tray) / puzzle.height,
      );
      final colors = GamePlaySurface.boardOf(context);
      final owners = {
        for (final entry in placed.entries)
          for (final cell in entry.value) cell: entry.key,
      };
      final board = Stack(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var y = 0; y < puzzle.height; y++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var x = 0; x < puzzle.width; x++)
                      Container(
                        width: size,
                        height: size,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: switch (owners[Cell(x, y)]) {
                            null
                                when puzzle.encloseMarkedCells &&
                                    puzzle.blocked.contains(Cell(x, y)) =>
                              colors.stimulusField,
                            null => colors.cellAlt,
                            final owner when owner == highlight =>
                              colors.selected,
                            _ => colors.inkPlaced,
                          },
                          border: Border.all(
                            color: colors.boardLine,
                            width: .5,
                          ),
                        ),
                        child: switch ((
                          puzzle.blocked.contains(Cell(x, y)),
                          puzzle.sight?.clues[Cell(x, y)],
                        )) {
                          (true, _) when !puzzle.encloseMarkedCells => Icon(
                            Icons.close,
                            color: colors.inkPlaced,
                            size: size * .55,
                          ),
                          (false, final int number) => Text(
                            '$number',
                            style: TextStyle(
                              color: colors.onCell,
                              fontSize: size * .48,
                            ),
                          ),
                          _ => null,
                        },
                      ),
                  ],
                ),
            ],
          ),
          if (puzzle.contact case final contact?)
            ContactClues(puzzle: contact, cellSize: size),
        ],
      );
      return Center(
        child: !showPieces
            ? board
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  board,
                  SizedBox(
                    key: const Key('pento-preview-pieces'),
                    height: tray,
                    child: Row(
                      children: [
                        for (final (i, piece) in puzzle.pieces.indexed)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(3, 5, 3, 0),
                              child: LayoutBuilder(
                                builder: (context, space) {
                                  final xs = piece.map((cell) => cell.x);
                                  final ys = piece.map((cell) => cell.y);
                                  final left = xs.reduce(math.min);
                                  final top = ys.reduce(math.min);
                                  final width = xs.reduce(math.max) - left + 1;
                                  final height = ys.reduce(math.max) - top + 1;
                                  final unit = math.min(
                                    space.maxWidth / width,
                                    space.maxHeight / height,
                                  );
                                  return Center(
                                    child: SizedBox(
                                      width: width * unit,
                                      height: height * unit,
                                      child: Stack(
                                        children: [
                                          for (final cell in piece)
                                            Positioned(
                                              left: (cell.x - left) * unit,
                                              top: (cell.y - top) * unit,
                                              width: unit,
                                              height: unit,
                                              child: CustomPaint(
                                                painter: PlacementFace(
                                                  colors,
                                                  placementPieceColor(i),
                                                  joints:
                                                      (piece.contains(
                                                            cell +
                                                                const Cell(
                                                                  0,
                                                                  -1,
                                                                ),
                                                          )
                                                          ? pieceTop
                                                          : 0) |
                                                      (piece.contains(
                                                            cell +
                                                                const Cell(
                                                                  1,
                                                                  0,
                                                                ),
                                                          )
                                                          ? pieceRight
                                                          : 0) |
                                                      (piece.contains(
                                                            cell +
                                                                const Cell(
                                                                  0,
                                                                  1,
                                                                ),
                                                          )
                                                          ? pieceBottom
                                                          : 0) |
                                                      (piece.contains(
                                                            cell +
                                                                const Cell(
                                                                  -1,
                                                                  0,
                                                                ),
                                                          )
                                                          ? pieceLeft
                                                          : 0),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
      );
    },
  );
}
