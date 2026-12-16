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

  void paint(Canvas canvas, ui.Image atlas) {
    final half = Size(atlas.width / 2, atlas.height / 2);
    void sprite(int quadrant, Rect dest) {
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
        Paint()..filterQuality = ui.FilterQuality.medium,
      );
    }

    for (final cell in tiles) {
      final box = cell.rect;
      sprite(cell.wall ? 1 : 0, box);
      canvas.drawRect(
        box.deflate(tile * .012),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = tile * .025
          ..color = StonePuzzlePalette.joint,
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
        final green = Paint()..color = StonePuzzlePalette.target;
        canvas.drawCircle(
          box.center,
          tile * .36,
          green
            ..strokeWidth = tile * .055
            ..style = PaintingStyle.stroke,
        );
        if (!crate) {
          canvas.drawCircle(
            box.center,
            tile * .07,
            green..style = PaintingStyle.fill,
          );
        }
      }
      if (crate) {
        sprite(2, box.deflate(tile * .06));
        if (target) {
          final badge = box.bottomRight - Offset(tile * .19, tile * .19);
          canvas.drawCircle(
            badge,
            tile * .14,
            Paint()..color = StonePuzzlePalette.delivered,
          );
          canvas.drawPath(
            Path()
              ..moveTo(badge.dx - tile * .065, badge.dy)
              ..lineTo(badge.dx - tile * .018, badge.dy + tile * .047)
              ..lineTo(badge.dx + tile * .073, badge.dy - tile * .051),
            Paint()
              ..color = StonePuzzlePalette.check
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = tile * .035,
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
      if (cell.marks.contains(SokobanMark.worker)) sprite(3, box);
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
}
