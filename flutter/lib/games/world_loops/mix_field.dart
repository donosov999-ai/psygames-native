import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import 'mix.dart';
import 'mode.dart';
import 'model.dart';
import 'story_pictures.dart';

/// Поле гибридов: квадратные клетки, соты, связанные поля и их знаки.
class MixField extends StatelessWidget {
  const MixField({
    super.key,
    required this.rule,
    required this.board,
    required this.play,
    this.broken = const {},
    this.badCells = const {},
    this.picked,
    this.won = false,
    this.cue,
    this.onDrag,
    this.onDragEnd,
    this.onMark,
  });
  final MixRule rule;
  final LoopBoard board;
  final WorldState play;
  final Set<int> broken, badCells;
  final int? picked;
  final bool won;
  final WorldState? cue;
  final void Function(int from, int to)? onDrag;
  final VoidCallback? onDragEnd;
  final ValueChanged<int>? onMark;

  int? _cell(Offset p, double unit) {
    int? best;
    var away = .56 * unit;
    for (var c = 0; c < board.grid.size; c++) {
      final (x, y) = mixCentre(rule, board.grid, c);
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
    final (wide, tall) = mixExtent(rule, board.grid);
    return AspectRatio(
      aspectRatio: wide / tall,
      child: LayoutBuilder(
        builder: (context, box) {
          final unit = box.maxWidth / wide;
          final paint = CustomPaint(
            size: box.biggest,
            painter: _MixPainter(
              rule: rule,
              board: board,
              play: play,
              broken: broken,
              badCells: badCells,
              picked: picked,
              won: won,
              cue: cue,
              colors: GamePlaySurface.boardOf(context),
              dark: Theme.of(context).brightness == Brightness.dark,
              font: DefaultTextStyle.of(context).style.fontFamily,
            ),
          );
          if (onDrag == null) return paint;
          return _MixTouch(
            cell: (p) => _cell(p, unit),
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

class _MixTouch extends StatefulWidget {
  const _MixTouch({
    required this.cell,
    required this.onDrag,
    required this.onDragEnd,
    required this.onMark,
    required this.child,
  });
  final int? Function(Offset p) cell;
  final void Function(int from, int to) onDrag;
  final VoidCallback onDragEnd;
  final ValueChanged<int> onMark;
  final Widget child;

  @override
  State<_MixTouch> createState() => _MixTouchState();
}

class _MixTouchState extends State<_MixTouch> {
  int? _at;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const ValueKey('world-loop-touch'),
    behavior: HitTestBehavior.opaque,
    onTapUp: (d) {
      if (widget.cell(d.localPosition) case final c?) widget.onMark(c);
    },
    onPanDown: (d) => _at = widget.cell(d.localPosition),
    onPanUpdate: (d) {
      final to = widget.cell(d.localPosition);
      if (to == null || to == _at) return;
      widget.onDrag(_at ?? to, to);
      _at = to;
    },
    onPanEnd: (_) {
      _at = null;
      widget.onDragEnd();
    },
    onPanCancel: () => _at = null,
    child: widget.child,
  );
}

/// Знаки под полем: фигуры набора, корабли флота, силуэты цифр.
class MixBank extends StatelessWidget {
  const MixBank(this.rule, this.board, {super.key});
  final MixRule rule;
  final LoopBoard board;

  static bool has(MixRule rule) => const {
    MixRule.hexaIslands, MixRule.figures, MixRule.traitorFleet, //
    MixRule.crissCross, MixRule.doubleCross,
  }.contains(rule);

  /// Список чисел занимает три строки, наборы знаков — одну.
  static bool _list(MixRule rule) =>
      rule == MixRule.crissCross || rule == MixRule.doubleCross;
  static double height(MixRule rule) => _list(rule) ? 72 : 44;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return SizedBox(
      height: height(rule),
      child: CustomPaint(
        size: Size(double.infinity, height(rule)),
        painter: _list(rule)
            ? _ListPainter(
                [for (final w in board.words.skip(1)) w.replaceAll('x', ' × ')],
                colors,
                DefaultTextStyle.of(context).style.fontFamily,
              )
            : _BankPainter(rule, board, colors),
      ),
    );
  }
}

/// Числа списка строками; размер букв подбирается под место.
class _ListPainter extends CustomPainter {
  _ListPainter(this.words, this.colors, this.font);
  final List<String> words;
  final GameColors colors;
  final String? font;

  @override
  void paint(Canvas canvas, Size size) {
    for (var type = 19.0; type > 8; type--) {
      final all = [
        for (final w in words)
          TextPainter(
            text: TextSpan(
              text: w,
              style: TextStyle(
                color: colors.onCell,
                fontFamily: font,
                fontSize: type,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout(),
      ];
      final gap = type * .9;
      final lines = <List<TextPainter>>[[]];
      var wide = 0.0;
      for (final t in all) {
        if (lines.last.isNotEmpty && wide + gap + t.width > size.width) {
          lines.add([]);
          wide = 0;
        }
        wide += (lines.last.isEmpty ? 0 : gap) + t.width;
        lines.last.add(t);
      }
      final row = all.first.height;
      if (row * lines.length > size.height && type > 9) continue;
      var y = (size.height - row * lines.length) / 2;
      for (final line in lines) {
        var x =
            (size.width -
                line.fold(0.0, (s, t) => s + t.width) -
                gap * (line.length - 1)) /
            2;
        for (final t in line) {
          t.paint(canvas, Offset(x, y));
          x += t.width + gap;
        }
        y += row;
      }
      return;
    }
  }

  @override
  bool shouldRepaint(_ListPainter old) =>
      old.words.join(' ') != words.join(' ') || old.colors != colors;
}

class _BankPainter extends CustomPainter {
  _BankPainter(this.rule, this.board, this.colors);
  final MixRule rule;
  final LoopBoard board;
  final GameColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = colors.link;
    final groups = <List<Offset>>[];
    final labels = <String>[];
    switch (rule) {
      case MixRule.figures:
        for (var i = 0; i < rule.side(board) - 2; i++) {
          groups.add([
            for (final (x, y) in mixFigures[i])
              Offset(x.toDouble(), y.toDouble()),
          ]);
          labels.add('${i + 1}');
        }
      case MixRule.hexaIslands:
        for (final form in board.words.skip(1)) {
          groups.add([
            for (final p in form.split('.'))
              if (p.split(':').map(int.parse).toList() case [final q, final r])
                Offset(q + r / 2, r * .866),
          ]);
          labels.add('');
        }
      default:
        for (final n in board.words.skip(1).map(int.parse)) {
          groups.add([for (var i = 0; i < n; i++) Offset(i.toDouble(), 0)]);
          labels.add('');
        }
    }
    double wide(List<Offset> g) =>
        g.map((p) => p.dx).reduce(math.max) -
        g.map((p) => p.dx).reduce(math.min) +
        1;
    double tall(List<Offset> g) => g.map((p) => p.dy).reduce(math.max) + 1;
    var total = -.8;
    for (final (i, g) in groups.indexed) {
      total += wide(g) + .8 + (labels[i].isEmpty ? 0 : .9);
    }
    final u = math.min(
      16.0,
      math.min(
        size.width / total,
        size.height / groups.map(tall).reduce(math.max),
      ),
    );
    var x = (size.width - total * u) / 2;
    for (final (i, g) in groups.indexed) {
      if (labels[i].isNotEmpty) {
        final t = TextPainter(
          text: TextSpan(
            text: labels[i],
            style: TextStyle(
              color: colors.onCell,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        t.paint(canvas, Offset(x, (size.height - t.height) / 2));
        x += u * .9 + 2;
      }
      final left = g.map((p) => p.dx).reduce(math.min);
      final top = (size.height - tall(g) * u) / 2;
      for (final p in g) {
        final r = Rect.fromLTWH(x + (p.dx - left) * u, top + p.dy * u, u, u);
        rule == MixRule.hexaIslands
            ? canvas.drawCircle(r.center, u * .47, ink)
            : canvas.drawRRect(
                RRect.fromRectAndRadius(
                  r.deflate(u * .05),
                  Radius.circular(u * .2),
                ),
                ink,
              );
      }
      x += (wide(g) + .8) * u;
    }
  }

  @override
  bool shouldRepaint(_BankPainter old) =>
      old.board != board || old.colors != colors;
}

class _MixPainter extends CustomPainter {
  _MixPainter({
    required this.rule,
    required this.board,
    required this.play,
    required this.broken,
    required this.badCells,
    required this.picked,
    required this.won,
    required this.cue,
    required this.colors,
    required this.dark,
    required this.font,
  });
  final MixRule rule;
  final LoopBoard board;
  final WorldState play;
  final Set<int> broken, badCells;
  final int? picked;
  final bool won, dark;
  final WorldState? cue;
  final GameColors colors;
  final String? font;

  LoopGrid get g => board.grid;
  late final MixJudge j = rule.judge(board);
  late double _u;
  late Canvas _c;

  Offset _at(int c) {
    final (x, y) = mixCentre(rule, g, c);
    return Offset(x, y) * _u;
  }

  List<(String, double, double)> _form(int c) => rule.hex
      ? mixHexagon
      : rule.tri
      ? (triUp(g, c) ? mixTriUp : mixTriDown)
      : mixSquare;

  Path _shape(int c, double k) {
    final p = _at(c);
    if (!rule.hex && !rule.tri) {
      return Path()..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: p, width: _u * k, height: _u * k),
          Radius.circular(_u * .12),
        ),
      );
    }
    return Path()..addPolygon([
      for (final (_, x, y) in _form(c)) p + Offset(x, y) * (_u * k),
    ], true);
  }

  int _v(int c) => play.cells.isEmpty ? 0 : play.cells[c];
  Color get _tone => won ? colors.correct : colors.link;
  bool _void(int c) => board.shaded.contains(c);

  @override
  void paint(Canvas canvas, Size size) {
    _c = canvas;
    _u = size.width / mixExtent(rule, g).$1;
    for (var c = 0; c < g.size; c++) {
      if (!_void(c)) _tile(c);
    }
    for (final c in board.clues) {
      if (c.kind != 'pic') continue;
      final box = Rect.fromCenter(
        center: _at(c.at),
        width: _u * .86,
        height: _u * .86,
      );
      StoryPainter(_c, box, colors).paint(c.text, c.n);
    }
    if (rule.ring) _seam();
    if (board.regions.isNotEmpty) _walls();
    if (rule == MixRule.oneWall) _divide();
    final clones = [
      for (final c in board.clues)
        if (c.kind == 'cln') c.text.split('-').map(int.parse).toList(),
    ];
    for (final i in clones.isEmpty ? const <int>[] : const [0, 1]) {
      _cage({for (final two in clones) two[i]}, colors.reward);
    }
    for (final (i, c) in board.clues.indexed) {
      if (c.kind == 'orb') _orbit(c, broken.contains(i));
    }
    for (var c = 0; c < g.size; c++) {
      if (j.inside[c]) _value(c);
    }
    for (final (i, c) in board.clues.indexed) {
      _clue(c, broken.contains(i));
    }
  }

  void _tile(int c) {
    final v = _v(c), inside = j.inside[c];
    var fill = colors.cell;
    if (!inside) {
      fill = rule == MixRule.bars || rule == MixRule.easyPool
          ? colors.cellAlt
          : Color.lerp(colors.cell, WorldLoopPalette.metal, .62)!;
    } else if (_ink(v)) {
      fill = _tone;
    } else if (rule == MixRule.oneWall && v > 0) {
      fill = Color.lerp(colors.cell, colors.reward, v == 1 ? .42 : .06)!;
    } else if (rule == MixRule.doubleYin && v > 2) {
      fill = Color.lerp(colors.cell, colors.reward, .35)!;
    } else if (rule.typed && j.fixed[c] > 0) {
      fill = colors.cellAlt;
    }
    final bad = badCells.contains(c);
    final cued = cue != null && cue!.cells[c] != v;
    final strong = bad || cued || picked == c;
    _c.drawPath(_shape(c, .95), Paint()..color = fill);
    _c.drawPath(
      _shape(c, strong ? .92 : .95),
      Paint()
        ..color = bad
            ? colors.wrong
            : cued
            ? colors.hint
            : picked == c
            ? colors.selected
            : colors.boardLine
        ..style = PaintingStyle.stroke
        ..strokeWidth = strong ? 3 : 1,
    );
  }

  /// Клетка закрашена целиком.
  bool _ink(int v) => switch (rule) {
    MixRule.binaryStars || MixRule.quadTents || MixRule.oneWall => false,
    MixRule.doubleYin || MixRule.hiddenMagnets || MixRule.bars => false,
    MixRule.blackHoles => v == 1 || v == 3,
    MixRule.figures => v == j.rule.side(board) - 1,
    _ when rule.typed => false,
    _ => v == 1,
  };

  void _value(int c) {
    final v = _v(c), p = _at(c), fixed = j.fixed[c] > 0;
    final rest = rule.idle(board);
    if (v == 0 || v == rest) {
      // Пустая по условию клетка либо пометка игрока «здесь пусто».
      final clue = j.clueAt[c] >= 0 && board.clues[j.clueAt[c]].kind != 'giv';
      if (v == 0 && !(fixed && j.fixed[c] == rest) || clue) return;
      if (rest == 0) return;
      if (rule == MixRule.oneWall) return;
      if (fixed) {
        final d = _u * .1;
        final pen = Paint()
          ..color = colors.onCell
          ..strokeWidth = math.max(1.6, _u * .05)
          ..strokeCap = StrokeCap.round;
        _c
          ..drawLine(p + Offset(-d, -d), p + Offset(d, d), pen)
          ..drawLine(p + Offset(d, -d), p + Offset(-d, d), pen);
      } else {
        _c.drawCircle(p, _u * .08, Paint()..color = colors.notesInk);
      }
      return;
    }
    final ink = badCells.contains(c)
        ? colors.wrong
        : won
        ? colors.correct
        : fixed
        ? colors.onCell
        : colors.link;
    switch (rule) {
      case MixRule.binaryStars:
        _icon(
          Icons.star_rounded,
          p,
          _u * .74,
          won ? colors.correct : colors.reward,
        );
      case MixRule.quadTents:
        _icon(Icons.festival_rounded, p, _u * .62, ink);
      case MixRule.aqreStars || MixRule.litsStars || MixRule.easyStars
          when v == (rule == MixRule.easyStars ? 4 : 3):
        _icon(
          Icons.star_rounded,
          p,
          _u * .7,
          won ? colors.correct : colors.reward,
        );
      case MixRule.kakuroStars when v == 10:
        _icon(
          Icons.star_rounded,
          p,
          _u * .7,
          won ? colors.correct : colors.reward,
        );
      case MixRule.blackHoles when v == 3:
        _c
          ..drawCircle(p, _u * .3, Paint()..color = colors.cell)
          ..drawCircle(p, _u * .2, Paint()..color = colors.reward);
      case MixRule.doubleYin:
        _ball(p, v.isOdd, _u * .33);
      case MixRule.hiddenMagnets:
        final d = _u * .22;
        final pen = Paint()
          ..color = v == 1
              ? MagnetPolePalette.positive
              : MagnetPolePalette.negative
          ..strokeWidth = _u * .12
          ..strokeCap = StrokeCap.round;
        _c.drawLine(p - Offset(d, 0), p + Offset(d, 0), pen);
        if (v == 1) _c.drawLine(p - Offset(0, d), p + Offset(0, d), pen);
      case MixRule.bars:
        final d = v == 1 ? Offset(_u * .48, 0) : Offset(0, _u * .48);
        _c.drawLine(
          p - d,
          p + d,
          Paint()
            ..color = _tone
            ..strokeWidth = _u * .16
            ..strokeCap = StrokeCap.round,
        );
      case MixRule.niagara when c % g.w == rule.side(board):
        break; // Поток рисуется вместе со своим числом.
      case MixRule.figures:
        if (_ink(v)) return;
        _figure(
          p,
          [for (final (x, y) in mixFigures[v - 1]) (x, y)],
          _u * .24,
          ink,
        );
      case MixRule.story:
        // Номер — на уголке: рисунок остаётся виден.
        final at = p + Offset(_u * .3, _u * .3);
        _c
          ..drawCircle(at, _u * .15, Paint()..color = ink)
          ..drawCircle(
            at,
            _u * .15,
            Paint()
              ..color = colors.cell
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
        _text('$v', at, _u * .2, colors.cell);
      case MixRule.starSudoku:
        _text('$v', p, _u * .36, ink);
      case _ when rule.typed:
        final label = rule.label(board, v);
        _text(label, p, _u * (label.length > 1 ? .4 : .48), ink);
      default:
        break;
    }
  }

  void _ball(Offset p, bool first, double r) {
    _c
      ..drawCircle(
        p,
        r,
        Paint()
          ..color = first
              ? WorldLoopPalette.pearlDark
              : WorldLoopPalette.pearlLight,
      )
      ..drawCircle(
        p,
        r,
        Paint()
          ..color = colors.onCell
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
  }

  void _figure(Offset p, List<(int, int)> cells, double u, Color ink) {
    final w = cells.map((x) => x.$1).reduce(math.max) + 1;
    final h = cells.map((x) => x.$2).reduce(math.max) + 1;
    for (final (x, y) in cells) {
      _c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            p.dx + (x - w / 2) * u,
            p.dy + (y - h / 2) * u,
            u,
            u,
          ).deflate(u * .05),
          Radius.circular(u * .18),
        ),
        Paint()..color = ink,
      );
    }
  }

  /// Стороны клеток, за которыми лежит другая группа.
  void _edges(bool Function(int c, int x) cut, Paint pen, {double inset = 0}) {
    for (var c = 0; c < g.size; c++) {
      if (!j.inside[c]) continue;
      final p = _at(c), form = _form(c);
      for (final (i, (way, x, y)) in form.indexed) {
        final next = j.step(c, way);
        if (!cut(c, next)) continue;
        final (_, x2, y2) = form[(i + 1) % form.length];
        final k = _u * (1 - inset);
        _c.drawLine(p + Offset(x, y) * k, p + Offset(x2, y2) * k, pen);
      }
    }
  }

  void _walls() => _edges(
    (c, x) =>
        board.regions[c] != '.' &&
        (x < 0 || board.regions[x] != board.regions[c]),
    Paint()
      ..color = Color.lerp(colors.boardLineStrong, colors.onCell, .55)!
      ..strokeWidth = math.max(2, _u * .055)
      ..strokeCap = StrokeCap.round,
  );

  void _divide() => _edges(
    (c, x) =>
        x >= 0 && _v(c) == 1 && _v(x) == 2 ||
        x >= 0 && won && _v(c) == 1 && _v(x) != 1,
    Paint()
      ..color = won ? colors.correct : colors.link
      ..strokeWidth = math.max(3, _u * .1)
      ..strokeCap = StrokeCap.round,
  );

  void _cage(Set<int> cells, Color ink) => _edges(
    (c, x) => cells.contains(c) && !cells.contains(x),
    Paint()
      ..color = ink
      ..strokeWidth = math.max(2, _u * .06)
      ..strokeCap = StrokeCap.round,
    inset: .1,
  );

  /// Склеенные края: пунктир слева и справа.
  void _seam() {
    final pen = Paint()
      ..color = colors.reward
      ..strokeWidth = math.max(2, _u * .07)
      ..strokeCap = StrokeCap.round;
    final rim = mixRim(rule) * _u;
    for (var y = 0; y < g.h; y++) {
      final (l, r) = (Offset(rim / 2, 0), Offset(rim * 1.5 + g.w * _u, 0));
      for (final (o, icon) in [
        (l, Icons.chevron_left_rounded),
        (r, Icons.chevron_right_rounded),
      ]) {
        _icon(icon, o + Offset(0, (y + .5) * _u), _u * .46, colors.reward);
      }
    }
    for (final x in [rim, rim + g.w * _u]) {
      for (var y = 0; y < g.h * 4; y++) {
        _c.drawLine(
          Offset(x, (y + .2) * _u / 4),
          Offset(x, (y + .7) * _u / 4),
          pen,
        );
      }
    }
  }

  void _orbit(LoopClue c, bool bad) {
    final p = _at(c.at);
    final pen = Paint()
      ..color = bad ? colors.wrong : colors.reward
      ..strokeWidth = math.max(2, _u * .055)
      ..style = PaintingStyle.stroke;
    for (final x in c.text.split('-').map(int.parse)) {
      final q = _at(x), d = (q - p) / (q - p).distance;
      _c.drawLine(p + d * (_u * .4), q - d * (_u * .33), pen);
      _c.drawCircle(q - d * (_u * .33), _u * .07, Paint()..color = pen.color);
    }
    _c.drawCircle(p, _u * .4, pen);
  }

  Offset _way(String way) {
    if (rule.hex) {
      return switch (way) {
        'l' => const Offset(-1, 0),
        'r' => const Offset(1, 0),
        'e' => const Offset(-.5, -.866),
        'a' => const Offset(.5, -.866),
        'c' => const Offset(-.5, .866),
        _ => const Offset(.5, .866),
      };
    }
    final (dx, dy) = mixWays[way]!;
    return Offset(dx.toDouble(), dy.toDouble());
  }

  void _arrow(
    Offset from,
    Offset d,
    double len,
    Color ink, [
    double wide = .06,
  ]) {
    final to = from + d * len, side = Offset(-d.dy, d.dx);
    final pen = Paint()
      ..color = ink
      ..strokeWidth = math.max(1.6, _u * wide)
      ..strokeCap = StrokeCap.round;
    _c
      ..drawLine(from, to, pen)
      ..drawLine(to, to - d * (len * .45) + side * (len * .35), pen)
      ..drawLine(to, to - d * (len * .45) - side * (len * .35), pen);
  }

  void _badge(Offset p, String label, Color ink, [double k = .36]) {
    final size = _u * k;
    final box = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: p,
        width: math.max(size * 1.3, size * (.62 * label.length + .55)),
        height: size * 1.3,
      ),
      Radius.circular(size * .6),
    );
    _c
      ..drawRRect(box, Paint()..color = colors.cellAlt)
      ..drawRRect(
        box,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    _text(label, p, size, ink);
  }

  /// Шахматная фигура: рисуется сама, потому что знаки ♜♝♚♛ есть не в каждом
  /// шрифте и на части телефонов превращаются в пустые квадраты.
  void _man(Offset p, String man, Color ink) {
    final path = Path()
      ..addRRect(
        RRect.fromLTRBR(-.3, .24, .3, .36, const Radius.circular(.04)),
      );
    void body(List<(double, double)> points) =>
        path.addPolygon([for (final (x, y) in points) Offset(x, y)], true);
    void ball(double x, double y, double r) =>
        path.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
    switch (man) {
      case 'R':
        body([
          (-.26, -.34), (-.14, -.34), (-.14, -.24), (-.06, -.24), (-.06, -.34),
          (.06, -.34), (.06, -.24), (.14, -.24), (.14, -.34), (.26, -.34),
          (.26, -.12), (.16, -.06), (.19, .22), (-.19, .22), (-.16, -.06),
          (-.26, -.12), //
        ]);
      case 'B':
        ball(0, -.34, .06);
        path
          ..moveTo(0, -.3)
          ..cubicTo(.3, -.1, .2, .06, .1, .1)
          ..lineTo(.18, .22)
          ..lineTo(-.18, .22)
          ..lineTo(-.1, .1)
          ..cubicTo(-.2, .06, -.3, -.1, 0, -.3)
          ..close();
      case 'K':
        body([
          (-.035, -.4), (.035, -.4), (.035, -.33), (.1, -.33), (.1, -.26),
          (.035, -.26), (.035, -.16), (-.035, -.16), (-.035, -.26),
          (-.1, -.26), (-.1, -.33), (-.035, -.33), //
        ]);
        path
          ..moveTo(0, -.14)
          ..cubicTo(.1, -.26, .34, -.2, .32, -.04)
          ..cubicTo(.31, .06, .22, .12, .2, .22)
          ..lineTo(-.2, .22)
          ..cubicTo(-.22, .12, -.31, .06, -.32, -.04)
          ..cubicTo(-.34, -.2, -.1, -.26, 0, -.14)
          ..close();
      case 'Q':
        body([
          (-.34, -.2), (-.18, .02), (-.15, -.28), (0, -.02), (.15, -.28),
          (.18, .02), (.34, -.2), (.2, .22), (-.2, .22), //
        ]);
        for (final (x, y) in const [
          (-.34, -.22), (-.15, -.31), (.15, -.31), (.34, -.22), //
        ]) {
          ball(x, y, .05);
        }
    }
    _c
      ..save()
      ..translate(p.dx, p.dy)
      ..scale(_u)
      ..drawPath(path, Paint()..color = ink)
      ..restore();
  }

  void _many(Offset p, List<String> parts, Color ink) {
    const spots = [
      [Offset.zero],
      [Offset(-.17, -.17), Offset(.17, .17)],
      [Offset(-.19, -.17), Offset(.19, -.17), Offset(0, .19)],
      [
        Offset(-.19, -.19),
        Offset(.19, -.19),
        Offset(-.19, .19),
        Offset(.19, .19),
      ],
    ];
    if (parts.isEmpty) return;
    final at = spots[math.min(parts.length, 4) - 1];
    for (final (i, x) in parts.take(4).indexed) {
      _text(x, p + at[i] * _u, _u * (parts.length == 1 ? .5 : .34), ink);
    }
  }

  void _clue(LoopClue c, bool bad) {
    if (const {'giv', 'cln', 'orb'}.contains(c.kind)) return;
    if (c.kind == 'mid') {
      final wide = 2 * g.w - 1;
      final p = Offset(c.at % wide / 2 + .5, c.at ~/ wide / 2 + .5) * _u;
      _c.drawCircle(
        p,
        _u * .13,
        Paint()..color = bad ? colors.wrong : colors.onCell,
      );
      _c.drawCircle(p, _u * .07, Paint()..color = colors.cell);
      return;
    }
    final p = _at(c.at);
    final inked = j.inside[c.at] && _ink(_v(c.at));
    final ink = bad
        ? colors.wrong
        : inked
        ? colors.onStrong
        : colors.onCell;
    switch (c.kind) {
      case 'cro':
        // Клетка общей цифры — в кружке.
        _c.drawCircle(
          p,
          _u * .39,
          Paint()
            ..color = bad ? colors.wrong : colors.reward
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(2, _u * .06),
        );
      case 'tapa':
        _many(p, c.text.split('.'), ink);
      case 'pool':
        _many(p, [
          for (final x in c.text.split('.')) rule.label(board, int.parse(x)),
        ], ink);
      case 'let':
        final parts = c.text.split('.');
        if (rule == MixRule.tapaGuard && parts.length > 1) {
          for (final x in parts) {
            final d = _way(x[1]);
            _text(x[0], p + d * (_u * .24), _u * .32, ink);
            _arrow(p + d * (_u * .39), d, _u * .05, ink, .035);
          }
        } else {
          _many(p, parts, ink);
        }
      case 'gua':
        _many(p, c.text == '-' ? const ['–'] : c.text.split(''), ink);
      case 'two':
        _text('${c.n}', p - Offset(_u * .17, _u * .17), _u * .38, ink);
        _c.drawCircle(
          p + Offset(_u * .02, _u * .22),
          _u * .06,
          Paint()..color = ink,
        );
        _text(c.text, p + Offset(_u * .24, _u * .2), _u * .3, ink);
      case 'man':
        _man(p, c.text, ink);
      case 'num' when c.n < 0:
        _text('?', p, _u * .5, ink);
      case 'num' || 'pri':
        _text('${c.n}', p, _u * .5, ink);
      case 'ring':
        _c.drawCircle(p, _u * .36, Paint()..color = colors.cellAlt);
        _c.drawCircle(
          p,
          _u * .36,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
        _text('${c.n}', p, _u * .42, ink);
      case 'see':
        _c.drawCircle(
          p,
          _u * .36,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
        _text(c.text, p, _u * .42, ink);
      case 'cnt' || 'grp':
        final label = c.kind == 'cnt' ? '${c.n}' : c.text.replaceAll('.', '+');
        _text(
          label,
          p - Offset(_u * (.34 - label.length * .06), _u * .28),
          _u * .3,
          ink,
        );
      case 'out':
        final letters = rule == MixRule.easyStars;
        _text(letters ? rule.label(board, c.n) : '${c.n}', p, _u * .46, ink);
      case 'gap':
        _badge(
          p,
          rule == MixRule.quadAbc ? rule.label(board, c.n) : '${c.n}',
          ink,
          .46,
        );
      case 'ball':
        if (_v(c.at) == 0) _ball(p, c.n == 1, _u * .2);
      case 'tre':
        _icon(
          Icons.park_rounded,
          p,
          _u * .7,
          bad ? colors.wrong : colors.correct,
        );
      case 'fall':
        final v = _v(c.at);
        _c.drawPath(
          _shape(c.at, .8),
          Paint()
            ..color = Color.lerp(colors.cell, WorldLoopPalette.water, .45)!,
        );
        _text('${c.n}', p, _u * .44, ink);
        for (final (k, d) in const [(1, Offset(-1, 0)), (2, Offset(1, 0))]) {
          if (v == k) _arrow(p + d * (_u * .26), d, _u * .2, _tone, .08);
        }
      case 'dot':
        final way = c.text[0], x = j.step(c.at, way), white = c.text[1] == 'w';
        final d = _way(way) * (_u / 2);
        final spots = [p + d];
        if (rule.ring && way == 'r' && x < c.at) spots.add(_at(x) - d);
        for (final q in spots) {
          _c
            ..drawCircle(
              q,
              _u * .12,
              Paint()
                ..color = white
                    ? WorldLoopPalette.pearlLight
                    : WorldLoopPalette.pearlDark,
            )
            ..drawCircle(
              q,
              _u * .12,
              Paint()
                ..color = bad ? colors.wrong : colors.onCell
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.4,
            );
        }
      case 'less':
        // Остриё смотрит на меньшее число.
        final d = _way(c.text),
            side = Offset(-d.dy, d.dx),
            q = p + d * (_u * .5);
        final pen = Paint()
          ..color = bad ? colors.wrong : colors.onCell
          ..strokeWidth = math.max(2, _u * .06)
          ..strokeCap = StrokeCap.round;
        _c.drawCircle(q, _u * .15, Paint()..color = colors.cellAlt);
        for (final k in const [-1.0, 1.0]) {
          _c.drawLine(
            q - d * (_u * .07),
            q + d * (_u * .07) + side * (_u * .1 * k),
            pen,
          );
        }
      case 'cage':
        _cage({c.at, j.step(c.at, c.text)}, bad ? colors.wrong : colors.reward);
      case 'way':
        _c.drawCircle(p, _u * .07, Paint()..color = ink);
        for (final way in c.text.split('')) {
          final d = _way(way);
          _arrow(p + d * (_u * .14), d, _u * .26, ink);
        }
      case 'swo':
        // Клинок — длинный конец, рукоять с гардой — короткий.
        final d = _way(c.text), side = Offset(-d.dy, d.dx);
        final pen = Paint()
          ..color = ink
          ..strokeWidth = _u * .1
          ..strokeCap = StrokeCap.round;
        _arrow(p - d * (_u * .1), d, _u * .5, ink, .1);
        _c
          ..drawLine(p - d * (_u * .4), p, pen)
          ..drawLine(
            p - d * (_u * .16) - side * (_u * .2),
            p - d * (_u * .16) + side * (_u * .2),
            pen,
          );
      case 'sum':
        final r = Rect.fromCenter(center: p, width: _u * .95, height: _u * .95);
        final light = bad ? colors.wrong : colors.onStrong;
        _c.drawLine(
          r.topLeft,
          r.bottomRight,
          Paint()
            ..color = light.withValues(alpha: .6)
            ..strokeWidth = 1,
        );
        if (c.n > 0) {
          _text('${c.n}', p + Offset(_u * .2, -_u * .22), _u * .32, light);
        }
        if (c.text != '0') {
          _text(c.text, p + Offset(-_u * .2, _u * .22), _u * .32, light);
        }
      case 'fig':
        if (c.text == '-') {
          _text('–', p, _u * .5, ink);
          return;
        }
        final cells = [
          for (final x in c.text.split('_'))
            if (x.split('x').map(int.parse).toList() case [final a, final b])
              (a, b),
        ];
        final side =
            cells.map((x) => math.max(x.$1, x.$2)).reduce(math.max) + 1;
        _figure(p, cells, _u * math.min(.24, .8 / side), ink);
    }
  }

  void _text(String s, Offset p, double size, Color ink) {
    final t = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: ink,
          fontFamily: font,
          fontSize: size,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    t.paint(_c, p - Offset(t.width / 2, t.height / 2));
  }

  void _icon(IconData icon, Offset p, double size, Color ink) {
    final t = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          color: ink,
          fontSize: size,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    t.paint(_c, p - Offset(t.width / 2, t.height / 2));
  }

  @override
  bool shouldRepaint(_MixPainter old) =>
      old.board != board ||
      !old.play.same(play) ||
      old.badCells != badCells ||
      old.picked != picked ||
      old.broken != broken ||
      old.won != won ||
      old.cue != cue ||
      old.colors != colors ||
      old.dark != dark;
}
