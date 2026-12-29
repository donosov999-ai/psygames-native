import 'package:flutter/material.dart';

import 'frame.dart';
import 'shikaku.dart';
import 'shikaku_board.dart';

/// Tatham supplies the correct-cell fills and the walls of each region.
/// Tint only those fills, keeping the original puzzle state and edge editor.
({PuzzleFrame frame, Map<int, Color> colours}) tintLegacyRectangles(
  PuzzleFrame frame,
  Map<int, Color> colours, {
  required bool dark,
  Color? garden,
}) {
  final rectangles = frame.ops.whereType<OpRect>().toList();
  // rect.c: each tile starts with a square grid primitive, then an inset
  // fill. A two-pixel line on either tile is a committed wall.
  final tiles = rectangles.where((r) => r.colour == 4 && r.w == r.h && r.w > 3);
  if (tiles.isEmpty) return (frame: frame, colours: colours);
  final unit = tiles.first.w - 1;
  final ox = tiles.map((r) => r.x).reduce((a, b) => a < b ? a : b);
  final oy = tiles.map((r) => r.y).reduce((a, b) => a < b ? a : b);
  final correct = {
    for (final r in rectangles)
      if (r.colour == 1 && r.w == unit - 1 && r.h == unit - 1)
        (x: (r.x - 1 - ox) ~/ unit, y: (r.y - 1 - oy) ~/ unit): r,
  };
  if (correct.isEmpty && garden == null) {
    return (frame: frame, colours: colours);
  }
  final walls = {
    for (final r in rectangles)
      if (r.colour == 2) (r.x, r.y, r.w, r.h),
  };
  bool wall(({int x, int y}) a, ({int x, int y}) b) {
    if (a.x != b.x) {
      final x = ox + (a.x > b.x ? a.x : b.x) * unit;
      final y = oy + a.y * unit;
      return walls.contains((x - 1, y, 2, unit + 1)) ||
          walls.contains((x, y, 2, unit + 1));
    }
    final x = ox + a.x * unit;
    final y = oy + (a.y > b.y ? a.y : b.y) * unit;
    return walls.contains((x, y - 1, unit + 1, 2)) ||
        walls.contains((x, y, unit + 1, 2));
  }

  final left = correct.keys.toSet();
  final regions = <ShikakuRect>[];
  final slots = <OpRect, int>{};
  while (left.isNotEmpty) {
    final first = left.first;
    left.remove(first);
    final queue = [first];
    var x1 = first.x, x2 = first.x, y1 = first.y, y2 = first.y;
    for (var i = 0; i < queue.length; i++) {
      final cell = queue[i];
      slots[correct[cell]!] = 100 + regions.length;
      if (cell.x < x1) x1 = cell.x;
      if (cell.x > x2) x2 = cell.x;
      if (cell.y < y1) y1 = cell.y;
      if (cell.y > y2) y2 = cell.y;
      for (final neighbor in [
        (x: cell.x - 1, y: cell.y),
        (x: cell.x + 1, y: cell.y),
        (x: cell.x, y: cell.y - 1),
        (x: cell.x, y: cell.y + 1),
      ]) {
        if (left.contains(neighbor) && !wall(cell, neighbor)) {
          left.remove(neighbor);
          queue.add(neighbor);
        }
      }
    }
    regions.add(ShikakuRect(x1, y1, x2, y2));
  }
  final fills = garden == null
      ? shikakuRegionFills(regions, colours[0]!, dark: dark)
      : [
          for (final (i, _) in regions.indexed)
            Color.lerp(colours[0], garden, [.32, .48, .61][i % 3])!,
        ];
  const regionSlot = 100;
  final blackInk = regionSlot + fills.length;
  final whiteInk = blackInk + 1;
  final leaf = whiteInk + 1;
  final shadedFrame = frame.ops.expand<PuzzleOp>((op) sync* {
    if (op is OpRect) {
      if (slots[op] case final slot?) {
        yield OpRect(op.x, op.y, op.w, op.h, slot);
        return;
      }
    }
    if (op is OpText && op.colour == 3 && op.x >= ox && op.y >= oy) {
      if (garden != null) {
        final n = (unit * .13).round();
        final x = op.x + (unit * .29).round();
        final y = op.y + (unit * .26).round();
        if (n > 1) {
          yield OpPoly(leaf, leaf, [
            x - n,
            y + n,
            x - n,
            y,
            x,
            y - n,
            x + n,
            y - n,
            x + n,
            y,
            x,
            y + n,
          ]);
        }
      }
      final tile = correct[(x: (op.x - ox) ~/ unit, y: (op.y - oy) ~/ unit)];
      if (slots[tile] case final slot?) {
        final ink = shikakuRegionInk(fills[slot - regionSlot]);
        yield OpText(
          op.x,
          op.y,
          op.size,
          op.align,
          ink == Colors.black ? blackInk : whiteInk,
          op.text,
        );
        return;
      }
    }
    yield op;
  }).toList();
  return (
    frame: PuzzleFrame(shadedFrame, frame.unknown),
    colours: {
      ...colours,
      for (final (i, fill) in fills.indexed) regionSlot + i: fill,
      blackInk: Colors.black,
      whiteInk: Colors.white,
      if (garden != null) leaf: Color.lerp(garden, colours[3], .48)!,
    },
  );
}
