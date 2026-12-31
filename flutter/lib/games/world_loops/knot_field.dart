import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import 'field.dart' show loopSign;
import 'knot.dart';
import 'knot_rules.dart';
import 'mode.dart';
import 'model.dart';

/// Поля вокруг сетки: у кольца — повтор крайних столбцов, у внешних чисел —
/// место под них.
(double, double) knotPad(KnotRule rule) => switch (rule) {
  _ when rule.ring => (.5, 0),
  KnotRule.fiveDeshon => (.5, .5),
  _ => (0, 0),
};
(double, double) knotExtent(KnotRule rule, LoopGrid g) {
  final (x, y) = knotPad(rule);
  return (g.w + 2 * x, g.h + 2 * y);
}

(double, double) knotCentre(KnotRule rule, LoopGrid g, int c) {
  final (x, y) = knotPad(rule);
  return (c % g.w + .5 + x, c ~/ g.w + .5 + y);
}

/// Поле задач со связями: области, двери, петли, пути и рамки по точкам.
class KnotField extends StatelessWidget {
  const KnotField({
    super.key,
    required this.rule,
    required this.board,
    required this.play,
    this.marks = const {},
    this.broken = const {},
    this.badCells = const {},
    this.won = false,
    this.cue,
    this.onDrag,
    this.onDragEnd,
    this.onMark,
  });
  final KnotRule rule;
  final LoopBoard board;
  final WorldState play;
  final Set<int> marks, broken, badCells;
  final bool won;
  final WorldState? cue;
  final void Function(int from, int to)? onDrag;
  final VoidCallback? onDragEnd;
  final ValueChanged<int>? onMark;

  @override
  Widget build(BuildContext context) {
    final (wide, tall) = knotExtent(rule, board.grid);
    return AspectRatio(
      aspectRatio: wide / tall,
      child: LayoutBuilder(
        builder: (context, box) {
          final unit = box.maxWidth / wide;
          final paint = CustomPaint(
            size: box.biggest,
            painter: _KnotPainter(
              rule: rule,
              board: board,
              play: play,
              marks: marks,
              broken: broken,
              badCells: badCells,
              won: won,
              cue: cue,
              colors: GamePlaySurface.boardOf(context),
              dark: Theme.of(context).brightness == Brightness.dark,
              font: DefaultTextStyle.of(context).style.fontFamily,
            ),
          );
          if (onDrag == null) return paint;
          return _KnotTouch(
            rule: rule,
            grid: board.grid,
            unit: unit,
            onDrag: onDrag!,
            onDragEnd: onDragEnd!,
            onMark: onMark!,
            child: paint,
          );
        },
      ),
    );
  }
}

class _KnotTouch extends StatefulWidget {
  const _KnotTouch({
    required this.rule,
    required this.grid,
    required this.unit,
    required this.onDrag,
    required this.onDragEnd,
    required this.onMark,
    required this.child,
  });
  final KnotRule rule;
  final LoopGrid grid;
  final double unit;
  final void Function(int from, int to) onDrag;
  final VoidCallback onDragEnd;
  final ValueChanged<int> onMark;
  final Widget child;

  @override
  State<_KnotTouch> createState() => _KnotTouchState();
}

class _KnotTouchState extends State<_KnotTouch> {
  /// Столбец и строка под пальцем. У кольца столбец бывает −1 и w: это
  /// повтор клетки с другого края.
  (int, int)? _at;

  LoopGrid get g => widget.grid;
  int _cell((int, int) p) => p.$2 * g.w + (p.$1 + g.w) % g.w;

  (int, int) _spot(Offset p) {
    final (px, py) = knotPad(widget.rule);
    final more = widget.rule.ring ? 1 : 0;
    return (
      (p.dx / widget.unit - px).floor().clamp(-more, g.w - 1 + more),
      (p.dy / widget.unit - py).floor().clamp(0, g.h - 1),
    );
  }

