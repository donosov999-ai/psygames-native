import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';

/// Свои рисунки «Что было раньше»: у каждой истории направление видно по
/// самой картинке — огарок не дорастает обратно до свечи.
const storySteps = {
  'candle': 4, 'apple': 5, 'plant': 6, 'house': 6, 'domino': 7, 'egg': 5, //
  'tree': 6, 'snow': 6, 'pizza': 8, 'moth': 6, 'match': 8, //
};

final class StoryPainter {
  StoryPainter(this._c, this._r, this._colors);
  final Canvas _c;
  final Rect _r;
  final GameColors _colors;

  Offset _p(double x, double y) =>
      Offset(_r.left + x * _r.width, _r.top + y * _r.height);
  double get _u => _r.width;
  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  static const _dark = WorldLoopPalette.pearlDark;
  static const _light = WorldLoopPalette.pearlLight;
  static final _wood = _mix(WorldLoopPalette.fire, _dark, .45);
  static final _red = _mix(WorldLoopPalette.fire, WorldLoopPalette.dawn, .25);
  static const _green = WorldLoopPalette.miasma;

  Paint _fill(Color c) => Paint()..color = c;
  Paint _line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w * _u
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  Paint get _edge => _line(_colors.onCell, .018);

  void _shape(Path path, Color c) => _c
    ..drawPath(path, _fill(c))
    ..drawPath(path, _edge);
  void _poly(List<(double, double)> points, Color c) => _shape(
    Path()..addPolygon([for (final (x, y) in points) _p(x, y)], true),
    c,
  );
  void _box(
    double x,
    double y,
    double w,
    double h,
    Color c, [
    double r = .02,
  ]) => _shape(
    Path()..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromPoints(_p(x, y), _p(x + w, y + h)),
        Radius.circular(r * _u),
      ),
    ),
    c,
  );
  void _oval(double x, double y, double rx, double ry, Color c) => _shape(
    Path()..addOval(
      Rect.fromCenter(
        center: _p(x, y),
        width: 2 * rx * _r.width,
        height: 2 * ry * _r.height,
      ),
    ),
    c,
  );
  void _stroke(List<(double, double)> points, Color c, double w) => _c.drawPath(
    Path()..addPolygon([for (final (x, y) in points) _p(x, y)], false),
    _line(c, w),
  );
  void _flame(double x, double y, double s) {
    for (final (k, c) in [
      (1.0, WorldLoopPalette.fire),
      (.55, WorldLoopPalette.energy),
    ]) {
      final d = s * k;
      final a = _p(x, y - 1.6 * d), b = _p(x, y);
      _c.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..cubicTo(
            a.dx + 1.3 * d * _u,
            a.dy + 1.1 * d * _u,
            b.dx + .5 * d * _u,
            b.dy,
            b.dx,
            b.dy,
          )
          ..cubicTo(
            b.dx - .5 * d * _u,
            b.dy,
            a.dx - 1.3 * d * _u,
            a.dy + 1.1 * d * _u,
            a.dx,
            a.dy,
          ),
        _fill(c),
      );
    }
  }

  void _leaf(double x, double y, double dx, double dy) {
    final a = _p(x, y), b = _p(x + dx, y + dy);
    final side = Offset(-(b - a).dy, (b - a).dx) * .45;
    final mid = Offset.lerp(a, b, .5)!;
    _shape(
      Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(mid.dx + side.dx, mid.dy + side.dy, b.dx, b.dy)
        ..quadraticBezierTo(mid.dx - side.dx, mid.dy - side.dy, a.dx, a.dy),
      _green,
    );
  }

  /// Кадр [step] истории [name], считая с первого.
  void paint(String name, int step) {
    final last = storySteps[name]!, t = (step - 1) / (last - 1);
    switch (name) {
      case 'candle':
        _candle(t);
      case 'apple':
        _apple(step - 1);
      case 'plant':
        _plant(step);
      case 'house':
        _house(step);
      case 'domino':
        _dominoes(step - 1);
      case 'egg':
        _egg(step);
      case 'tree':
        _tree(step);
      case 'snow':
        _snowman(t);
      case 'pizza':
        _pizza(step - 1);
      case 'moth':
        _moth(step);
      default:
        _match(t);
    }
  }

  void _candle(double t) {
    final top = .3 + .42 * t;
    _oval(.5, .86, .3 + .06 * t, .05, WorldLoopPalette.metal);
    if (t > 0) _oval(.5, .83, .13 + .12 * t, .035, _light);
    _box(.4, top, .2, .84 - top, _light);
    _stroke([(.5, top), (.5, top - .05)], _dark, .025);
    _flame(.5, top - .03, .09);
  }

  void _apple(int bites) {
    if (bites == 4) {
      _poly([
        (.38, .34), (.62, .34), (.55, .5), (.55, .66), (.62, .84), //
        (.38, .84), (.45, .66), (.45, .5),
      ], _light);
      _oval(.5, .58, .018, .035, _dark);
    } else {
      var body = Path()
        ..addOval(Rect.fromCircle(center: _p(.4, .6), radius: .25 * _u))
        ..addOval(Rect.fromCircle(center: _p(.6, .6), radius: .25 * _u));
      body = Path.combine(
        PathOperation.union,
        body,
        Path()..addOval(Rect.fromCircle(center: _p(.5, .66), radius: .2 * _u)),
      );
      for (final (x, y) in const [
        (.86, .5), (.12, .62), (.8, .76), //
      ].take(bites)) {
        body = Path.combine(
          PathOperation.difference,
          body,
          Path()..addOval(Rect.fromCircle(center: _p(x, y), radius: .17 * _u)),
        );
      }
      _shape(body, _red);
    }
    _stroke([(.5, .37), (.54, .22)], _wood, .035);
    _leaf(.54, .26, .17, -.06);
  }

  void _soil() => _poly([
    (.06, .82), (.28, .77), (.72, .77), (.94, .82), (.94, .95), (.06, .95), //
  ], _wood);

  void _plant(int step) {
    _soil();
    if (step == 1) {
      _oval(.5, .87, .06, .04, WorldLoopPalette.energy);
      return;
    }
    final top = const [.68, .54, .4, .32, .32][step - 2];
    _stroke([(.5, .78), (.5, top)], _green, .04);
    if (step == 2) {
      _leaf(.5, .69, .12, -.07);
      return;
    }
    _leaf(.5, .7, .22, -.1);
    _leaf(.5, .7, -.22, -.1);
    if (step > 3) {
      _leaf(.5, .54, .19, -.1);
      _leaf(.5, .54, -.19, -.1);
    }
    if (step == 5) _oval(.5, .3, .06, .09, WorldLoopPalette.dawn);
    if (step == 6) {
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3;
        _oval(
          .5 + .12 * math.cos(a),
          .25 + .12 * math.sin(a),
          .075,
          .075,
          WorldLoopPalette.dawn,
        );
      }
      _oval(.5, .25, .07, .07, WorldLoopPalette.energy);
    }
  }

  void _house(int step) {
    _box(.14, .82, .72, .08, WorldLoopPalette.metal);
    if (step > 1) _box(.2, .46, .6, .36, _light);
    if (step > 5) _box(.64, .16, .1, .22, _red);
    if (step > 2) _poly([(.1, .46), (.5, .16), (.9, .46)], _red);
    if (step > 3) _box(.28, .58, .15, .24, _wood);
    if (step > 4) _box(.54, .56, .18, .14, WorldLoopPalette.ice);
    if (step > 5) {
      _oval(.72, .1, .035, .03, WorldLoopPalette.metal);
      _oval(.79, .06, .045, .035, WorldLoopPalette.metal);
    }
  }

  void _dominoes(int down) {
    _stroke([(.05, .8), (.95, .8)], _colors.onCell, .02);
    for (var i = 5; i >= 0; i--) {
      final x = .13 + i * .13;
      _c.save();
      final foot = _p(x, .79);
      _c.translate(foot.dx, foot.dy);
      // Упавшая лежит на следующей, последняя — на столе.
      if (i < down) _c.rotate(i == 5 ? 1.4 : (i == down - 1 ? .75 : 1.05));
      final r = Rect.fromLTWH(-.03 * _u, -.42 * _u, .06 * _u, .42 * _u);
      _c
        ..drawRRect(
          RRect.fromRectAndRadius(r, Radius.circular(.015 * _u)),
          _fill(WorldLoopPalette.violet),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(r, Radius.circular(.015 * _u)),
          _edge,
        );
      _c.restore();
    }
  }

  void _chick(double x, double y, double r) {
    _oval(x, y, r, r, WorldLoopPalette.energy);
    _oval(x - r * .35, y - r * .2, .02, .02, _dark);
    _oval(x + r * .35, y - r * .2, .02, .02, _dark);
    _poly([
      (x - r * .2, y + r * .05), (x + r * .2, y + r * .05), //
      (x, y + r * .4),
    ], WorldLoopPalette.fire);
  }

  void _egg(int step) {
    if (step < 4) {
      _oval(.5, .56, .26, .34, _light);
      if (step > 1) {
        const crack = [
          (.25, .5), (.35, .44), (.42, .54), (.5, .45), //
          (.58, .54), (.66, .45), (.75, .52),
        ];
        _stroke(crack.sublist(0, step == 2 ? 3 : 7), _dark, .025);
      }
      return;
    }
    if (step == 4) {
      _chick(.5, .5, .2);
      _poly([
        (.3, .3), (.36, .16), (.5, .1), (.64, .16), (.7, .3), (.6, .24), //
        (.5, .32), (.4, .24),
      ], _light);
    } else {
      _chick(.5, .44, .24);
      _stroke([(.42, .67), (.42, .8)], WorldLoopPalette.fire, .03);
      _stroke([(.58, .67), (.58, .8)], WorldLoopPalette.fire, .03);
      _poly([
        (.03, .7),
        (.12, .76),
        (.2, .69),
        (.29, .75),
        (.26, .9),
        (.08, .9),
      ], _light);
      _poly([
        (.71, .72),
        (.8, .78),
        (.88, .7),
        (.97, .76),
        (.94, .9),
        (.74, .9),
      ], _light);
      return;
    }
    _poly([
      (.24, .56), (.34, .64), (.42, .55), (.5, .64), (.58, .55), (.66, .64), //
      (.76, .56), (.72, .78), (.6, .89), (.4, .89), (.28, .78),
    ], _light);
  }

  void _crown(double x, double y) {
    for (final (dx, dy) in const [(-.13, .05), (.13, .05), (0.0, -.09)]) {
      _oval(x + dx, y + dy, .16, .15, _green);
    }
  }

  void _tree(int step) {
    _stroke([(.05, .9), (.95, .9)], _colors.onCell, .02);
    if (step < 5) {
      _c.save();
      final foot = _p(.45, .78);
      if (step == 4) {
        _c
          ..translate(foot.dx, foot.dy)
          ..rotate(.42)
          ..translate(-foot.dx, -foot.dy);
      }
      _box(.38, .36, .14, step == 4 ? .4 : .54, _wood);
      _crown(.45, .27);
      _c.restore();
      if (step == 4) _box(.38, .8, .14, .1, _wood);
      if (step == 2 || step == 3) {
        final deep = step == 2 ? .05 : .1;
        _poly([(.53, .72), (.53 - deep, .77), (.53, .82)], _light);
      }
      if (step < 4) {
        _stroke([(.92, .86), (.72, .62)], _wood, .035);
        _poly([
          (.62, .62),
          (.72, .52),
          (.78, .62),
          (.7, .7),
        ], WorldLoopPalette.metal);
      }
      return;
    }
    _box(.1, .78, .15, .12, _wood);
    if (step == 5) {
      _box(.27, .77, .36, .13, _wood);
      _crown(.76, .74);
    } else {
      for (final (x, y) in const [
        (.45, .82),
        (.62, .82),
        (.79, .82),
        (.535, .67),
        (.705, .67),
        (.62, .52), //
      ]) {
        _oval(x, y, .08, .08, _wood);
        _oval(x, y, .04, .04, _mix(_wood, _light, .5));
      }
    }
  }

  void _snowman(double t) {
    final k = 1 - t;
    _oval(.5, .88, .2 + .24 * t, .05, WorldLoopPalette.water);
    if (t < 1) {
      final low = .22 * (.45 + .55 * k), mid = .16 * (.35 + .65 * k);
      final base = .88 - low;
      _oval(.5, base, low, low, _light);
      final head = base - low - mid * .7;
      _oval(.5, head, mid, mid, _light);
      _oval(.5 - mid * .4, head - mid * .15, .02, .02, _dark);
      _oval(.5 + mid * .4, head - mid * .15, .02, .02, _dark);
      _poly([
        (.5, head),
        (.5 + mid * 1.1, head + mid * .25),
        (.5, head + mid * .3), //
      ], WorldLoopPalette.fire);
      _box(.5 - mid * .7, head - mid * 1.75, mid * 1.4, mid * .95, _dark);
      _box(.5 - mid * 1.1, head - mid * .95, mid * 2.2, mid * .2, _dark);
    } else {
      _box(.38, .68, .24, .14, _dark);
      _box(.31, .8, .38, .035, _dark);
      _poly([(.7, .84), (.86, .88), (.7, .9)], WorldLoopPalette.fire);
    }
    _oval(.86, .14, .08, .08, WorldLoopPalette.energy);
  }

  void _pizza(int eaten) {
    _oval(.5, .52, .42, .42, WorldLoopPalette.metal);
    final r = Rect.fromCircle(center: _p(.5, .52), radius: .36 * _u);
    for (var i = eaten; i < 8; i++) {
      final from = -math.pi / 2 + i * math.pi / 4;
      _shape(
        Path()
          ..moveTo(r.center.dx, r.center.dy)
          ..arcTo(r, from, math.pi / 4, false)
          ..close(),
        WorldLoopPalette.energy,
      );
      final a = from + math.pi / 8;
      _oval(.5 + .22 * math.cos(a), .52 + .22 * math.sin(a), .045, .045, _red);
    }
  }

  void _worm(int parts, double r) {
    for (var i = parts - 1; i >= 0; i--) {
      _oval(.28 + i * r * 1.35, .6 - r * (i.isOdd ? 1 : .55), r, r, _green);
    }
    _oval(.27, .57 - r * .6, .014, .014, _dark);
  }

  void _moth(int step) {
    if (step < 4) {
      _leaf(.08, .72, .84, -.04);
      if (step == 1) {
        for (final (x, y) in const [(.42, .66), (.5, .63), (.55, .69)]) {
          _oval(x, y, .035, .035, _light);
        }
      } else {
        step == 2 ? _worm(4, .05) : _worm(6, .085);
      }
      return;
    }
    if (step < 6) {
      _stroke([(.1, .14), (.9, .14)], _wood, .05);
      _stroke([(.5, .16), (.5, .26)], _light, .02);
      _oval(.5, .53, .15, .28, _mix(_green, _light, .35));
      for (final y in const [.42, .53, .64]) {
        _stroke([(.38, y), (.5, y + .04), (.62, y)], _dark, .015);
      }
      if (step == 5) {
        _poly([(.5, .5), (.42, .66), (.5, .8), (.58, .66)], _dark);
        _poly([
          (.5, .56),
          (.45, .68),
          (.5, .9),
          (.55, .68),
        ], WorldLoopPalette.violet);
      }
      return;
    }
    for (final s in const [-1.0, 1.0]) {
      _oval(.5 + s * .2, .4, .19, .2, WorldLoopPalette.violet);
      _oval(.5 + s * .16, .66, .14, .15, WorldLoopPalette.dawn);
      _oval(.5 + s * .22, .38, .06, .06, WorldLoopPalette.energy);
      _stroke([(.5, .3), (.5 + s * .1, .14)], _dark, .02);
    }
    _oval(.5, .52, .045, .24, _dark);
  }

  void _match(double t) {
    // Головка слева, огонь идёт к правому концу.
    const left = .1, right = .92;
    final at = left + (right - left) * t;
    _box(left, .6, right - left, .07, _mix(_wood, _light, .55));
    if (t > 0) _box(left, .6, at - left, .07, _dark);
    if (t == 0) {
      _oval(left + .02, .635, .055, .055, _red);
    } else {
      _oval(left + .02, .635, .04, .04, _dark);
      if (t < 1) _flame(at, .64, .13);
    }
    if (t == 1) {
      _stroke(
        [(.86, .5), (.82, .4), (.88, .3), (.84, .2)],
        WorldLoopPalette.metal,
        .025,
      );
    }
  }
}
