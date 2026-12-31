part of 'frame.dart';

enum SokobanMark { target, pit, deepPit, crate, worker }

typedef SokobanTile = ({
  Rect rect,
  bool wall,
  bool highlighted,
  Set<SokobanMark> marks,
  String? label,
});

/// Skin for the pinned Sokoban draw protocol. It reads only complete,
/// row-major tile runs emitted by the engine, including compound states.
class SokobanArt {
  SokobanArt._(this.tile, this.viewport, this.tiles);

  final double tile;
  final Rect viewport;
  final List<SokobanTile> tiles;

  static SokobanArt? parse(PuzzleFrame frame, ({int w, int h}) size) {
    if (frame.unknown.isNotEmpty) return null;
    final ops = frame.ops;
    var index = ops.indexWhere((op) => op is OpClip);
    if (index < 0) return null;
    final first = ops[index] as OpClip;
    final t = first.w + 1;
    if (t < 8 ||
        first.x != t + 1 ||
        first.y != t + 1 ||
        (size.w - 1) % t != 0 ||
        (size.h - 1) % t != 0) {
      return null;
    }
    final width = (size.w - 1) ~/ t - 2;
    final height = (size.h - 1) ~/ t - 2;
    if (width <= 0 || height <= 0) return null;
    final cells = <SokobanTile>[];
    for (var n = 0; n < width * height; n++) {
      final x = (n % width + 1) * t;
      final y = (n ~/ width + 1) * t;
      if (index + 2 >= ops.length || ops[index] is! OpClip) return null;
      final clip = ops[index++] as OpClip;
      final base = ops[index++];
      if (clip.x != x + 1 ||
          clip.y != y + 1 ||
          clip.w != t - 1 ||
          clip.h != t - 1 ||
          base is! OpRect ||
          base.x != clip.x ||
          base.y != clip.y ||
          base.w != clip.w ||
          base.h != clip.h ||
          (base.colour != 0 && base.colour != 9)) {
        return null;
      }
      final run = <PuzzleOp>[];
      while (index < ops.length && ops[index] is! OpUnclip) {
        run.add(ops[index++]);
      }
      if (index == ops.length) return null;
      index++;
      final wall =
          run.length == 3 &&
          run[0] is OpPoly &&
          run[1] is OpPoly &&
          run[2] is OpRect &&
          (run[2] as OpRect).colour == 11;
      final marks = <SokobanMark>{};
      String? label;
      if (!wall) {
        for (final op in run) {
          if (op is OpText &&
              marks.contains(SokobanMark.crate) &&
              label == null &&
              op.x == x + t ~/ 2 &&
              op.y == y + t ~/ 2) {
            label = op.text;
            continue;
          }
          if (op is! OpCircle ||
              op.cx != x + t ~/ 2 ||
              op.cy != y + t ~/ 2 ||
              op.outline != 8) {
            return null;
          }
          final mark = switch ((op.fill, op.r)) {
            (1, final radius) when radius == t * 3 ~/ 7 => SokobanMark.target,
            (2, final radius) when radius == t * 3 ~/ 7 => SokobanMark.pit,
            (3, final radius) when radius == t * 3 ~/ 7 => SokobanMark.deepPit,
            (4, final radius) when radius == t ~/ 3 => SokobanMark.crate,
            (5, final radius) when radius == t ~/ 3 => SokobanMark.worker,
            _ => null,
          };
          if (mark == null || !marks.add(mark)) return null;
        }
      }
      cells.add((
        rect: Rect.fromLTWH(
          x.toDouble(),
          y.toDouble(),
          t.toDouble(),
          t.toDouble(),
        ),
        wall: wall,
        highlighted: base.colour == 9,
        marks: marks,
        label: label,
      ));
    }
    if (index != ops.length ||
        cells.where((c) => c.marks.contains(SokobanMark.worker)).length != 1) {
      return null;
    }
    return SokobanArt._(
      t.toDouble(),
      Rect.fromLTWH(
        t.toDouble(),
        t.toDouble(),
        (width * t).toDouble(),
        (height * t).toDouble(),
      ),
      cells,
    );
  }

  Rect get portraitViewport => Rect.fromLTWH(
    viewport.left,
    viewport.top,
    viewport.height,
    viewport.width,
  );

  Rect _portraitTile(Rect rect) => Rect.fromLTWH(
    viewport.left + viewport.bottom - rect.bottom,
    viewport.top + rect.left - viewport.left,
    rect.width,
    rect.height,
  );

  ({int x, int y}) fromPortrait(({int x, int y}) point) => (
    x: (viewport.left + point.y - viewport.top).round(),
    y: (viewport.bottom - (point.x - viewport.left)).round(),
  );

