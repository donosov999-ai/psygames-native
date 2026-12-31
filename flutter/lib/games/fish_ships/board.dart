import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import '../logical_fleet/model.dart';
import 'model.dart';

class FishShipsBoard extends StatelessWidget {
  const FishShipsBoard({
    super.key,
    required this.deal,
    required this.origins,
    this.hulls = const {},
    this.lines = const [],
    this.draft = const [],
    this.selectedPart,
    this.focusedPart,
    this.rejected,
    this.onCell,
  });

  final FishShipsDeal deal;
  final List<FleetCell> origins;
  final Set<FishCell> hulls;
  final List<List<FishCell>> lines;
  final List<FishCell> draft;
  final int? selectedPart;
  final int? focusedPart;
  final FishCell? rejected;
  final ValueChanged<FishCell>? onCell;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final positions = deal.positions(origins)!;
    final cells = {
      for (final entry in positions.entries)
        if (focusedPart == null || entry.value.part == focusedPart)
          entry.key: entry.value,
    };
    final north = cells.keys.map((p) => p.row).reduce(math.min);
    final west = cells.keys.map((p) => p.column).reduce(math.min);
    final rows = cells.keys.map((p) => p.row).reduce(math.max) - north + 1;
    final cols = cells.keys.map((p) => p.column).reduce(math.max) - west + 1;
    final startCells = {
      for (final (i, part) in deal.parts.indexed)
        i: part.cells.reduce(
          (a, b) =>
              a.row < b.row || a.row == b.row && a.column < b.column ? a : b,
        ),
    };
    return LayoutBuilder(
      builder: (_, limits) {
        final unit = math.min(limits.maxWidth / cols, limits.maxHeight / rows);
        Offset midpoint(FishCell cell) {
          final global = deal.global(cell, origins);
          return Offset(
            (global.column - west + .5) * unit,
            (global.row - north + .5) * unit,
          );
        }

        return Center(
          child: SizedBox(
            width: cols * unit,
            height: rows * unit,
            child: ClipRect(
              child: Stack(
                children: [
                  for (final entry in cells.entries)
                    Positioned(
                      left: (entry.key.column - west) * unit,
                      top: (entry.key.row - north) * unit,
                      width: unit,
                      height: unit,
                      child: Builder(
                        builder: (_) {
                          final part = deal.parts[entry.value.part];
                          final selected = selectedPart == entry.value.part;
                          final local = entry.value.cell;
                          final count = part.clue[local];
                          final length = part.anglers[local];
                          final hull = hulls.contains(entry.value);
                          final failed = entry.value == rejected;
                          final seam = BorderSide(
                            color: failed
                                ? colors.wrong
                                : colors.boardLineStrong,
                            width: failed ? 2.3 : 1.4,
                          );
                          final grid = BorderSide(
                            color: colors.boardLine,
                            width: .7,
                          );
                          bool samePart(int dr, int dc) =>
                              cells[fishOffset(entry.key, (
                                    row: dr,
                                    column: dc,
                                  ))]
                                  ?.part ==
                              entry.value.part;
                          final shade = selected
                              ? Color.lerp(colors.cell, colors.selected, .25)!
                              : entry.value.part.isEven
                              ? colors.cell
                              : colors.cellAlt;
                          const labelSize = .45;
                          final digitStyle = TextStyle(
                            color: count != null
                                ? const Color(0xFFFFFFFF)
                                : hull
                                ? colors.onStrong
                                : colors.onCell,
                            fontSize: unit * labelSize,
                            fontWeight: FontWeight.w800,
                          );

                          return Material(
                            color: count == null
                                ? failed
                                      ? colors.wrongFill
                                      : shade
                                : const Color(0xFF202A34),
                            child: InkWell(
                              key: ValueKey(
                                'fish-ships-cell-${entry.value.part}-${local.row}-${local.column}',
                              ),
                              onTap: onCell == null
                                  ? null
                                  : () => onCell!(entry.value),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  border: failed
                                      ? Border.fromBorderSide(seam)
                                      : Border(
                                          top: samePart(-1, 0) ? grid : seam,
                                          right: samePart(0, 1) ? grid : seam,
                                          bottom: samePart(1, 0) ? grid : seam,
                                          left: samePart(0, -1) ? grid : seam,
                                        ),
                                ),
                                child: Stack(
                                  children: [
                                    if (hull)
                                      Positioned.fill(
                                        left:
                                            hulls.contains((
                                              part: entry.value.part,
                                              cell: fishOffset(local, (
                                                row: 0,
                                                column: -1,
                                              )),
                                            ))
                                            ? 0
                                            : unit * .16,
                                        right:
                                            hulls.contains((
                                              part: entry.value.part,
                                              cell: fishOffset(local, (
                                                row: 0,
                                                column: 1,
                                              )),
                                            ))
                                            ? 0
                                            : unit * .16,
                                        top:
                                            hulls.contains((
                                              part: entry.value.part,
                                              cell: fishOffset(local, (
                                                row: -1,
                                                column: 0,
                                              )),
                                            ))
                                            ? 0
                                            : unit * .16,
                                        bottom:
                                            hulls.contains((
                                              part: entry.value.part,
                                              cell: fishOffset(local, (
                                                row: 1,
                                                column: 0,
                                              )),
                                            ))
                                            ? 0
                                            : unit * .16,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: colors.selected,
                                            borderRadius: BorderRadius.circular(
                                              unit * .13,
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (count != null)
                                      Center(
                                        child: Text(
                                          '$count',
                                          style: digitStyle,
                                        ),
                                      ),
                                    if (length != null)
                                      Center(
                                        child: Container(
                                          alignment: Alignment.center,
                                          width: unit * .72,
                                          height: unit * .72,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: shade,
                                            border: Border.all(
                                              color: colors.boardLineStrong,
                                            ),
                                          ),
                                          child: Text(
                                            '$length',
                                            style: digitStyle,
                                          ),
                                        ),
                                      ),
                                    if (part.fish.contains(local))
                                      Center(
                                        child: Icon(
                                          Icons.set_meal_outlined,
                                          size: unit * .64,
                                          color: colors.onCell,
                                        ),
                                      ),
                                    if (local == (row: 0, column: 0) ||
                                        startCells[entry.value.part] == local)
                                      Positioned(
                                        left: unit * .04,
                                        top: unit * .015,
                                        child: Text(
                                          String.fromCharCode(
                                            65 + entry.value.part,
                                          ),
                                          style: TextStyle(
                                            color: digitStyle.color,
                                            fontWeight: FontWeight.w900,
                                            fontSize: unit * .28,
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
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _FishingLines(
                          ready: [
                            for (final line in lines)
                              line.map(midpoint).toList(),
                          ],
                          draft: draft.map(midpoint).toList(),
                          lineColor: colors.correct,
                          draftColor: colors.selected,
                          unit: unit,
                        ),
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

class _FishingLines extends CustomPainter {
  _FishingLines({
    required this.ready,
    required this.draft,
    required this.lineColor,
    required this.draftColor,
    required this.unit,
  });

  final List<List<Offset>> ready;
  final List<Offset> draft;
  final Color lineColor;
  final Color draftColor;
  final double unit;

  void _draw(Canvas canvas, List<Offset> points, Color color) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = unit * .13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      var point = points[i];
      if (i == 0 || i == points.length - 1) {
        final offset = (points[i == 0 ? 1 : i - 1] - point);
        point += offset / offset.distance * unit * .32;
      }
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final line in ready) {
      _draw(canvas, line, lineColor);
    }
    _draw(canvas, draft, draftColor);
  }

  @override
  bool shouldRepaint(covariant _FishingLines oldDelegate) =>
      oldDelegate.ready != ready ||
      oldDelegate.draft != draft ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.draftColor != draftColor ||
      oldDelegate.unit != unit;
}