  void _move(Offset p) {
    final to = _spot(p);
    var at = _at;
    if (at == null || at == to) return;
    final (px, py) = knotPad(widget.rule);
    final centre = Offset(to.$1 + .5 + px, to.$2 + .5 + py) * widget.unit;
    // Клетка засчитана, когда палец вошёл в неё глубже края. Полклетки у
    // шва кольца целиком не войти, поэтому там хватает касания.
    final edge = to.$1 < 0 || to.$1 >= g.w;
    final reach = widget.rule.slant ? .4 : .46;
    if (!edge && (p - centre).distance > widget.unit * reach) return;
    while (at != to) {
      final (x, y) = at!;
      final dx = to.$1 - x, dy = to.$2 - y;
      final next = widget.rule.slant
          ? (x + dx.sign, y + dy.sign)
          : dx.abs() >= dy.abs()
          ? (x + dx.sign, y)
          : (x, y + dy.sign);
      widget.onDrag(_cell(at), _cell(next));
      at = next;
    }
    _at = to;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const ValueKey('world-loop-touch'),
    behavior: HitTestBehavior.opaque,
    onTapUp: (d) => widget.onMark(_cell(_spot(d.localPosition))),
    onPanDown: (d) => _at = _spot(d.localPosition),
    onPanUpdate: (d) => _move(d.localPosition),
    onPanEnd: (_) {
      _at = null;
      widget.onDragEnd();
    },
    onPanCancel: () => _at = null,
    child: widget.child,
  );
}

class _KnotPainter extends CustomPainter {
  _KnotPainter({
    required this.rule,
    required this.board,
    required this.play,
    required this.marks,
    required this.broken,
    required this.badCells,
    required this.won,
    required this.cue,
    required this.colors,
    required this.dark,
    required this.font,
  });
  final KnotRule rule;
  final LoopBoard board;
  final WorldState play;
  final Set<int> marks, broken, badCells;
  final bool won, dark;
  final WorldState? cue;
  final GameColors colors;
  final String? font;

  LoopGrid get g => board.grid;
  late final KnotCase k = KnotCase(rule, board, play.cells);
  late final KnotCase? next = cue == null
      ? null
      : KnotCase(rule, board, cue!.cells);
  late double _u;
  late Canvas _c;

  bool get _cuts => rule.fill == KnotFill.regions;
  Color get _tone => won ? colors.correct : colors.link;
  Color get _wall =>
      Color.lerp(colors.boardLineStrong, colors.onCell, .55) ?? colors.onCell;
  Color get _rim =>
      dark ? WorldLoopPalette.pearlRimOnDark : WorldLoopPalette.pearlRimOnLight;

  Offset _xy(double x, double y) {
    final (px, py) = knotPad(rule);
    return Offset(x + px, y + py) * _u;
  }

  Offset _node(int c) => _xy(c % g.w + .5, c ~/ g.w + .5);
  Rect _tile(int c) => Rect.fromCenter(center: _node(c), width: _u, height: _u);

  /// Середина между клеткой и соседкой с данной стороны.
  Offset _between(int c, int way) {
    final (dx, dy) = knotWays[way];
    return _node(c) + Offset(dx / 2, dy / 2) * _u;
  }

  /// Точка в сетке двойного шага: центр, сторона или угол клетки.
  Offset _half(int at) {
    final wide = 2 * g.w - 1;
    return _xy(at % wide / 2 + .5, at ~/ wide / 2 + .5);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _c = canvas;
    _u = size.width / knotExtent(rule, g).$1;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    rule.dots ? _dots() : _tiles();
    if (board.regions.isNotEmpty) {
      _edges(
        (c, n) => n < 0 || board.regions[c] != board.regions[n],
        _pen(_wall, _cuts ? .09 : .055),
      );
    }
    if (_cuts) _cutLines();
    if (rule.ring) _turns();
    if (rule == KnotRule.quadLoop) _split();
    if (rule.fill == KnotFill.walls) _doors();
    if (!_cuts && rule.fill != KnotFill.walls) _links();
    if (rule.ring) _seam();
    for (var c = 0; c < g.size; c++) {
      _own(c);
    }
    for (final (i, c) in board.clues.indexed) {
      _clue(c, broken.contains(i));
    }
    if (rule.dots) {
      for (var c = 0; c < g.size; c++) {
        _c.drawCircle(
          _node(c),
          _u * (k.mask[c] == 0 ? .055 : .07),
          Paint()..color = colors.onCell,
        );
      }
    }
    for (final c in marks) {
      final p = _node(c), r = _u * .13, pen = _pen(colors.notesInk, .045);
      _c
        ..drawLine(p + Offset(-r, -r), p + Offset(r, r), pen)
        ..drawLine(p + Offset(r, -r), p + Offset(-r, r), pen);
    }
    canvas.restore();
  }

