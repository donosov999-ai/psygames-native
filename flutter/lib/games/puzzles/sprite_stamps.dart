part of 'frame.dart';

typedef PuzzleSpriteStamp = ({
  PuzzlePiece piece,
  Rect box,
  int ops,
  bool error,
});

/// Cosmetic adapter for the pinned Tatham renderer. Match only complete glyph
/// runs in their own game; never replace generic circles, lines or triangles.
/// An unfamiliar engine sequence keeps its vector glyph.
Map<int, PuzzleSpriteStamp> puzzleSpriteStamps(PuzzleFrame frame, String mode) {
  if (mode != 'Tents' && mode != 'Undead') return const {};
  final ops = frame.ops;
  final out = <int, PuzzleSpriteStamp>{};
  OpClip? cell;
  for (var i = 0; i < ops.length; i++) {
    final op = ops[i];
    if (mode == 'Tents') {
      if (op is OpClip) cell = op;
      if (op is OpUnclip) cell = null;
    }
    final stamp = mode == 'Tents'
        ? _tentStamp(ops, i, cell)
        : _undeadStamp(ops, i);
    if (stamp != null) {
      out[i] = stamp;
      i += stamp.ops - 1;
    }
  }
  return out;
}

PuzzleSpriteStamp? _tentStamp(List<PuzzleOp> ops, int i, OpClip? cell) {
  // tents.c draw_tile: two background rectangles, then the tree (trunk and
  // five circles) or the tent (one centered, filled triangle).
  if (cell == null ||
      cell.w != cell.h ||
      i < 3 ||
      !identical(ops[i - 3], cell)) {
    return null;
  }
  final t = cell.w;
  final x = cell.x + t ~/ 2, y = cell.y + t ~/ 2;
  final grid = ops[i - 2], grass = ops[i - 1];
  if (grid is! OpRect ||
      grid.colour != 1 ||
      grass is! OpRect ||
      grass.colour != 2) {
    return null;
  }
  final box = Rect.fromCenter(
    center: Offset(x.toDouble(), y.toDouble()),
    width: t * .93,
    height: t * .93,
  );
  final op = ops[i];
  if (op is OpPoly &&
      (op.fill == 5 || op.fill == 6) &&
      op.outline == op.fill &&
      listEquals(op.points, [
        x - t ~/ 3,
        y + t ~/ 3,
        x + t ~/ 3,
        y + t ~/ 3,
        x,
        y - t ~/ 3,
      ])) {
    return (piece: PuzzlePiece.tent, box: box, ops: 1, error: op.fill == 6);
  }
  if (op is! OpRect ||
      (op.colour != 3 && op.colour != 8) ||
      op.x != x - t ~/ 15 ||
      op.y != cell.y + t * 3 ~/ 10 ||
      i + 5 >= ops.length) {
    return null;
  }
  final fill = op.colour == 8 ? 6 : 4;
  final crown = ops[i + 1];
  if (crown is! OpCircle ||
      crown.cx != x ||
      crown.r != t ~/ 4 ||
      ops
          .skip(i + 1)
          .take(5)
          .any((v) => v is! OpCircle || v.fill != fill || v.outline != fill)) {
    return null;
  }
  return (piece: PuzzlePiece.tree, box: box, ops: 6, error: fill == 6);
}

// undead.c draw_monster is shared by the board, pencilled guesses and counters.
// Each full run has a unique shape and the game's own palette indices.
PuzzleSpriteStamp? _undeadStamp(List<PuzzleOp> ops, int i) {
  final op = ops[i];
  Pattern? signature;
  PuzzlePiece? piece;
  var side = 0.0;
  OpCircle? center;
  if (op is OpClip && i + 1 < ops.length && ops[i + 1] is OpCircle) {
    final circle = ops[i + 1] as OpCircle;
    final t = op.w + 3;
    if (circle.r != 2 * t ~/ 5 ||
        circle.cx != op.x + t ~/ 2 - 2 ||
        circle.cy != op.y + t ~/ 2 - 2) {
      return null;
    }
    if (circle.fill == 6) {
      signature = 'kcukpuccdd';
      piece = PuzzlePiece.ghost;
    } else if (circle.fill == circle.outline &&
        (circle.fill == 2 || circle.fill == 5) &&
        i + 4 < ops.length &&
        _vampireFill(ops[i + 4])) {
      signature = 'kcukcukcukcuccddkppcu';
      piece = PuzzlePiece.vampire;
    }
    center = circle;
    side = t.toDouble();
  } else if (op is OpCircle &&
      op.fill == 7 &&
      i + 5 < ops.length &&
      ops[i + 5] is OpClip) {
    final clip = ops[i + 5] as OpClip;
    if (clip.x != op.cx - (clip.w - 1) ~/ 2 || clip.y <= op.cy) return null;
    signature = 'cllllkcul';
    piece = PuzzlePiece.zombie;
    center = op;
    side = clip.h * 2.0;
  }
  if (signature == null || piece == null || center == null || side <= 0) {
    return null;
  }
  // A pupil (d) can be native circle or a 1px rect. Translate the two pupil
  // positions only; the rest of the signature is kept strict.
  final run = StringBuffer();
  final pupil = switch (piece) {
    PuzzlePiece.ghost => 8,
    PuzzlePiece.vampire => 14,
    _ => -2,
  };
  for (var j = 0; j < 21 && i + j < ops.length; j++) {
    final v = ops[i + j];
    run.write(switch (v) {
      OpCircle() when j == pupil || j == pupil + 1 => 'd',
      OpRect(w: 1, h: 1) when j == pupil || j == pupil + 1 => 'd',
      OpClip() => 'k',
      OpUnclip() => 'u',
      OpPoly() => 'p',
      OpLine() => 'l',
      OpCircle() => 'c',
      _ => '?',
    });
  }
  final hit = signature.matchAsPrefix(run.toString());
  if (hit == null) return null;
  return (
    piece: piece,
    box: Rect.fromCenter(
      center: Offset(center.cx.toDouble(), center.cy.toDouble()),
      width: side,
      height: side,
    ),
    ops: hit.end,
    error: false,
  );
}

bool _vampireFill(PuzzleOp op) => op is OpCircle && op.fill == 8;
