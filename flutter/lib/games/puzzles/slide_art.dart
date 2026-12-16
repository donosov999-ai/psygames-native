part of 'frame.dart';

typedef SlideCell = ({
  Rect rect,
  bool target,
  bool gate,
  bool wall,
  int? role,
  List<bool> joins,
});

/// The pinned Slide renderer emits a row-major run per tile. Its center and
/// edge strips distinguish the footprint of a piece from the floor and walls.
/// The original frame remains usable if that drawing protocol changes.
class SlideArt {
  SlideArt._(this.tile, this.columns, this.cells);

  final double tile;
  final int columns;
  final List<SlideCell> cells;

  Rect get viewport => Rect.fromLTWH(
    cells.first.rect.left - tile * .09,
    cells.first.rect.top - tile * .09,
    columns * tile + tile * .18,
    cells.length ~/ columns * tile + tile * .18,
  );

  static SlideArt? parse(PuzzleFrame frame, ({int w, int h}) size) {
    if (frame.unknown.isNotEmpty || frame.ops.isEmpty) return null;
    final header = frame.ops.first;
    var cursor =
        header is OpRect &&
            header.x == 0 &&
            header.y == 0 &&
            header.w == size.w &&
            header.h == size.h &&
            header.colour == 0
        ? 1
        : 0;
    if (cursor == frame.ops.length) return null;
    final first = frame.ops[cursor];
    if (first is! OpRect ||
        first.w < 16 ||
        first.w != first.h ||
        first.x != first.w ~/ 2 ||
        first.y != first.x) {
      return null;
    }
    final t = first.w;
    final cols = (size.w - first.x * 2) ~/ t;
    final rows = (size.h - first.y * 2) ~/ t;
    if (cols < 1 || rows < 1) return null;
    final cells = <SlideCell>[];
    final inset = 2 + t ~/ 20 + t ~/ 16;
    for (var i = 0; i < cols * rows; i++) {
      final x = first.x + i % cols * t;
      final y = first.y + i ~/ cols * t;
      bool tileAt(PuzzleOp op, int left, int top) =>
          op is OpRect && op.x == left && op.y == top && op.w == t && op.h == t;
      if (cursor >= frame.ops.length || !tileAt(frame.ops[cursor], x, y)) {
        return null;
      }
      final base = frame.ops[cursor++] as OpRect;
      if (base.colour > 2 && (base.colour < 12 || base.colour > 14)) {
        return null;
      }
      final nextX = first.x + (i + 1) % cols * t;
      final nextY = first.y + (i + 1) ~/ cols * t;
      final run = <OpRect>[];
      while (cursor < frame.ops.length &&
          !tileAt(frame.ops[cursor], nextX, nextY)) {
        if (frame.ops[cursor++] case final OpRect rect) run.add(rect);
      }
      final wall = run.any((r) => tileAt(r, x, y));
      final center = run
          .where(
            (r) =>
                r.x == x + inset &&
                r.y == y + inset &&
                r.w == t - inset * 2 &&
                r.h == t - inset * 2,
          )
          .lastOrNull;
      final role = wall ? null : center?.colour;
      if (role != null && (role < 0 || role > 11)) return null;
      final mid = t - inset * 2;
      cells.add((
        rect: Rect.fromLTWH(
          x.toDouble(),
          y.toDouble(),
          t.toDouble(),
          t.toDouble(),
        ),
        target: base.colour >= 12,
        gate: _hasGate(run, base, t),
        wall: wall,
        role: role,
        joins: [
          run.any(
            (r) =>
                r.colour == role &&
                r.x == x &&
                r.y == y + inset &&
                r.w == 1 + t ~/ 20 &&
                r.h == mid,
          ),
          run.any(
            (r) =>
                r.colour == role &&
                r.y == y &&
                r.x == x + inset &&
                r.h == 1 + t ~/ 20 &&
                r.w == mid,
          ),
          run.any(
            (r) =>
                r.colour == role &&
                r.x + r.w == x + t &&
                r.y == y + inset &&
                r.w == 1 + t ~/ 20 &&
                r.h == mid,
          ),
          run.any(
            (r) =>
                r.colour == role &&
                r.y + r.h == y + t &&
                r.x == x + inset &&
                r.h == 1 + t ~/ 20 &&
                r.w == mid,
          ),
        ],
      ));
    }
    if (cursor != frame.ops.length || !cells.any((c) => (c.role ?? -1) >= 6)) {
      return null;
    }
    return SlideArt._(t.toDouble(), cols, cells);
  }