  Paint _pen(Color color, double width) => Paint()
    ..color = color
    ..strokeWidth = math.max(1.6, _u * width)
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;

  /// Клетка закрашена: пометкой игрока либо, у готовой петли, самой петлёй.
  bool _shaded(int c) =>
      rule == KnotRule.fillHitori && k.star(c) ||
      won &&
          k.inside(c) &&
          k.mask[c] == 0 &&
          const {
            KnotRule.kurarin,
            KnotRule.kurarinKurotto,
            KnotRule.happiness,
            KnotRule.retsurin,
            KnotRule.sentinels,
          }.contains(rule);

  void _tiles() {
    for (var c = 0; c < g.size; c++) {
      _square(c, _node(c), 1);
      if (!rule.ring) continue;
      // Повтор крайней клетки за швом — бледный, но живой под пальцем.
      if (c % g.w == 0) _square(c, _node(c) + Offset(g.w * _u, 0), .45);
      if (c % g.w == g.w - 1) _square(c, _node(c) - Offset(g.w * _u, 0), .45);
    }
  }

  void _square(int c, Offset p, double alpha) {
    if (rule == KnotRule.quadJam && !k.inside(c)) return;
    var fill = colors.cell;
    if (board.shaded.contains(c)) {
      fill = Color.lerp(colors.cell, WorldLoopPalette.water, dark ? .5 : .42)!;
    }
    if (!k.inside(c)) {
      fill = Color.lerp(colors.cell, WorldLoopPalette.metal, .5)!;
    } else if (_shaded(c)) {
      fill = rule == KnotRule.fillHitori ? _tone : colors.boardLineStrong;
    } else if (_cuts && k.mask[c] != 0) {
      fill = Color.lerp(fill, _tone, dark ? .3 : .22)!;
    }
    final bad = badCells.contains(c);
    final cued =
        next != null &&
        _cuts &&
        (next!.mask[c] != k.mask[c] || next!.star(c) != k.star(c));
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: p,
        width: _u,
        height: _u,
      ).deflate(math.max(1.0, _u * .025)),
      Radius.circular(_u * .12),
    );
    _c
      ..drawRRect(rect, Paint()..color = fill.withValues(alpha: alpha))
      ..drawRRect(
        rect,
        Paint()
          ..color =
              (bad
                      ? colors.wrong
                      : cued
                      ? colors.hint
                      : colors.boardLine)
                  .withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = bad || cued ? 3 : 1,
      );
    if (board.shaded.contains(c)) {
      _icon(
        Icons.water_rounded,
        p + Offset(-.26, -.26) * _u,
        _u * .26,
        Color.lerp(WorldLoopPalette.water, colors.onCell, dark ? .35 : .3)!,
      );
    }
  }

  /// Стороны клеток, для которых [on] даёт «да»; −1 — край поля.
  void _edges(bool Function(int c, int n) on, Paint pen) {
    for (var c = 0; c < g.size; c++) {
      if (!k.inside(c)) continue;
      final r = _tile(c);
      for (final (way, a, z) in [
        (0, r.topRight, r.bottomRight),
        (1, r.bottomLeft, r.bottomRight),
        (2, r.topLeft, r.bottomLeft),
        (3, r.topLeft, r.topRight),
      ]) {
        var n = k.step(c, way);
        if (n >= 0 && !k.inside(n)) n = -1;
        if (on(c, n)) _c.drawLine(a, z, pen);
      }
    }
  }

  /// Границы областей игрока. Клетка, которую ещё не трогали, без рамки.
  void _cutLines() => _edges((c, n) {
    final loose =
        (k.mask[c] == 0 && !_alone(c)) &&
        (n < 0 || k.mask[n] == 0 && !_alone(n));
    return !loose && (n < 0 || k.owner[n] != k.owner[c]);
  }, _pen(won ? _wall : Color.lerp(_wall, _tone, .55)!, .06));

  bool _alone(int c) => won && !_shaded(c) && !(rule == KnotRule.itsYours);

  void _split() {
    final pen = _pen(colors.onCell, .1);
    _c
      ..drawLine(_xy(g.w / 2, 0), _xy(g.w / 2, g.h.toDouble()), pen)
      ..drawLine(_xy(0, g.h / 2), _xy(g.w.toDouble(), g.h / 2), pen);
  }

  /// Склеенные края: пунктир слева и справа.
  /// Стрелки в полях по бокам: ряд уходит за край и продолжается напротив.
  void _turns() {
    for (var y = 0; y < g.h; y++) {
      _icon(
        Icons.chevron_left_rounded,
        _xy(-.27, y + .5),
        _u * .5,
        colors.reward,
      );
      _icon(
        Icons.chevron_right_rounded,
        _xy(g.w + .27, y + .5),
        _u * .5,
        colors.reward,
      );
    }
  }

  void _seam() {
    final pen = _pen(colors.reward, .07);
    for (final x in [0.0, g.w.toDouble()]) {
      for (var y = 0; y < g.h * 4; y++) {
        _c.drawLine(_xy(x, (y + .2) / 4), _xy(x, (y + .7) / 4), pen);
      }
    }
  }

  /// Проёмы между комнатами: открытый — косяки, закрытый — дверь.
  void _doors() {
    final post = _pen(_wall, .06);
    for (var c = 0; c < g.size; c++) {
      for (final way in const [0, 1]) {
        if (k.step(c, way) < 0) continue;
        final p = _between(c, way);
        final along = way == 0 ? const Offset(0, .5) : const Offset(.5, 0);
        _c
          ..drawLine(p - along * _u, p - along * (_u * .6), post)
          ..drawLine(p + along * _u, p + along * (_u * .6), post);
        final shut = k.mask[c] >> way & 1 == 1;
        final cued = next != null && (next!.mask[c] >> way & 1 == 1) != shut;
        if (shut || cued) {
          _c.drawLine(
            p - along * (_u * .62),
            p + along * (_u * .62),
            _pen(cued ? colors.hint : _tone, .13),
          );
        }
      }
    }
    _c.drawRect(
      Rect.fromPoints(
        _xy(0, 0),
        _xy(g.w.toDouble(), g.h.toDouble()),
      ).deflate(_u * .03),
      _pen(_wall, .06),
    );
  }

  void _links() {
    final width = rule.dots ? .11 : .17;
    final tone = broken.isEmpty || won ? _tone : colors.wrong;
    void draw(KnotCase from, bool Function(int c, int way) on, Paint pen) {
      for (var c = 0; c < g.size; c++) {
        for (final way in const [0, 1, 4, 5]) {
          if (!on(c, way)) continue;
          final (dx, dy) = knotWays[way];
          final a = _node(c), z = a + Offset(dx * _u, dy * _u);
          _c.drawLine(a, z, pen);
          // Участок через шов виден у обоих краёв.
          if (rule.ring && way == 0 && c % g.w == g.w - 1) {
            final back = Offset(g.w * _u, 0);
            _c.drawLine(a - back, z - back, pen);
          }
        }
      }
    }

    if (next case final n?) {
      draw(
        n,
        (c, way) => n.mask[c] >> way & 1 == 1 && k.mask[c] >> way & 1 == 0,
        _pen(colors.hint.withValues(alpha: .55), width * 2),
      );
    }
    draw(k, (c, way) => k.mask[c] >> way & 1 == 1, _pen(tone, width));
  }

  /// То, что клетка несёт сама: звезда игрока или пустая клетка победы.
  void _own(int c) {
    final p = _node(c);
    final cued = next != null && next!.star(c) && !k.star(c);
    final star =
        rule != KnotRule.fillHitori && k.star(c) ||
        won &&
            k.inside(c) &&
            (const {KnotRule.starWinds, KnotRule.yajilinStars}.contains(rule) &&
                    k.mask[c] == 0 ||
                rule == KnotRule.pentaStars && k.mask[c] == 0);
    if (star || cued && rule != KnotRule.fillHitori) {
      _icon(
        Icons.star_rounded,
        p,
        _u * .62,
        cued ? colors.hint : (won ? colors.correct : colors.reward),
      );
    }
    if (won && rule == KnotRule.yinLink && k.mask[c] == 0) {
      _pearl(p, false, .33, false);
    }
  }

  void _clue(LoopClue c, bool bad) {
    final ink = bad ? colors.wrong : colors.onCell;
    if (rule.fill == KnotFill.boxes) {
      final wide = g.w - 1;
      return _text(
        '${c.n}',
        _xy(c.at % wide + 1, c.at ~/ wide + 1),
        _u * .42,
        ink,
      );
    }
    if (c.kind == 'edge') {
      final side = c.at + .5;
      final p = switch (c.text) {
        'u' => _xy(side, -.24),
        'd' => _xy(side, g.h + .24),
        'l' => _xy(-.24, side),
        _ => _xy(g.w + .24, side),
      };
      return _text('${c.n}', p, _u * .36, ink);
    }
    if (c.kind == 'gal') return _pearl(_half(c.at), c.text == 'w', .17, bad);
    if (c.kind == 'dot') {
      final p = _half(c.at);
      final tint = switch (c.text) {
        'w' => WorldLoopPalette.pearlLight,
        'b' => WorldLoopPalette.pearlDark,
        _ => WorldLoopPalette.metal,
      };
      return _ball(p, tint, .13, bad);
    }
    final p = _node(c.at);
    switch (c.kind) {
      case 'num' when rule == KnotRule.flipShikaku:
        _pearl(p, c.text == 'w', .32, bad, '${c.n}');
      case 'num' when rule == KnotRule.achtel:
        _disc(p, '${c.n}', bad);
      case 'num' when rule.fill == KnotFill.paths:
        _disc(p, '${c.n}', bad, .33);
      case 'num':
        _text(
          '${c.n}',
          p,
          _u * .46,
          bad
              ? colors.wrong
              : _shaded(c.at)
              ? colors.cell
              : colors.onCell,
        );
      case 'let' when rule == KnotRule.yinLink:
        _disc(p, c.text, bad, .33);
      case 'let':
        _text(c.text, p, _u * .46, ink);
      case 'card':
        _icon(
          loopSign(c.text),
          p - Offset(_u * .17, 0),
          _u * .38,
          Color.lerp(colors.onCell, colors.link, .5)!,
        );
        _text('${c.n}', p + Offset(_u * .2, 0), _u * .42, ink);
      case 'form':
        _shape(p, c.text, ink);
      case 'wall':
        final way = knotWayOf(c.text), m = _between(c.at, way);
        final along = way == 0 ? Offset(0, _u / 2) : Offset(_u / 2, 0);
        _c.drawLine(
          m - along,
          m + along,
          _pen(bad ? colors.wrong : colors.onCell, .13),
        );
      case 'cross':
        final m = _between(c.at, knotWayOf(c.text)), r = _u * .1;
        final pen = _pen(ink, .055);
        _c
          ..drawLine(m + Offset(-r, -r), m + Offset(r, r), pen)
          ..drawLine(m + Offset(r, -r), m + Offset(-r, r), pen);
      case 'circ':
        _pearl(_between(c.at, knotWayOf(c.text)), true, .13, bad);
      case 'cor':
        _pearl(p + Offset(_u / 2, _u / 2), c.n == 4, .14, bad);
      case 'eq':
        // Знак стоит в разрыве между двумя полями.
        _text('=', p, _u * .6, ink);
      case 'muk':
        final (dx, dy) = knotWays[knotWayOf(c.text)];
        final m = p + Offset(dx * .32, dy * .32) * _u;
        _c.drawCircle(
          m,
          _u * .15,
          Paint()..color = bad ? colors.wrong : colors.onCell,
        );
        _text('${c.n}', m, _u * .24, colors.cell);
      case 'run':
        _pearl(p, true, .31, bad, c.n < 0 ? '' : '${c.n}');
      case 'ang':
        _disc(p, '${c.n}', bad, .33);
      case 'fish':
        _fish(p, bad);
      case 'tap':
        _many(p, c.text.split('.'), ink);
      case 'kob':
        _c.drawCircle(p, _u * .32, _pen(ink, .05));
        _text('${c.n}', p, _u * .4, ink);
      case 'yaj':
        _arrowNumber(p, c.n, c.text, ink);
      case 'in' || 'out':
        final light = c.kind == 'in';
        final rect = RRect.fromRectAndRadius(
          _tile(c.at).deflate(_u * .07),
          Radius.circular(_u * .1),
        );
        _c
          ..drawRRect(
            rect,
            Paint()
              ..color = light
                  ? WorldLoopPalette.pearlLight
                  : WorldLoopPalette.pearlDark,
          )
          ..drawRRect(rect, _pen(bad ? colors.wrong : _rim, bad ? .07 : .04));
        _arrowNumber(
          p,
          c.n,
          c.text,
          bad
              ? colors.wrong
              : light
              ? WorldLoopPalette.pearlDark
              : WorldLoopPalette.pearlLight,
        );
      case 'mw' || 'mb':
        _pearl(p, c.kind == 'mw', .3, bad);
      case 'blk':
        _pearl(p, false, .33, bad);
    }
  }

  void _many(Offset p, List<String> part, Color ink) {
    for (final (i, s) in part.indexed) {
      final d = switch (part.length) {
        1 => Offset.zero,
        2 => Offset(-.18 + .36 * i, -.14 + .28 * i),
        3 => const [Offset(0, -.22), Offset(-.21, .17), Offset(.21, .17)][i],
        _ => const [
          Offset(0, -.26),
          Offset(-.26, 0),
          Offset(.26, 0),
          Offset(0, .26),
        ][i],
      };
      _text(s, p + d * _u, _u * (part.length == 1 ? .5 : .34), ink);
    }
  }

  /// Фигура-подсказка: клетки «x + 16·y» через точку.
  void _shape(Offset p, String form, Color ink) {
    final cells = [
      for (final n in form.split('.').map(int.parse)) (n % 16, n ~/ 16),
    ];
    final wide = cells.map((c) => c.$1).reduce(math.max) + 1;
    final tall = cells.map((c) => c.$2).reduce(math.max) + 1;
    final s = math.min(_u * .24, _u * .78 / math.max(wide, tall));
    final from = p - Offset(wide * s / 2, tall * s / 2);
    for (final (x, y) in cells) {
      _c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            from.dx + x * s,
            from.dy + y * s,
            s,
            s,
          ).deflate(s * .06),
          Radius.circular(s * .18),
        ),
        Paint()..color = ink,
      );
    }
  }

  void _fish(Offset p, bool bad) {
    final s = _u * .3;
    final body = Path()
      ..moveTo(p.dx - s, p.dy)
      ..quadraticBezierTo(p.dx - s * .2, p.dy - s * .95, p.dx + s * .5, p.dy)
      ..quadraticBezierTo(p.dx - s * .2, p.dy + s * .95, p.dx - s, p.dy)
      ..close();
    final tail = Path()
      ..moveTo(p.dx + s * .3, p.dy)
      ..lineTo(p.dx + s, p.dy - s * .6)
      ..lineTo(p.dx + s, p.dy + s * .6)
      ..close();
    final tint = Paint()
      ..color = bad
          ? colors.wrong
          : Color.lerp(
              WorldLoopPalette.water,
              colors.onCell,
              dark ? .35 : .15,
            )!;
    _c
      ..drawCircle(p, _u * .4, Paint()..color = colors.cellAlt)
      ..drawPath(body, tint)
      ..drawPath(tail, tint)
      ..drawCircle(
        p + Offset(-s * .55, -s * .12),
        s * .11,
        Paint()..color = colors.cell,
      );
  }

  void _ball(Offset p, Color tint, double r, bool bad) => _c
    ..drawCircle(p, _u * r, Paint()..color = tint)
    ..drawCircle(p, _u * r, _pen(bad ? colors.wrong : _rim, bad ? .06 : .035));

  void _pearl(Offset p, bool light, double r, bool bad, [String label = '']) {
    _ball(
      p,
      light ? WorldLoopPalette.pearlLight : WorldLoopPalette.pearlDark,
      r,
      bad,
    );
    if (label.isEmpty) return;
    _text(
      label,
      p,
      _u * .36,
      light ? WorldLoopPalette.pearlDark : WorldLoopPalette.pearlLight,
    );
  }

  void _disc(Offset p, String label, bool bad, [double r = .25]) {
    _c.drawCircle(p, _u * r, Paint()..color = colors.cellAlt);
    if (r > .3) _c.drawCircle(p, _u * r, _pen(bad ? colors.wrong : _wall, .04));
    _text(label, p, _u * .38, bad ? colors.wrong : colors.onCell);
  }

  void _arrowNumber(Offset p, int n, String arrow, Color ink) {
    final vertical = arrow == 'u' || arrow == 'd';
    final shift = vertical ? Offset(_u * .17, 0) : Offset(0, _u * .19);
    _text('$n', p - shift, _u * .36, ink);
    _icon(
      switch (arrow) {
        'u' => Icons.arrow_upward_rounded,
        'r' => Icons.arrow_forward_rounded,
        'd' => Icons.arrow_downward_rounded,
        _ => Icons.arrow_back_rounded,
      },
      p + shift,
      _u * .32,
      ink,
    );
  }

  void _dots() {
    final area = Rect.fromPoints(
      _xy(.5, .5),
      _xy(g.w - .5, g.h - .5),
    ).inflate(_u * .3);
    _c.drawRRect(
      RRect.fromRectAndRadius(area, Radius.circular(_u * .2)),
      Paint()..color = colors.cell,
    );
    final thin = Paint()
      ..color = colors.boardLine
      ..strokeWidth = 1;
    for (var c = 0; c < g.size; c++) {
      for (final way in const [0, 1]) {
        final n = k.step(c, way);
        if (n >= 0) _c.drawLine(_node(c), _node(n), thin);
      }
    }
  }

  void _text(String s, Offset p, double size, Color ink) => _glyph(
    s,
    p,
    TextStyle(
      color: ink,
      fontFamily: font,
      fontSize: size,
      fontWeight: FontWeight.w800,
      height: 1,
    ),
  );

  void _icon(IconData icon, Offset p, double size, Color ink) => _glyph(
    String.fromCharCode(icon.codePoint),
    p,
    TextStyle(
      color: ink,
      fontSize: size,
      fontFamily: icon.fontFamily,
      package: icon.fontPackage,
      height: 1,
    ),
  );

  void _glyph(String s, Offset p, TextStyle style) {
    final t = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    t.paint(_c, p - Offset(t.width / 2, t.height / 2));
  }

  @override
  bool shouldRepaint(_KnotPainter old) =>
      old.board != board ||
      !old.play.same(play) ||
      old.marks != marks ||
      old.badCells != badCells ||
      old.broken != broken ||
      old.won != won ||
      old.cue != cue ||
      old.colors != colors ||
      old.dark != dark;
}
