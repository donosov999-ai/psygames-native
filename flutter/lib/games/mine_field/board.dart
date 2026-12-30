import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import '../../shell/l10n.dart';
import 'model.dart';

class MineFieldBoard extends StatelessWidget {
  const MineFieldBoard({
    super.key,
    required this.round,
    this.onCell,
    this.rejected,
  });

  final MineFieldRound round;
  final ValueChanged<int>? onCell;
  final int? rejected;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final puzzle = round.puzzle;
    final mines = round.mines;
    final path = round.path;
    final atExit = path.last == puzzle.end;
    final conflictingClues = {
      for (final entry in puzzle.clues.entries)
        if (puzzle.nearbyMines(entry.key, mines) > entry.value ||
            atExit && puzzle.nearbyMines(entry.key, mines) != entry.value)
          entry.key,
    };
    return LayoutBuilder(
      builder: (context, bounds) {
        final extent = math.min(bounds.maxWidth, bounds.maxHeight);
        final unit = extent / puzzle.side;
        return Center(
          child: SizedBox.square(
            dimension: extent,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (var cell = 0; cell < puzzle.side * puzzle.side; cell++)
                    Positioned(
                      left: (cell % puzzle.side) * unit,
                      top: (cell ~/ puzzle.side) * unit,
                      width: unit,
                      height: unit,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color:
                              (cell == rejected ||
                                  conflictingClues.contains(cell))
                              ? colors.wrongFill
                              : puzzle.clues.containsKey(cell)
                              ? colors.cellAlt
                              : colors.cell,
                          border: Border.all(
                            color: colors.boardLine,
                            width: .65,
                          ),
                        ),
                        child: Center(
                          child: puzzle.clues.containsKey(cell)
                              ? FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${puzzle.clues[cell]}',
                                    style: TextStyle(
                                      color: conflictingClues.contains(cell)
                                          ? colors.wrongInk
                                          : colors.onCell,
                                      fontWeight: FontWeight.w700,
                                      fontSize: unit * .39,
                                    ),
                                  ),
                                )
                              : mines.contains(cell)
                              ? Icon(
                                  Icons.warning_rounded,
                                  size: unit * .52,
                                  color: colors.wrongInk,
                                )
                              : null,
                        ),
                      ),
                    ),
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _MineFieldPath(
                        side: puzzle.side,
                        cells: path,
                        source: puzzle.start,
                        goal: puzzle.end,
                        ink: colors.selected,
                      ),
                    ),
                  ),
                  if (onCell != null)
                    for (var cell = 0; cell < puzzle.side * puzzle.side; cell++)
                      Positioned(
                        left: (cell % puzzle.side) * unit,
                        top: (cell ~/ puzzle.side) * unit,
                        width: unit,
                        height: unit,
                        child: Semantics(
                          button: true,
                          label:
                              puzzle.clues[cell]?.toString() ??
                              (cell == puzzle.start
                                  ? L.t('start')
                                  : cell == puzzle.end
                                  ? L.t('worldMineFieldExit')
                                  : mines.contains(cell)
                                  ? L.t('worldMineFieldMine')
                                  : '${cell ~/ puzzle.side + 1}, ${cell % puzzle.side + 1}'),
                          child: GestureDetector(
                            key: ValueKey('mine-field-$cell'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onCell!(cell),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MineFieldPath extends CustomPainter {
  const _MineFieldPath({
    required this.side,
    required this.cells,
    required this.source,
    required this.goal,
    required this.ink,
  });

  final int side;
  final List<int> cells;
  final int source, goal;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / side;
    Offset at(int cell) =>
        Offset((cell % side + .5) * unit, (cell ~/ side + .5) * unit);
    final stroke = Paint()
      ..color = ink
      ..strokeWidth = unit * .15
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(at(cells.first).dx, at(cells.first).dy);
    for (final cell in cells.skip(1)) {
      path.lineTo(at(cell).dx, at(cell).dy);
    }
    canvas.drawPath(path, stroke);
    canvas.drawCircle(at(source), unit * .21, Paint()..color = ink);
    canvas.drawCircle(at(goal), unit * .22, stroke..strokeWidth = unit * .09);
  }

  @override
  bool shouldRepaint(_MineFieldPath old) =>
      old.cells != cells ||
      old.side != side ||
      old.source != source ||
      old.goal != goal ||
      old.ink != ink;
}