  static bool _hasGate(List<OpRect> run, OpRect base, int tile) {
    if (run.length < 2) return false;
    final horizontal = run[0];
    final vertical = run[1];
    final width = 1 + tile ~/ 16;
    final grid = 3 * (tile ~/ (3 * width));
    if (grid == 0) return false;
    final offset = tile ~/ grid;
    final colour = base.colour - base.colour % 3 + 2;
    return horizontal.x == base.x &&
        horizontal.y == base.y + offset &&
        horizontal.w == tile &&
        horizontal.h == width &&
        vertical.x == base.x + offset &&
        vertical.y == base.y &&
        vertical.w == width &&
        vertical.h == tile &&
        horizontal.colour == colour &&
        vertical.colour == colour;
  }

  void paint(Canvas canvas, ui.Image? wood) {
    final rail = RRect.fromRectAndRadius(viewport, Radius.circular(tile * .09));
    canvas.drawRRect(
      rail,
      Paint()
        ..shader = const LinearGradient(
          colors: WarehousePuzzlePalette.rail,
        ).createShader(viewport),
    );
    for (final cell in cells) {
      final rect = cell.rect.deflate(tile * .012);
      final colors = cell.wall
          ? WarehousePuzzlePalette.wall
          : cell.target || cell.gate
          ? WarehousePuzzlePalette.exit
          : WarehousePuzzlePalette.floor;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ).createShader(rect),
      );
      if (cell.target || cell.gate) {
        final mark = Paint()
          ..color = WarehousePuzzlePalette.exitMark
          ..strokeWidth = tile * .025;
        canvas.drawRect(
          rect.deflate(tile * .035),
          mark..style = PaintingStyle.stroke,
        );
        if (cell.gate) {
          for (final f in [.28, .5, .72]) {
            final x = rect.left + rect.width * f;
            final y = rect.top + rect.height * f;
            canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), mark);
            canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), mark);
          }
        }
      }
    }

    final seen = <int>{};
    for (var i = 0; i < cells.length; i++) {
      final role = cells[i].role;
      if (role == null || !seen.add(i)) continue;
      final component = [i];
      Path? outline;
      for (var j = 0; j < component.length; j++) {
        final index = component[j];
        final cell = cells[index];
        final neighbors = [
          index % columns == 0 ? -1 : index - 1,
          index - columns,
          index % columns == columns - 1 ? -1 : index + 1,
          index + columns,
        ];
        final joined = [
          for (var edge = 0; edge < 4; edge++)
            cell.joins[edge] &&
                neighbors[edge] >= 0 &&
                neighbors[edge] < cells.length &&
                cells[neighbors[edge]].role == role &&
                cells[neighbors[edge]].joins[(edge + 2) % 4],
        ];
        for (var edge = 0; edge < 4; edge++) {
          if (joined[edge] && seen.add(neighbors[edge])) {
            component.add(neighbors[edge]);
          }
        }
        final gap = tile * .035;
        final rect = cell.rect;
        final segment = Path()
          ..addRect(
            Rect.fromLTRB(
              rect.left + (joined[0] ? 0 : gap),
              rect.top + (joined[1] ? 0 : gap),
              rect.right - (joined[2] ? 0 : gap),
              rect.bottom - (joined[3] ? 0 : gap),
            ),
          );
        outline = outline == null
            ? segment
            : Path.combine(PathOperation.union, outline, segment);
      }
      _paintCargo(canvas, outline!, role, wood);
    }
  }

  void _paintCargo(Canvas canvas, Path path, int role, ui.Image? wood) {
    final main = role >= 6;
    final selected = role ~/ 3 % 2 == 1;
    final bounds = path.getBounds();
    canvas.drawShadow(path, WarehousePuzzlePalette.shadow, tile * .045, false);
    canvas.save();
    canvas.clipPath(path);
    final colors = main
        ? WarehousePuzzlePalette.container
        : WarehousePuzzlePalette.crate;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(bounds),
    );
    if (!main && wood != null) paintPuzzlePiece(canvas, wood, bounds);
    if (main) {
      for (
        var x = bounds.left + tile * .12;
        x < bounds.right;
        x += tile * .12
      ) {
        canvas.drawLine(
          Offset(x, bounds.top),
          Offset(x, bounds.bottom),
          Paint()
            ..color = WarehousePuzzlePalette.containerGroove
            ..strokeWidth = tile * .034,
        );
        canvas.drawLine(
          Offset(x + tile * .018, bounds.top),
          Offset(x + tile * .018, bounds.bottom),
          Paint()
            ..color = WarehousePuzzlePalette.containerGrooveLight
            ..strokeWidth = tile * .013,
        );
      }
      final center = bounds.center;
      final r = tile * .22;
      final symbol = Path()
        ..moveTo(center.dx, center.dy - r)
        ..lineTo(center.dx + r, center.dy - r / 2)
        ..lineTo(center.dx + r, center.dy + r / 2)
        ..lineTo(center.dx, center.dy + r)
        ..lineTo(center.dx - r, center.dy + r / 2)
        ..lineTo(center.dx - r, center.dy - r / 2)
        ..close()
        ..moveTo(center.dx - r, center.dy - r / 2)
        ..lineTo(center.dx, center.dy)
        ..lineTo(center.dx + r, center.dy - r / 2)
        ..moveTo(center.dx, center.dy)
        ..lineTo(center.dx, center.dy + r);
      canvas.drawPath(
        symbol,
        Paint()
          ..color = WarehousePuzzlePalette.cargoSymbol
          ..style = PaintingStyle.stroke
          ..strokeWidth = tile * .032,
      );
    } else {
      for (final (a, b) in [
        (bounds.topLeft, bounds.bottomRight),
        (bounds.topRight, bounds.bottomLeft),
      ]) {
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = WarehousePuzzlePalette.crateBrace
            ..strokeWidth = tile * .11,
        );
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = WarehousePuzzlePalette.crateBraceLight
            ..strokeWidth = tile * .083,
        );
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = main ? WarehousePuzzlePalette.containerEdge : WarehousePuzzlePalette.crateEdge
        ..style = PaintingStyle.stroke
        ..strokeWidth = tile * .13,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = main ? WarehousePuzzlePalette.containerEdgeLight : WarehousePuzzlePalette.crateEdgeLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = tile * .066,
    );
    final bolts = bounds.deflate(tile * .085);
    for (final corner in [
      bolts.topLeft,
      bolts.topRight,
      bolts.bottomLeft,
      bolts.bottomRight,
    ]) {
      if (!path.contains(corner)) continue;
      canvas.drawCircle(
        corner,
        tile * .038,
        Paint()..color = WarehousePuzzlePalette.boltShadow,
      );
      canvas.drawCircle(
        corner - Offset(0, tile * .009),
        tile * .026,
        Paint()..color = WarehousePuzzlePalette.bolt,
      );
    }
    canvas.restore();
    if (selected) {
      canvas.drawPath(
        path,
        Paint()
          ..color = WarehousePuzzlePalette.selected
          ..style = PaintingStyle.stroke
          ..strokeWidth = tile * .04,
      );
    }
  }
}
