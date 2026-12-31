import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import 'field.dart' show loopSign;
import 'mode.dart';
import 'model.dart';
import 'trails.dart';

/// Поле одного пути: соты, треугольники или клетки с диагональным шагом.
class TrailField extends StatelessWidget {
  const TrailField({
    super.key,
    required this.rule,
    required this.board,
    required this.play,
    this.broken = const {},
    this.badCells = const {},
    this.won = false,
    this.cue,
    this.onDrag,
    this.onDragEnd,
    this.onMark,
  });
  final TrailRule rule;
  final LoopBoard board;
  final WorldState play;
  final Set<int> broken, badCells;
  final bool won;
  final WorldState? cue;
  final void Function(int from, int to)? onDrag;
  final VoidCallback? onDragEnd;
  final ValueChanged<int>? onMark;

  int? _cell(Offset p, double unit) {
    int? best;
    var away = .42 * unit;
    for (var c = 0; c < board.grid.size; c++) {
      final (x, y) = rule.centre(board.grid, c);
      final d = (Offset(x, y) * unit - p).distance;
      if (d < away) {
        away = d;
        best = c;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final (wide, tall) = rule.extent(board.grid);
    return AspectRatio(
      aspectRatio: wide / tall,
      child: LayoutBuilder(
        builder: (context, box) {
          final unit = box.maxWidth / wide;
          final paint = CustomPaint(
            size: box.biggest,
            painter: _TrailPainter(
              rule,
              board,
              play,
              broken,
              badCells,
              won,
              cue,
              GamePlaySurface.boardOf(context),
              Theme.of(context).brightness == Brightness.dark,
              DefaultTextStyle.of(context).style.fontFamily,
            ),
          );
          if (onDrag == null) return paint;
          return GestureDetector(
            key: const ValueKey('world-loop-touch'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              if (_cell(d.localPosition, unit) case final c?) onMark!(c);
            },
            onPanUpdate: (d) {
              if (_cell(d.localPosition, unit) case final c?) onDrag!(c, c);
            },
            onPanEnd: (_) => onDragEnd!(),
            child: paint,
          );
        },
      ),
    );
  }
}

class _TrailPainter extends CustomPainter {
  _TrailPainter(
    this.rule,
    this.board,
    this.play,
    this.broken,
    this.badCells,
    this.won,
    this.cue,
    this.colors,
    this.dark,
    this.font,
  );
  final String? font;
  final TrailRule rule;
  final LoopBoard board;
  final WorldState play;
  final Set<int> broken, badCells;
  final bool won, dark;
  final WorldState? cue;
  final GameColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final g = board.grid;
    final u = size.width / rule.extent(g).$1;
    Offset at((double, double) p) => Offset(p.$1, p.$2) * u;
    final next = {...?cue?.cells}..removeAll(play.cells);
    for (var c = 0; c < g.size; c++) {
      final middle = at(rule.centre(g, c));
      final shape = Path()
        ..addPolygon([
          for (final p in rule.outline(g, c)) Offset.lerp(at(p), middle, .045)!,
        ], true);
      final bad = badCells.contains(c);
      final walked = play.cells.contains(c);
      canvas
        ..drawPath(
          shape,
          Paint()
            ..color = board.blocked.contains(c)
                ? colors.cellAlt
                : walked
                ? Color.lerp(
                    colors.cell,
                    won ? colors.correct : colors.link,
                    dark ? .3 : .2,
                  )!
                : colors.cell,
        )
        ..drawPath(
          shape,
          Paint()
            ..color = bad
                ? colors.wrong
                : next.contains(c)
                ? colors.hint
                : colors.boardLine
            ..strokeWidth = bad || next.contains(c) ? 3 : 1
            ..style = PaintingStyle.stroke,
        );
    }
    if (board.regions.isNotEmpty) {
      final wall = Paint()
        ..color = Color.lerp(colors.boardLineStrong, colors.onCell, .55)!
        ..strokeWidth = math.max(2, u * .055)
        ..strokeCap = StrokeCap.round;
      for (var c = 0; c < g.size; c++) {
        final r = Rect.fromLTWH(c % g.w * u, c ~/ g.w * u, u, u);
        for (final (side, a, b) in [
          (loopRight, r.topRight, r.bottomRight),
          (loopDown, r.bottomLeft, r.bottomRight),
          (loopLeft, r.topLeft, r.bottomLeft),
          (loopUp, r.topLeft, r.topRight),
        ]) {
          final n = g.step(c, side);
          if (n < 0 || board.regions[n] != board.regions[c]) {
            canvas.drawLine(a, b, wall);
          }
        }
      }
    }
    final line = Paint()
      ..color = won ? colors.correct : colors.link
      ..strokeWidth = u * .14
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < play.cells.length; i++) {
      canvas.drawLine(
        at(rule.centre(g, play.cells[i - 1])),
        at(rule.centre(g, play.cells[i])),
        line,
      );
    }
    for (final (i, c) in board.clues.indexed) {
      final p = at(rule.centre(g, c.at));
      final ink = broken.contains(i) ? colors.wrong : colors.onCell;
      final small = rule == TrailRule.triangleMaze;
      switch (c.kind) {
        case 'num':
          _glyph(canvas, '${c.n}', p, u * .34, ink);
        case 'start' || 'finish':
          canvas.drawCircle(
            p,
            u * (small ? .17 : .26),
            Paint()..color = colors.onCell,
          );
          _icon(
            canvas,
            c.kind == 'start' ? Icons.play_arrow_rounded : Icons.flag_rounded,
            p,
            u * (small ? .24 : .36),
            colors.cell,
          );
        case 'let' || 'mine' || 'star':
          canvas.drawCircle(p, u * .25, Paint()..color = colors.cellAlt);
          _icon(
            canvas,
            c.kind == 'let'
                ? loopSign(c.text)
                : c.kind == 'star'
                ? Icons.star_rounded
                : Icons.brightness_7_rounded,
            p,
            u * .36,
            ink,
          );
      }
    }
  }

  void _glyph(
    Canvas canvas,
    String s,
    Offset p,
    double size,
    Color ink, [
    IconData? icon,
  ]) {
    final t = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: ink,
          fontSize: size,
          height: 1,
          fontWeight: FontWeight.w800,
          fontFamily: icon?.fontFamily ?? font,
          package: icon?.fontPackage,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    t.paint(canvas, p - Offset(t.width / 2, t.height / 2));
  }

  void _icon(Canvas canvas, IconData icon, Offset p, double size, Color ink) =>
      _glyph(canvas, String.fromCharCode(icon.codePoint), p, size, ink, icon);

  @override
  bool shouldRepaint(_TrailPainter old) =>
      old.board != board ||
      !old.play.same(play) ||
      old.broken != broken ||
      old.badCells != badCells ||
      old.won != won ||
      old.cue != cue ||
      old.colors != colors;
}