  void paint(Canvas canvas, ui.Image? atlas, {bool portrait = false}) {
    void sprite(int quadrant, Rect dest, {Color? tint}) {
      if (atlas == null) {
        final color = switch (quadrant) {
          0 => const Color(0xFFE4EBF0),
          1 => const Color(0xFF394658),
          _ => const Color(0xFFB57448),
        };
        canvas.drawRect(dest, Paint()..color = color);
        return;
      }
      final half = Size(atlas.width / 2, atlas.height / 2);
      final src = Rect.fromLTWH(
        quadrant % 2 * half.width + 1,
        quadrant ~/ 2 * half.height + 1,
        half.width - 2,
        half.height - 2,
      );
      canvas.drawImageRect(
        atlas,
        src,
        dest,
        Paint()
          ..filterQuality = ui.FilterQuality.medium
          ..colorFilter = tint == null
              ? null
              : ColorFilter.mode(tint, BlendMode.srcATop),
      );
    }

    for (final cell in tiles) {
      final box = portrait ? _portraitTile(cell.rect) : cell.rect;
      // Keep a trace of the masonry texture, but give walkable space and walls
      // a clear lightness boundary. Only the wooden crates stay warm.
      sprite(
        cell.wall ? 1 : 0,
        box,
        tint: cell.wall ? const Color(0xE7394658) : const Color(0xE8E4EBF0),
      );
      canvas.drawRect(
        box.deflate(tile * .012),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = tile * .025
          ..color = cell.wall
              ? const Color(0xFF24303F)
              : const Color(0xFFA9B7C3),
      );
      if (cell.wall) continue;
      final target = cell.marks.contains(SokobanMark.target);
      final crate = cell.marks.contains(SokobanMark.crate);
      final deep = cell.marks.contains(SokobanMark.deepPit);
      final pit = deep || cell.marks.contains(SokobanMark.pit);
      if (pit) {
        final hole = box.deflate(tile * .12);
        canvas.drawCircle(
          hole.center,
          hole.width / 2,
          Paint()
            ..shader = RadialGradient(
              colors: [
                deep ? StonePuzzlePalette.deepPit : StonePuzzlePalette.pit,
                StonePuzzlePalette.pitSlope,
                StonePuzzlePalette.pitEdge,
              ],
            ).createShader(hole),
        );
      }
      if (target) {
        final radius = tile * .37;
        canvas.drawCircle(
          box.center,
          radius,
          Paint()..color = const Color(0xFFB9E8D3),
        );
        canvas.drawCircle(
          box.center,
          radius,
          Paint()
            ..color = const Color(0xFF186443)
            ..strokeWidth = tile * .06
            ..style = PaintingStyle.stroke,
        );
        if (!crate) {
          final diamond = Path()
            ..moveTo(box.center.dx, box.center.dy - tile * .11)
            ..lineTo(box.center.dx + tile * .1, box.center.dy)
            ..lineTo(box.center.dx, box.center.dy + tile * .11)
            ..lineTo(box.center.dx - tile * .1, box.center.dy)
            ..close();
          canvas.drawPath(diamond, Paint()..color = const Color(0xFF186443));
        }
      }
      if (crate) {
        final wood = box.deflate(tile * .084);
        sprite(2, wood);
        canvas.drawRRect(
          RRect.fromRectAndRadius(wood, Radius.circular(tile * .035)),
          Paint()
            ..color = target ? const Color(0xFF186443) : const Color(0xFF532C15)
            ..strokeWidth = tile * (target ? .071 : .046)
            ..style = PaintingStyle.stroke,
        );
        if (target) {
          final badge = box.bottomRight - Offset(tile * .22, tile * .22);
          canvas.drawCircle(
            badge,
            tile * .205,
            Paint()..color = const Color(0xFF126147),
          );
          canvas.drawPath(
            Path()
              ..moveTo(badge.dx - tile * .104, badge.dy)
              ..lineTo(badge.dx - tile * .026, badge.dy + tile * .071)
              ..lineTo(badge.dx + tile * .109, badge.dy - tile * .069),
            Paint()
              ..color = StonePuzzlePalette.check
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = tile * .058,
          );
        }
        if (cell.label case final label?) {
          final painter = TextPainter(
            text: TextSpan(
              text: label,
              style: TextStyle(
                color: StonePuzzlePalette.cargoLabel,
                fontSize: tile * .36,
                fontWeight: FontWeight.bold,
                shadows: const [Shadow(color: Colors.black, blurRadius: 3)],
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          painter.paint(
            canvas,
            box.center - Offset(painter.width / 2, painter.height / 2),
          );
          painter.dispose();
        }
      }
      if (cell.marks.contains(SokobanMark.worker)) _paintWorker(canvas, box);
      if (cell.highlighted) {
        canvas.drawRect(
          box.deflate(tile * .045),
          Paint()
            ..color = StonePuzzlePalette.selection
            ..style = PaintingStyle.stroke
            ..strokeWidth = tile * .045,
        );
      }
    }
  }

  // High-contrast workwear and a pale helmet remain recognizable at 19 px per
  // cell. The small silhouette leaves the green goal rim visible under it.
  void _paintWorker(Canvas canvas, Rect box) {
    canvas.save();
    canvas.translate(box.left, box.top);
    canvas.scale(tile / 100);
    const outline = Color(0xFF122A55);
    final shape = Path()
      ..moveTo(31, 43)
      ..quadraticBezierTo(20, 50, 20, 61)
      ..lineTo(24, 68)
      ..lineTo(33, 62)
      ..lineTo(32, 82)
      ..quadraticBezierTo(34, 90, 43, 88)
      ..lineTo(50, 77)
      ..lineTo(57, 88)
      ..quadraticBezierTo(66, 90, 68, 82)
      ..lineTo(67, 62)
      ..lineTo(76, 68)
      ..lineTo(80, 61)
      ..quadraticBezierTo(80, 50, 69, 43)
      ..close();
    final paint = Paint();
    canvas.drawPath(
      shape,
      paint
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 10
        ..color = outline,
    );
    canvas.drawPath(
      shape,
      paint
        ..style = PaintingStyle.fill
        ..color = const Color(0xFF1F64E6),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(34, 56, 32, 9),
        const Radius.circular(3),
      ),
      paint..color = const Color(0xFFBCEFFF),
    );
    canvas.drawCircle(const Offset(50, 31), 22, paint..color = outline);
    canvas.drawCircle(
      const Offset(50, 31),
      16,
      paint..color = const Color(0xFFFFF4CC),
    );
    canvas.drawLine(
      const Offset(40, 31),
      const Offset(60, 31),
      paint
        ..color = const Color(0xFFD8A84F)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }
}
