import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import 'cells.dart';
import 'knot.dart';
import 'knot_field.dart';
import 'logic.dart';
import 'mix.dart';
import 'mix_field.dart';
import 'mode.dart';
import 'model.dart';
import 'paths.dart';
import 'regions.dart';
import 'rules.dart';
import 'sudoku_rules.dart';
import 'trail_field.dart';
import 'trails.dart';

/// Знаки «Шёпота петли»: буквы доски рисуются фигурами, языка у них нет.
const loopSigns = [
  Icons.circle,
  Icons.square_rounded,
  Icons.change_history_rounded,
  Icons.star_rounded,
  Icons.favorite_rounded,
];
IconData loopSign(String letter) => loopSigns['ABCDE'.indexOf(letter)];

/// Placement in cell units for an arrow or corner circle sharing a tile
/// with outside clues. Leave a visible gap from each badge's inner edge.
@visibleForTesting
Rect sashiganeClueBounds(Set<String> sides, double diameter) {
  final lane = Rect.fromLTRB(
    sides.contains('l') ? .35 : 0,
    sides.contains('u') ? .34 : 0,
    sides.contains('r') ? .65 : 1,
    sides.contains('d') ? .66 : 1,
  );
  final size = math.min(diameter, math.min(lane.width, lane.height));
  final half = size / 2;
  return Rect.fromCenter(
    center: Offset(
      .5
          .clamp(
            lane.left + half,
            math.max(lane.left + half, lane.right - half),
          )
          .toDouble(),
      .5
          .clamp(lane.top + half, math.max(lane.top + half, lane.bottom - half))
          .toDouble(),
    ),
    width: size,
    height: size,
  );
}

/// Одно и то же поле у партии, превью и разбора.
class LoopField extends StatelessWidget {
  const LoopField({
    super.key,
    required this.rule,
    required this.board,
    required this.play,
    this.marks = const {},
    this.broken = const {},
    this.badCells = const {},
    this.picked,
    this.won = false,
    this.cue,
    this.onDrag,
    this.onDragEnd,
    this.onMark,
  });

  final WorldMode rule;
  final LoopBoard board;
  final WorldState play;

  /// Пометки игрока «сюда линия не идёт».
  final Set<int> marks;

  /// Номера подсказок, которым готовая петля противоречит.
  final Set<int> broken;

  /// Клетки, которые нарушают саму механику.
  final Set<int> badCells;

  /// Выбранная клетка в режимах с числами.
  final int? picked;
  final bool won;

  /// Следующий ход, на который показывает разбор.
  final WorldState? cue;
  final void Function(int from, int to)? onDrag;
  final VoidCallback? onDragEnd;
  final ValueChanged<int>? onMark;

  @override
  Widget build(BuildContext context) {
    final mode = rule;
    if (mode is MixRule) {
      return MixField(
        rule: mode,
        board: board,
        play: play,
        broken: broken,
        badCells: badCells,
        picked: picked,
        won: won,
        cue: cue,
        onDrag: onDrag,
        onDragEnd: onDragEnd,
        onMark: onMark,
      );
    }
    if (mode is KnotRule) {
      return KnotField(
        rule: mode,
        board: board,
        play: play,
        marks: marks,
        broken: broken,
        badCells: badCells,
        won: won,
        cue: cue,
        onDrag: onDrag,
        onDragEnd: onDragEnd,
        onMark: onMark,
      );
    }
    if (mode is! TrailRule) return _grid(context);
    return TrailField(
      rule: mode,
      board: board,
      play: play,
      broken: broken,
      badCells: badCells,
      won: won,
      cue: cue,
      onDrag: onDrag,
      onDragEnd: onDragEnd,
      onMark: onMark,
    );
  }

  Widget _grid(BuildContext context) => AspectRatio(
    aspectRatio: board.grid.w / board.grid.h,
    child: LayoutBuilder(
      builder: (context, box) {
        final unit = box.maxWidth / board.grid.w;
        final paint = CustomPaint(
          size: box.biggest,
          painter: _LoopPainter(
            rule: rule,
            board: board,
            play: play,
            badCells: badCells,
            picked: picked,
            marks: marks,
            broken: broken,
            won: won,
            cue: cue,
            colors: GamePlaySurface.boardOf(context),
            dark: Theme.of(context).brightness == Brightness.dark,
            font: DefaultTextStyle.of(context).style.fontFamily,
          ),
        );
        if (onDrag == null) return paint;
        return _LoopTouch(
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

/// Палец ведёт линию от узла к узлу; быстрый жест не теряет клетки.
class _LoopTouch extends StatefulWidget {
  const _LoopTouch({
    required this.grid,
    required this.unit,
    required this.onDrag,
    required this.onDragEnd,
    required this.onMark,
    required this.child,
  });
  final LoopGrid grid;
  final double unit;
  final void Function(int from, int to) onDrag;
  final VoidCallback onDragEnd;
  final ValueChanged<int> onMark;
  final Widget child;

  @override
  State<_LoopTouch> createState() => _LoopTouchState();
}

class _LoopTouchState extends State<_LoopTouch> {
  int? _at;

  int _cell(Offset p) {
    final x = (p.dx / widget.unit).floor().clamp(0, widget.grid.w - 1);
    final y = (p.dy / widget.unit).floor().clamp(0, widget.grid.h - 1);
    return y * widget.grid.w + x;
  }

  void _move(Offset p) {
    final to = _cell(p);
    var from = _at;
    if (from == null || to == from) return;
    // Клетка засчитана, когда палец вошёл в неё глубже края: дрожь на
    // границе не рисует и не стирает участок.
    final centre = Offset(
      (to % widget.grid.w + .5) * widget.unit,
      (to ~/ widget.grid.w + .5) * widget.unit,
    );
    if ((p - centre).distance > widget.unit * .46) return;
    final w = widget.grid.w;
    while (from != to) {
      final dx = to % w - from! % w, dy = to ~/ w - from ~/ w;
      final next = dx.abs() >= dy.abs() ? from + dx.sign : from + dy.sign * w;
      widget.onDrag(from, next);
      from = next;
    }
    _at = to;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const ValueKey('world-loop-touch'),
    behavior: HitTestBehavior.opaque,
    onTapUp: (d) => widget.onMark(_cell(d.localPosition)),
    onPanDown: (d) => _at = _cell(d.localPosition),
    onPanUpdate: (d) => _move(d.localPosition),
    onPanEnd: (_) {
      _at = null;
      widget.onDragEnd();
    },
    onPanCancel: () => _at = null,
    child: widget.child,
  );
}

class _LoopPainter extends CustomPainter {
  _LoopPainter({
    required this.rule,
    required this.board,
    required this.play,
    required this.badCells,
    required this.picked,
    required this.marks,
    required this.broken,
    required this.won,
    required this.cue,
    required this.colors,
    required this.dark,
    required this.font,
  });

  final String? font;

  final WorldMode rule;
  final LoopBoard board;
  final WorldState play;
  final Set<int> marks, broken, badCells;
  final int? picked;
  final bool won, dark;
  final WorldState? cue;
  final GameColors colors;

  LoopGrid get g => board.grid;
  int get edges => play.edges;
  WorldInk get ink => rule.ink;
  late double _u;
  late Canvas _c;

  Offset _node(int i) => Offset((i % g.w + .5) * _u, (i ~/ g.w + .5) * _u);
  Rect _tile(int i) => Rect.fromLTWH(i % g.w * _u, i ~/ g.w * _u, _u, _u);

  Offset _face(int f) => _node(faceNode(g, f)) + Offset(_u / 2, _u / 2);

  (Color, IconData)? get _terrain => switch (rule) {
    LoopRule.iceWalk => (WorldLoopPalette.ice, Icons.ac_unit_rounded),
    LoopRule.fireWalk => (
      WorldLoopPalette.fire,
      Icons.local_fire_department_rounded,
    ),
    LoopRule.waterWalk => (WorldLoopPalette.water, Icons.water_rounded),
    LoopRule.energyWalk => (WorldLoopPalette.energy, Icons.bolt_rounded),
    LoopRule.miasmaWalk => (
      WorldLoopPalette.miasma,
      Icons.bubble_chart_rounded,
    ),
    LoopRule.morningWalk => (WorldLoopPalette.dawn, Icons.wb_twilight_rounded),
    LoopRule.roboticWalk => (WorldLoopPalette.metal, Icons.settings_rounded),
    LoopRule.matrixWalk => (WorldLoopPalette.violet, Icons.grid_view_rounded),
    LoopRule.adjacentWalk => (WorldLoopPalette.violet, Icons.terrain_rounded),
    _ => null,
  };

  @override
  void paint(Canvas canvas, Size size) {
    _c = canvas;
    _u = size.width / g.w;
    rule.dots ? _dots() : _tiles();
    if (ink == WorldInk.regions) {
      _walls();
    } else {
      _regions();
    }
    if (rule is SudokuRule) _sudokuSigns();
    if (rule == CellRule.quadPentopia) _split();
    if (ink == WorldInk.line) {
      _line();
    } else {
      _cells();
    }
    for (final (i, clue) in board.clues.indexed) {
      _clue(clue, broken.contains(i));
    }
    if (rule.dots) _points();
    for (final cell in marks) {
      final c = _node(cell), r = _u * .13;
      final p = Paint()
        ..color = colors.notesInk
        ..strokeWidth = math.max(1.6, _u * .045)
        ..strokeCap = StrokeCap.round;
      canvas
        ..drawLine(c + Offset(-r, -r), c + Offset(r, r), p)
        ..drawLine(c + Offset(r, -r), c + Offset(-r, r), p);
    }
  }

  void _tiles() {
    final gap = math.max(1.0, _u * .025);
    final mode = rule;
    final trace = won && mode is LoopRule && mode.shades
        ? mode.traces(board, edges).firstOrNull
        : null;
    final joined = ink == WorldInk.regions ? g.masks(edges) : null;
    // Освещённые клетки видны сразу: считать лучи глазами — не часть задачи.
    final light = <int>{};
    if (mode is LogicRule && mode.lamps) {
      final judge = mode.judge(board);
      for (final (c, v) in play.cells.indexed) {
        if (v == 1) light.addAll([c, ...judge.lit(c)]);
      }
    }
    for (var i = 0; i < g.size; i++) {
      if (_header(i)) continue; // Полоса подсказок — не клетки поля.
      final rect = RRect.fromRectAndRadius(
        _tile(i).deflate(gap),
        Radius.circular(_u * .12),
      );
      var fill = colors.cell;
      if (board.shaded.contains(i)) {
        fill = switch (_terrain) {
          (final tint, _) => Color.lerp(colors.cell, tint, dark ? .42 : .38)!,
          _ => Color.lerp(colors.cell, WorldLoopPalette.metal, .5)!,
        };
      }
      if (board.blocked.contains(i)) {
        fill = ink == WorldInk.slashes || rule == PathRule.golemGrad
            ? colors.cellAlt
            : Color.lerp(colors.cell, WorldLoopPalette.metal, .62)!;
      } else if (_dark(i)) {
        fill = won ? colors.correct : colors.link;
      } else if (light.contains(i)) {
        fill = Color.lerp(colors.cell, colors.reward, dark ? .3 : .32)!;
      } else if (_given(i)) {
        fill = colors.cellAlt;
      } else if (joined != null && joined[i] != 0) {
        fill = Color.lerp(
          fill,
          won ? colors.correct : colors.link,
          dark ? .3 : .22,
        )!;
      } else if (trace != null && !trace.visits(i)) {
        fill = colors.boardLineStrong;
      }
      final bad = badCells.contains(i);
      final cued = cue != null && _changed(i);
      _c.drawRRect(rect, Paint()..color = fill);
      _c.drawRRect(
        rect,
        Paint()
          ..color = bad
              ? colors.wrong
              : cued
              ? colors.hint
              : picked == i
              ? colors.selected
              : colors.boardLine
          ..style = PaintingStyle.stroke
          ..strokeWidth = bad || cued || picked == i ? 3 : 1,
      );
      if (board.shaded.contains(i)) {
        if (_terrain case (final tint, final icon)) {
          _icon(
            icon,
            _tile(i).topLeft + Offset(_u * .24, _u * .24),
            _u * .27,
            Color.lerp(tint, colors.onCell, dark ? .25 : .35)!,
          );
        }
      }
    }
  }

  bool _changed(int i) => ink == WorldInk.line
      ? false
      : ink == WorldInk.regions
      ? g.masks(cue!.edges)[i] != g.masks(edges)[i]
      : cue!.cells[i] != play.cells[i];

  /// Стены между областями игрока: соединённые клетки сливаются.
  void _walls() {
    final wall = Paint()
      ..color = Color.lerp(colors.boardLineStrong, colors.onCell, .55)!
      ..strokeWidth = math.max(2, _u * .055)
      ..strokeCap = StrokeCap.round;
    final owner = List.filled(g.size, 0);
    for (final (i, r) in regionList(g, edges).indexed) {
      for (final c in r) {
        owner[c] = i;
      }
    }
    final mask = g.masks(edges);
    for (var i = 0; i < g.size; i++) {
      final r = _tile(i);
      for (final (side, a, b) in [
        (loopRight, r.topRight, r.bottomRight),
        (loopDown, r.bottomLeft, r.bottomRight),
        (loopLeft, r.topLeft, r.bottomLeft),
        (loopUp, r.topLeft, r.topRight),
      ]) {
        final n = g.step(i, side);
        final loose = mask[i] == 0 && (n < 0 || mask[n] == 0);
        if (!loose && (n < 0 || owner[n] != owner[i])) _c.drawLine(a, b, wall);
      }
    }
  }

  /// Разрез между четырьмя полями.
  void _split() {
    final line = Paint()
      ..color = colors.onCell
      ..strokeWidth = math.max(3, _u * .1);
    final x = g.w / 2 * _u, y = g.h / 2 * _u;
    _c
      ..drawLine(Offset(x, 0), Offset(x, g.h * _u), line)
      ..drawLine(Offset(0, y), Offset(g.w * _u, y), line);
  }

  bool _header(int i) => switch (rule) {
    LogicRule(header: true) ||
    SudokuRule(header: true) => i < g.w || i % g.w == 0,
    SudokuRule.greySums || SudokuRule.tenBoxes => false,
    SudokuRule(free: true) => board.blocked.contains(i),
    LogicRule(frame: true) =>
      i < g.w || i % g.w == 0 || i % g.w == g.w - 1 || i >= g.size - g.w,
    _ => false,
  };

  void _pencilled(int i, int mask) {
    if (mask == 0) return;
    for (var d = 1; d <= 10; d++) {
      if (mask >> d & 1 == 0) continue;
      if (d == 10 || rule == SudokuRule.fractions || rule == SudokuRule.names) {
        final at = Offset(
          d == 10 ? 0 : (d - 1) % 3 - 1,
          d == 10 ? 1.4 : (d - 1) ~/ 3 - 1,
        );
        final name = (rule as SudokuRule).label(board, d);
        _text(
          name,
          _node(i) + at * (_u * .27),
          _u * (name.length > 1 ? .17 : .24),
          colors.notesInk,
        );
        continue;
      }
      final at = Offset((d - 1) % 3 - 1, (d - 1) ~/ 3 - 1);
      _text('$d', _node(i) + at * (_u * .27), _u * .24, colors.notesInk);
    }
  }

  /// Знаки судоку ложатся под цифры: линия идёт широкой полупрозрачной лентой.
  void _sudokuSigns() {
    if (rule case final SudokuRule mode when mode.free) _freeSigns(mode);
    if (rule == SudokuRule.antiDiagonal || rule == SudokuRule.hundredDiagonal) {
      final pen = Paint()
        ..color = colors.link.withValues(alpha: .5)
        ..strokeWidth = math.max(1.5, _u * .05);
      _c
        ..drawLine(Offset.zero, Offset(g.w * _u, g.h * _u), pen)
        ..drawLine(Offset(g.w * _u, 0), Offset(0, g.h * _u), pen);
    }
    for (final (i, c) in board.clues.indexed) {
      final ink = broken.contains(i)
          ? colors.wrong
          : rule == SudokuRule.hundredSequence
          ? colors
                .link // Серая линия терялась бы на закрашенных клетках.
          : Color.lerp(colors.onCell, colors.cell, dark ? .45 : .5)!;
      final band = Paint()
        ..color = ink.withValues(alpha: .42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = _u * .3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final thin = Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, _u * .05);
      Path way(List<int> cells) =>
          Path()..addPolygon([for (final x in cells) _node(x)], false);
      final p = _node(c.at.clamp(0, g.size - 1));
      switch (c.kind) {
        case 'path':
          if (rule == SudokuRule.zeroArrow) {
            final cells = SudokuJudge.path(c.text);
            final a = _node(cells[cells.length - 2]), z = _node(cells.last);
            final d = (z - a) / _u, side = Offset(-d.dy, d.dx);
            band.strokeWidth = _u * .12;
            _c
              ..drawPath(way(cells), band)
              ..drawPath(
                Path()..addPolygon([
                  z - d * (_u * .2) + side * (_u * .2),
                  z + d * (_u * .1),
                  z - d * (_u * .2) - side * (_u * .2),
                ], false),
                band,
              )
              ..drawCircle(_node(cells.first), _u * .4, thin);
            break;
          }
          _c.drawPath(way(SudokuJudge.path(c.text)), band);
          if (rule == SudokuRule.tunnel) {
            for (final x in [
              SudokuJudge.path(c.text).first,
              SudokuJudge.path(c.text).last,
            ]) {
              _c.drawCircle(_node(x), _u * .38, thin);
            }
          }
        case 'tree':
          // Одна дорожка на все ветви, иначе развилка темнее.
          final all = Path();
          for (final leg in c.text.split('/')) {
            all.addPath(way(SudokuJudge.path(leg)), Offset.zero);
          }
          _c.drawPath(all, band);
        case 'fork':
          final part = c.text.split('/').map(SudokuJudge.path).toList();
          final all = way(part[0]);
          for (final tip in part[1]) {
            all
              ..moveTo(_node(part[0].last).dx, _node(part[0].last).dy)
              ..lineTo(_node(tip).dx, _node(tip).dy);
          }
          _c.drawPath(all, band..strokeWidth = _u * .16);
          for (final tip in part[1]) {
            _c.drawCircle(_node(tip), _u * .38, thin);
          }
        case 'same':
          final cells = SudokuJudge.path(c.text);
          _c.drawRRect(
            RRect.fromRectAndRadius(
              _tile(cells.first)
                  .expandToInclude(_tile(cells.last))
                  .deflate(_u * .09),
              Radius.circular(_u * .3),
            ),
            thin..strokeWidth = math.max(2, _u * .08),
          );
        case 'ring':
          _c.drawCircle(p, _u * .39, thin);
        case 'cage' when (rule as SudokuRule).halved:
          _halfCage(FreeSudoku.halves(c.text), i);
        case 'cage' || 'ref':
          _cage(SudokuJudge.path(c.text).toSet(), thin);
        case 'therm':
          final cells = FreeSudoku.halves(c.text);
          final line = [for (final (x, half) in cells) _halfNode(x, half)];
          _c
            ..drawPath(
              Path()..addPolygon(line, false),
              band
                ..strokeWidth = _u * .2
                ..color = ink.withValues(alpha: .5),
            )
            ..drawCircle(
              line.first,
              _u * (cells.first.$2 < 0 ? .3 : .19),
              Paint()..color = ink.withValues(alpha: .5),
            );
        case 'stick':
          final cells = SudokuJudge.path(c.text);
          _c.drawPath(way(cells), band..strokeWidth = _u * .1);
          _c.drawRect(
            Rect.fromCircle(center: _node(cells.first), radius: _u * .36),
            thin..strokeWidth = math.max(2, _u * .07),
          );
          for (final x in cells.skip(1)) {
            _c.drawCircle(
              _node(x),
              _u * .37,
              Paint()..color = ink.withValues(alpha: .3),
            );
          }
        case 'clock':
          final cells = SudokuJudge.path(c.text);
          final box = RRect.fromRectAndRadius(
            _tile(cells.first)
                .expandToInclude(_tile(cells.last))
                .deflate(_u * .08),
            Radius.circular(_u * .2),
          );
          _c
            ..drawRRect(box, Paint()..color = ink.withValues(alpha: .16))
            ..drawRRect(box, thin..strokeWidth = math.max(2, _u * .06));
          final mid = (_node(cells[1]) + _node(cells[2])) / 2;
          for (final k in const [-1, 1]) {
            _c.drawCircle(
              mid + Offset(0, k * _u * .14),
              _u * .07,
              Paint()..color = ink,
            );
          }
        case 'stem':
          _c.drawLine(
            _node(c.at),
            _node(c.n),
            band
              ..strokeWidth = _u * .16
              ..color = colors.link.withValues(alpha: .55),
          );
          for (final x in [c.at, c.n]) {
            _c.drawCircle(_node(x), _u * .38, thin..color = colors.link);
          }
        case 'diag':
          _c.drawPath(way(SudokuJudge.path(c.text)), thin);
        case 'zone':
          final cells = SudokuJudge.path(c.text).toSet();
          for (final x in cells) {
            _c.drawRect(
              _tile(x).deflate(_u * .05),
              Paint()..color = ink.withValues(alpha: .24),
            );
          }
          _cage(cells, thin);
        case 'evn' || 'odd':
          final box = Rect.fromCircle(center: p, radius: _u * .37);
          final fill = Paint()..color = ink.withValues(alpha: .34);
          c.kind == 'odd' ? _c.drawOval(box, fill) : _c.drawRect(box, fill);
        case 'sq':
          _c.drawRRect(
            RRect.fromRectAndRadius(
              _tile(c.at)
                  .expandToInclude(_tile(c.at + g.w + 1))
                  .deflate(_u * .08),
              Radius.circular(_u * .16),
            ),
            thin..strokeWidth = math.max(2, _u * .07),
          );
      }
    }
  }

  /// Подпись на перекрестье или границе: плашка держит её читаемой.
  ///
  /// Тёплая заливка — только у условий: белые и голубые цифры на поле стоят
  /// в клетках, и спутать их с условием нельзя.
  void _badge(Offset p, String label, Color ink, [double? at]) {
    final plate = GameColors.positionMarker(
      dark ? Brightness.dark : Brightness.light,
    );
    final bad = ink == colors.wrong;
    final size =
        _u *
        (at ??
            (rule == SudokuRule.fractions
                ? .29
                : label.length > 2
                ? .31
                : .36));
    final box = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: p,
        width: math.max(size * 1.15, size * (.62 * label.length + .3)),
        height: size * 1.15,
      ),
      Radius.circular(size * .5),
    );
    _c
      ..drawRRect(box, Paint()..color = bad ? colors.wrong : plate.fill)
      ..drawRRect(
        box,
        Paint()
          ..color = colors.cell
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, _u * .035),
      );
    _text(label, p, size, bad ? colors.cell : plate.ink);
  }

  /// Сумма рамки: плашка в верхнем углу, цифра клетки её не задевает.
  void _tag(int cell, String label, Color ink) {
    const size = .26;
    final wide = math.max(size * 1.15, size * (.62 * label.length + .3));
    _badge(
      _tile(cell).topLeft + Offset(wide / 2 + .03, .165) * _u,
      label,
      ink,
      size,
    );
  }

  /// Подсказка за краем: число, цифры, стрелка или пара с расстоянием.
  void _head(LoopClue c, Color ink) {
    final p = _node(c.at), down = c.at < g.w;
    if (rule == SudokuRule.rossini) {
      final up = c.text == '+';
      _icon(
        _arrow(down ? (up ? 'd' : 'u') : (up ? 'r' : 'l')),
        p,
        _u * .6,
        ink,
      );
      return;
    }
    if (rule == SudokuRule.distances || rule == SudokuRule.unordered) {
      _text(c.text.replaceAll('.', '–'), p - Offset(0, _u * .2), _u * .36, ink);
      _badge(p + Offset(0, _u * .23), '${c.n}', ink);
      return;
    }
    if (c.n >= 0) return _text('${c.n}', p, _u * .46, ink);
    final part = c.text.split('.');
    for (final (i, d) in part.indexed) {
      final k = (i - (part.length - 1) / 2) * _u * .4;
      _text(d, p + (down ? Offset(0, k) : Offset(k, 0)), _u * .4, ink);
    }
  }

  /// Пунктир по внутреннему краю зоны.
  void _cage(Set<int> cells, Paint pen) {
    pen.strokeWidth = math.max(1.2, _u * .035);
    final inset = _u * .07;
    void dashes(Offset a, Offset z) {
      final n = math.max(3, ((z - a).distance / (_u * .16)).round());
      for (var k = 0; k < n; k++) {
        _c.drawLine(
          Offset.lerp(a, z, k / n)!,
          Offset.lerp(a, z, (k + .55) / n)!,
          pen,
        );
      }
    }

    for (final c in cells) {
      final r = _tile(c);
      bool own(int side) => cells.contains(g.step(c, side));
      final l = own(loopLeft) ? 0.0 : inset, t = own(loopUp) ? 0.0 : inset;
      final e = own(loopRight) ? 0.0 : inset, d = own(loopDown) ? 0.0 : inset;
      if (t > 0) dashes(r.topLeft + Offset(l, t), r.topRight + Offset(-e, t));
      if (d > 0) {
        dashes(r.bottomLeft + Offset(l, -d), r.bottomRight + Offset(-e, -d));
      }
      if (l > 0) dashes(r.topLeft + Offset(l, t), r.bottomLeft + Offset(l, -d));
      if (e > 0) {
        dashes(r.topRight + Offset(-e, t), r.bottomRight + Offset(-e, -d));
      }
    }
  }

  void _sudokuClue(LoopClue c, bool bad) {
    final ink = bad ? colors.wrong : colors.onCell;
    switch (c.kind) {
      case 'dot':
        final (a, z) = g.ends(c.at);
        final p = (_node(a) + _node(z)) / 2;
        if (rule == SudokuRule.termination) {
          _c.drawCircle(p, _u * .16, Paint()..color = colors.cellAlt);
          _text('0', p, _u * .28, ink);
        } else {
          final fill = switch (rule) {
            SudokuRule(free: true) =>
              c.n == 1
                  ? WorldLoopPalette.pearlDark
                  : WorldLoopPalette.pearlLight,
            SudokuRule.squares => WorldLoopPalette.pearlDark,
            SudokuRule.transparent => WorldLoopPalette.metal,
            _ => WorldLoopPalette.pearlLight,
          };
          _c
            ..drawCircle(p, _u * .12, Paint()..color = fill)
            ..drawCircle(
              p,
              _u * .12,
              Paint()
                ..color = ink
                ..style = PaintingStyle.stroke
                ..strokeWidth = bad ? 2.4 : 1.2,
            );
        }
      case 'arr':
        for (final way in c.text.split('')) {
          final p = _node(c.at) + _way(way) * (_u * .36);
          _icon(_arrow(way), p, _u * .36, ink);
        }
      case 'cage' || 'sum':
        if (c.n >= 0) _tag(c.at, '${c.n}', ink);
      case 'ref':
        // Одна буква: сверху цифра, снизу сумма пары.
        final name = String.fromCharCode(65 + c.n);
        for (final x in [c.at, SudokuJudge.path(c.text).first]) {
          _corner(x, name, bad, bad ? null : colors.link);
        }
      case 'frac':
        final (a, z) = g.ends(c.at);
        _badge((_node(a) + _node(z)) / 2, c.text, ink);
      case 'op':
        final (a, z) = g.ends(c.at);
        _badge((_node(a) + _node(z)) / 2, '${c.n}', ink);
      case 'squa':
        final (a, z) = g.ends(c.at);
        final box = Rect.fromCircle(
          center: (_node(a) + _node(z)) / 2,
          radius: _u * .11,
        );
        _c
          ..drawRect(box, Paint()..color = WorldLoopPalette.metal)
          ..drawRect(
            box,
            Paint()
              ..color = ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = bad ? 2.4 : 1.2,
          );
      case 'mid' when rule == SudokuRule.diceLink:
        _c.drawLine(
          _node(c.at) - Offset(0, _u * .3),
          _node(c.at) + Offset(0, _u * .3),
          Paint()
            ..color = bad ? colors.wrong : colors.link
            ..strokeWidth = math.max(2, _u * .08)
            ..strokeCap = StrokeCap.round,
        );
      case 'mid':
        _badge(_node(c.at), '${c.n}', ink);
      case 'ray':
        final p = _node(c.at), way = _way(c.text[0]);
        _text(
          c.n >= 0 ? '${c.n}' : c.text[1],
          p - way * (_u * .16),
          _u * .4,
          c.n >= 0 || bad ? ink : colors.link,
        );
        _icon(_arrow(c.text[0]), p + way * (_u * .26), _u * .34, ink);
      case 'word':
        final down = c.at < 2 * g.w, all = c.text.split('');
        final gap = math.min(.42, 1.9 / all.length) * _u;
        for (final (k, d) in all.indexed) {
          final far = (all.length - 1 - k) * gap + _u * .3;
          _text(
            (rule as SudokuRule).label(board, int.parse(d)),
            _node(c.at) +
                (down ? Offset(0, _u * .5 - far) : Offset(_u * .5 - far, 0)),
            math.min(_u * .4, gap * 1.15),
            ink,
          );
        }
      case 'gsum':
        final r = _tile(c.at), right = c.text == 'r';
        _c.drawLine(
          r.topLeft,
          r.bottomRight,
          Paint()
            ..color = colors.cellAlt
            ..strokeWidth = 1,
        );
        _text(
          '${c.n}',
          r.center +
              Offset(right ? _u * .2 : -_u * .2, right ? -_u * .22 : _u * .22),
          _u * .32,
          bad ? colors.wrong : WorldLoopPalette.pearlDark,
        );
      case 'shape':
        final part = c.text.split('.');
        final wide = int.parse(part[0]);
        for (final (k, d) in part[1].split('').indexed) {
          if (d == '0') continue;
          final at =
              _node(c.at) +
              Offset((k % wide) * .82 * _u, (k ~/ wide) * .82 * _u);
          final box = Rect.fromCenter(
            center: at,
            width: _u * .82,
            height: _u * .82,
          );
          _c
            ..drawRect(box, Paint()..color = colors.cellAlt)
            ..drawRect(
              box,
              Paint()
                ..color = ink
                ..style = PaintingStyle.stroke
                ..strokeWidth = bad ? 2.4 : 1.2,
            );
          _text(d, at, _u * .42, ink);
        }
      case 'let':
        _corner(c.at, c.text, bad, bad ? null : colors.link);
      case 'head':
        _head(c, ink);
      case 'less':
        final (a, z) = g.ends(c.at);
        // Острый конец — у меньшей цифры, как в подписи правила.
        final way = (_node(z) - _node(a)) / _u * (c.text == '<' ? 1.0 : -1.0);
        final side = Offset(-way.dy, way.dx) * (_u * .15);
        final tip = (_node(a) + _node(z)) / 2 - way * (_u * .1);
        final open = tip + way * (_u * .2);
        _c.drawPath(
          Path()..addPolygon([open + side, tip, open - side], false),
          Paint()
            ..color = bad ? colors.wrong : colors.link
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(2, _u * .07)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      case 'wall':
        final (a, z) = g.ends(c.at);
        _badge((_node(a) + _node(z)) / 2, '${c.n}', ink);
      case 'bar':
        final p = _node(c.at) + Offset(_u / 2, _u / 2);
        final d = Offset(_u * .2, c.text == 'x' ? _u * .2 : -_u * .2);
        _c.drawLine(
          p - d,
          p + d,
          Paint()
            ..color = bad ? colors.wrong : colors.link
            ..strokeWidth = math.max(3, _u * .1)
            ..strokeCap = StrokeCap.round,
        );
      case 'vert':
        final p = _node(c.at) + Offset(_u / 2, _u / 2);
        switch (rule) {
          case SudokuRule.battenburg:
            final q = _u * .13;
            for (var k = 0; k < 4; k++) {
              _c.drawRect(
                p + Offset(k % 2 * q - q, k ~/ 2 * q - q) & Size(q, q),
                Paint()
                  ..color = k == 0 || k == 3
                      ? WorldLoopPalette.pearlDark
                      : WorldLoopPalette.pearlLight,
              );
            }
            _c.drawRect(
              Rect.fromCircle(center: p, radius: q),
              Paint()
                ..color = ink
                ..style = PaintingStyle.stroke
                ..strokeWidth = bad ? 2.4 : 1.2,
            );
          case SudokuRule.dotSum:
            _pearl(p, false, .12, bad, '');
          default:
            _badge(p, switch (c.text) {
              'x' => '×',
              '-' => '−',
              final t => t,
            }, ink);
        }
      case 'pip':
        for (var k = 0; k < 9; k++) {
          if (c.n >> k & 1 == 0) continue;
          _c.drawCircle(_pip(c.at, k), _u * .1, Paint()..color = ink);
        }
      case 'list':
        final part = c.text.split('.'), down = c.at < g.w;
        final gap = math.min(.3, .92 / part.length) * _u;
        for (final (i, s) in part.indexed) {
          final d = (i - part.length + 1) * gap + _u * .32;
          _text(
            s == '-' ? '–' : s,
            _node(c.at) + (down ? Offset(0, d) : Offset(d, 0)),
            math.min(_u * .4, gap * (part.length == 1 ? 1.3 : 1.1)),
            ink,
          );
        }
    }
  }

  /// Клетка закрашена целиком: тёмная при закраске либо чёрная среди чисел.
  bool _dark(int i) {
    if (play.cells.isEmpty) return false;
    final mode = rule, v = play.cells[i];
    if (mode is LogicRule && mode.blocks) return v == mode.black(board);
    return ink == WorldInk.shade &&
        v == 1 &&
        !(mode is LogicRule && mode.pieces);
  }

  /// Данное заранее: такую клетку не меняют.
  bool _given(int i) => switch (rule) {
    final LogicRule mode => ink != WorldInk.shade && mode.fixed(board, i),
    final SudokuRule mode => mode.fixed(board, i),
    _ => false,
  };

  void _token(Offset p, bool first, bool given) {
    final edge = Paint()
      ..color = colors.onCell
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, _u * (given ? .07 : .035));
    if (rule == LogicRule.noFour) {
      // Крестик и кружок различаются формой, а не одним цветом.
      final pen = Paint()
        ..color = won
            ? colors.correct
            : first
            ? colors.link
            : colors.reward
        ..style = PaintingStyle.stroke
        ..strokeWidth = _u * .12
        ..strokeCap = StrokeCap.round;
      final r = _u * .22;
      if (first) {
        _c
          ..drawLine(p + Offset(-r, -r), p + Offset(r, r), pen)
          ..drawLine(p + Offset(r, -r), p + Offset(-r, r), pen);
      } else {
        _c.drawCircle(p, r, pen);
      }
      return;
    }
    _c
      ..drawCircle(
        p,
        _u * .33,
        Paint()
          ..color = first
              ? WorldLoopPalette.pearlDark
              : WorldLoopPalette.pearlLight,
      )
      ..drawCircle(p, _u * .33, edge);
  }

  void _logicCell(LogicRule mode, int i, int v) {
    final p = _node(i);
    if (mode.pieces && v == 1) {
      _icon(
        mode.lamps
            ? Icons.lightbulb_rounded
            : mode == LogicRule.lighthouses
            ? Icons.sailing_rounded
            : Icons.star_rounded,
        p,
        _u * .72,
        badCells.contains(i)
            ? colors.wrong
            : won
            ? colors.correct
            : colors.reward,
      );
      return;
    }
    switch (mode.fill) {
      case LogicFill.shade:
        // Точка — пометка «останется светлой».
        if (v == 2) {
          _c.drawCircle(p, _u * .08, Paint()..color = colors.notesInk);
        }
      case LogicFill.stones:
        _token(p, v == 1, mode.fixed(board, i));
      case LogicFill.digits:
        if (mode.blocks && v == mode.black(board)) return;
        final area = mode.together(board, i);
        if (area[area.length ~/ 2] != i) return; // Одно число на область.
        _text(
          '$v',
          p,
          _u * .46,
          badCells.contains(i)
              ? colors.wrong
              : won
              ? colors.correct
              : mode.fixed(board, i)
              ? colors.onCell
              : colors.link,
        );
    }
  }

  void _cells() {
    if (play.cells.isEmpty) return;
    final stroke = Paint()
      ..color = won ? colors.correct : colors.link
      ..strokeWidth = _u * .13
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < g.size; i++) {
      final v = play.cells[i];
      if (v == 0) {
        if (rule is SudokuRule) _pencilled(i, play.cells[g.size + i]);
        continue;
      }
      if (rule case final LogicRule mode) {
        _logicCell(mode, i, v);
        continue;
      }
      final p = _node(i), r = _tile(i);
      switch (ink) {
        case WorldInk.numbers
            when rule is SudokuRule && (rule as SudokuRule).free:
          _freeDigit(rule as SudokuRule, i, v);
        case WorldInk.numbers:
          final fixed = board.clues.any((c) => c.kind == 'giv' && c.at == i);
          _text(
            '$v',
            p,
            _u * (v > 9 ? .4 : .46),
            badCells.contains(i)
                ? colors.wrong
                : won
                ? colors.correct
                : fixed
                ? colors.onCell
                : colors.link,
          );
        case WorldInk.dashes:
          final d = v == 1 ? Offset(_u * .32, 0) : Offset(0, _u * .32);
          _c.drawLine(p - d, p + d, stroke);
        case WorldInk.slashes:
          v == 1
              ? _c.drawLine(r.topRight, r.bottomLeft, stroke)
              : _c.drawLine(r.topLeft, r.bottomRight, stroke);
        default:
          break;
      }
    }
  }

  void _dots() {
    final area = Rect.fromLTRB(
      _u / 2,
      _u / 2,
      (g.w - .5) * _u,
      (g.h - .5) * _u,
    );
    _c.drawRRect(
      RRect.fromRectAndRadius(area.inflate(_u * .3), Radius.circular(_u * .2)),
      Paint()..color = colors.cell,
    );
    final thin = Paint()
      ..color = colors.boardLine
      ..strokeWidth = 1;
    for (var e = 0; e < g.edgeCount; e++) {
      final (a, b) = g.ends(e);
      _c.drawLine(_node(a), _node(b), thin);
    }
  }

  void _points() {
    final mask = g.masks(edges);
    for (var i = 0; i < g.size; i++) {
      _c.drawCircle(
        _node(i),
        _u * (mask[i] == 0 ? .055 : .07),
        Paint()..color = colors.onCell,
      );
    }
  }

  void _regions() {
    if (board.regions.isEmpty) return;
    final dotted = {
      for (final c in board.clues)
        if (c.kind == 'eq') board.regions[c.at],
    };
    final wall = Paint()
      ..color = Color.lerp(colors.boardLineStrong, colors.onCell, .55)!
      ..strokeWidth = math.max(2, _u * .055)
      ..strokeCap = StrokeCap.round;
    void border(Offset a, Offset b, bool dots) {
      if (!dots) {
        _c.drawLine(a, b, wall);
        return;
      }
      for (var k = 0; k < 4; k++) {
        _c.drawLine(
          Offset.lerp(a, b, k / 4 + .04)!,
          Offset.lerp(a, b, k / 4 + .15)!,
          wall,
        );
      }
    }

    for (var i = 0; i < g.size; i++) {
      final r = _tile(i);
      for (final (side, a, b) in [
        (loopRight, r.topRight, r.bottomRight),
        (loopDown, r.bottomLeft, r.bottomRight),
        (loopLeft, r.topLeft, r.bottomLeft),
        (loopUp, r.topLeft, r.topRight),
      ]) {
        final next = g.step(i, side);
        final mine = _side(i, side);
        final other = next < 0
            ? '.'
            : _side(next, switch (side) {
                loopRight => loopLeft,
                loopLeft => loopRight,
                loopUp => loopDown,
                _ => loopUp,
              });
        if (mine == other || mine == '.') continue;
        // Общую стену рисует левая или верхняя клетка.
        if (other != '.' && (side == loopLeft || side == loopUp)) continue;
        border(a, b, dotted.contains(mine) && !_solid(other));
      }
    }
  }

  late final Map<int, String> _halves = {
    if (rule case SudokuRule(halved: true))
      for (final c in board.clues)
        if (c.kind == 'half') c.at: c.text,
  };

  /// Область у стороны клетки: у разрезанной их две.
  String _side(int i, int side) {
    final text = _halves[i];
    if (text == null || text.length < 2) return board.regions[i];
    final upper =
        side == loopUp || side == (text[0] == 'x' ? loopRight : loopLeft);
    return text[upper ? 1 : 2];
  }

  /// Середина половины клетки; -1 — клетка целая.
  Offset _halfNode(int i, int half) {
    if (half < 0) return _node(i);
    final right = (_halves[i]![0] == 'x') == (half == 0) ? 1.0 : -1.0;
    return _node(i) + Offset(right, half == 0 ? -1 : 1) * (_u * .2);
  }

  Path _halfTile(int i, int half) {
    final r = _tile(i), x = _halves[i]![0] == 'x';
    return Path()..addPolygon([
      x ? r.topLeft : r.bottomLeft,
      x ? r.bottomRight : r.topRight,
      if (half == 0)
        x ? r.topRight : r.topLeft
      else
        x ? r.bottomLeft : r.bottomRight,
    ], true);
  }

  static const _tints = [
    WorldLoopPalette.water,
    WorldLoopPalette.energy,
    WorldLoopPalette.violet,
    WorldLoopPalette.miasma,
    WorldLoopPalette.fire,
  ];

  void _halfCage(List<(int, int)> cells, int index) {
    final tint = Paint()
      ..color = _tints[index % _tints.length].withValues(alpha: .3);
    for (final (x, half) in cells) {
      half < 0
          ? _c.drawRect(_tile(x), tint)
          : _c.drawPath(_halfTile(x, half), tint);
    }
  }

  /// Разметка свободной сетки: плитки, разрезы, области через край.
  void _freeSigns(SudokuRule mode) {
    if (mode == SudokuRule.index258) {
      for (var i = 0; i < g.size; i++) {
        if (i % g.w % 3 != 1) continue;
        _c.drawRect(
          _tile(i).deflate(_u * .05),
          Paint()..color = WorldLoopPalette.water.withValues(alpha: .28),
        );
      }
    }
    if (mode == SudokuRule.wideTiles) {
      for (final c in board.clues) {
        if (c.kind != 'twin') continue;
        final box = RRect.fromRectAndRadius(
          _tile(c.at).expandToInclude(_tile(c.n)).deflate(_u * .04),
          Radius.circular(_u * .14),
        );
        final on = picked == c.at || picked == c.n;
        _c
          ..drawRRect(
            box,
            Paint()
              ..color = Color.lerp(colors.cell, WorldLoopPalette.metal, .4)!,
          )
          ..drawRRect(
            box,
            Paint()
              ..color = badCells.contains(c.at)
                  ? colors.wrong
                  : on
                  ? colors.selected
                  : colors.boardLineStrong
              ..style = PaintingStyle.stroke
              ..strokeWidth = on ? 3 : 1.5,
          );
      }
    }
    if (mode == SudokuRule.overlaid) {
      for (final c in board.clues) {
        if (c.kind != 'twin') continue;
        _c.drawRect(
          _tile(c.n).deflate(_u * .05),
          Paint()..color = WorldLoopPalette.metal.withValues(alpha: .34),
        );
      }
    }
    if (mode == SudokuRule.toroidal ||
        mode == SudokuRule.shifted ||
        mode == SudokuRule.tenBoxes) {
      // Область, разорванная краем, узнаётся по одному цвету кусков.
      var k = 0;
      for (final cells in board.regionCells.values) {
        final own = cells.toSet(), queue = [own.first];
        final seen = {own.first};
        while (queue.isNotEmpty) {
          for (final z in g.neighbours(queue.removeLast())) {
            if (own.contains(z) && seen.add(z)) queue.add(z);
          }
        }
        if (seen.length == own.length) continue;
        final tint = _tints[k++ % _tints.length].withValues(
          alpha: dark ? .34 : .3,
        );
        for (final c in cells) {
          _c.drawRect(_tile(c).deflate(_u * .05), Paint()..color = tint);
        }
      }
    }
    for (final MapEntry(:key, :value) in _halves.entries) {
      final r = _tile(key), x = value[0] == 'x';
      _c.drawLine(
        x ? r.topLeft : r.topRight,
        x ? r.bottomRight : r.bottomLeft,
        Paint()
          ..color = Color.lerp(colors.boardLineStrong, colors.onCell, .55)!
          ..strokeWidth = math.max(1.6, _u * .05),
      );
    }
  }

  void _freeDigit(SudokuRule mode, int i, int v) {
    final fixed = mode.fixed(board, i);
    final ink = badCells.contains(i)
        ? colors.wrong
        : won
        ? colors.correct
        : fixed
        ? colors.onCell
        : colors.link;
    if (mode == SudokuRule.pips) {
      for (var k = 0; k < 9; k++) {
        if (pipFaces[v] >> k & 1 == 0) continue;
        _c.drawCircle(_pip(i, k), _u * .1, Paint()..color = ink);
      }
      return;
    }
    if (mode == SudokuRule.wideTiles) {
      for (final c in board.clues) {
        if (c.kind != 'twin' || c.at != i && c.n != i) continue;
        if (c.at == i) {
          _text('$v', (_node(c.at) + _node(c.n)) / 2, _u * .46, ink);
        }
        return;
      }
    }
    if (_halves.containsKey(i)) {
      _text('${sudokuFace(v)}', _halfNode(i, v > 10 ? 1 : 0), _u * .38, ink);
      return;
    }
    final name = mode.label(board, v);
    if (mode == SudokuRule.fractions) {
      // Столбиком: сбоку остаётся место для букв N и D.
      final part = name.split('/'), d = Offset(0, _u * .165);
      _text(part[0], _node(i) - d, _u * .31, ink);
      _text(part[1], _node(i) + d, _u * .31, ink);
      _c.drawLine(
        _node(i) - Offset(_u * .13, 0),
        _node(i) + Offset(_u * .13, 0),
        Paint()
          ..color = ink
          ..strokeWidth = math.max(1, _u * .035),
      );
      return;
    }
    _text(name, _node(i), _u * (name.length > 1 ? .38 : .46), ink);
  }

  Offset _pip(int i, int k) =>
      _node(i) + Offset(k % 3 - 1, k ~/ 3 - 1) * (_u * .25);

  bool _solid(String region) =>
      region != '.' &&
      !board.clues.any((c) => c.kind == 'eq' && board.regions[c.at] == region);

  void _line() {
    final tone = won
        ? colors.correct
        : (broken.isEmpty ? colors.link : colors.wrong);
    final width = _u * (rule.dots ? .11 : .17);
    final ink = Paint()
      ..color = tone
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (
      var rest = (cue?.edges ?? edges) & ~edges;
      rest != 0;
      rest &= rest - 1
    ) {
      final (a, b) = g.ends((rest & -rest).bitLength - 1);
      _c.drawLine(
        _node(a),
        _node(b),
        Paint()
          ..color = colors.hint.withValues(alpha: .55)
          ..strokeWidth = width * 2
          ..strokeCap = StrokeCap.round,
      );
    }
    final mask = g.masks(edges);
    // Огонь: два поворота в одной клетке видны как две дуги, а не как крест.
    final bends = rule == LoopRule.fireWalk;
    final arcs = bends
        ? LoopRule.fireWalk.traces(board, edges).firstOrNull
        : null;
    for (var rest = edges; rest != 0; rest &= rest - 1) {
      final (a, b) = g.ends((rest & -rest).bitLength - 1);
      final from = _node(a), to = _node(b);
      final bendA = bends && mask[a] == 15, bendB = bends && mask[b] == 15;
      _c.drawLine(
        bendA ? Offset.lerp(from, to, .28)! : from,
        bendB ? Offset.lerp(from, to, .72)! : to,
        ink,
      );
    }
    if (!bends) return;
    for (var i = 0; i < g.size; i++) {
      if (mask[i] != 15) continue;
      var pairs = const [(loopUp, loopRight), (loopDown, loopLeft)];
      if (arcs != null) {
        final at = arcs.order.indexOf(i);
        final came = loopOpposite(
          arcs.out[(at + arcs.length - 1) % arcs.length],
        );
        final went = arcs.out[at];
        pairs = [(came, went), (15 ^ came ^ went, 0)];
        final rest = 15 ^ came ^ went;
        final low = rest & -rest;
        pairs = [(came, went), (low, rest ^ low)];
      }
      for (final (p, q) in pairs) {
        final c = _node(i);
        Offset side(int s) => switch (s) {
          loopUp => Offset(0, -_u * .28),
          loopRight => Offset(_u * .28, 0),
          loopDown => Offset(0, _u * .28),
          _ => Offset(-_u * .28, 0),
        };
        final from = c + side(p), to = c + side(q);
        final mid = c + (side(p) + side(q)) * .3;
        _c.drawPath(
          Path()
            ..moveTo(from.dx, from.dy)
            ..quadraticBezierTo(mid.dx, mid.dy, to.dx, to.dy),
          ink,
        );
      }
    }
  }

  void _clue(LoopClue c, bool bad) {
    if (rule is SudokuRule) return _sudokuClue(c, bad);
    if (_ownClue(c, bad)) return;
    final ink = bad ? colors.wrong : colors.onCell;
    switch (c.kind) {
      case 'in' || 'out' || 'any':
        _stone(c.at, c.kind, bad);
        if (c.n >= 0) {
          _arrowNumber(
            _node(c.at),
            c.n,
            c.text,
            bad
                ? colors.wrong
                : c.kind == 'out'
                ? WorldLoopPalette.pearlLight
                : c.kind == 'in'
                ? WorldLoopPalette.pearlDark
                : colors.onCell,
          );
        }
      case 'yaj':
        _arrowNumber(_node(c.at), c.n, c.text, ink);
      case 'bal' || 'unb':
        _pearl(_node(c.at), c.kind == 'bal', .27, bad, c.n < 0 ? '' : '${c.n}');
      case 'ger':
        _disc(_node(c.at), '${c.n}', bad);
      case 'mw' || 'mb':
        _pearl(_node(c.at), c.kind == 'mw', .29, bad, '');
      case 'w' || 'b':
        _pearl(_node(c.at), c.kind == 'w', .27, bad, '');
      case 'mid':
        _pearl(_node(c.at), false, .12, bad, '');
      case 'kw' || 'kb':
        final (a, b) = g.ends(c.at);
        _pearl((_node(a) + _node(b)) / 2, c.kind == 'kw', .12, bad, '');
      case 'cnt' || 'shd' || 'run':
        _corner(c.at, '${c.n}', bad);
      case 'rail':
        _corner(c.at, c.text.replaceAll('.', ' '), bad);
      case 'eq':
        _corner(c.at, c.n < 0 ? '?' : '${c.n}', bad);
      case 'sym':
        final p = Offset((c.n % 100 / 2 + .5) * _u, (c.n ~/ 100 / 2 + .5) * _u);
        _pearl(p, true, .1, bad, '');
      case 'let':
        _disc(_node(c.at), c.text, bad);
      case 'chr':
        final p = _node(c.at);
        _c.drawCircle(p, _u * .27, Paint()..color = colors.cellAlt);
        _icon(loopSign(c.text), p, _u * .4, ink);
      case 'num':
        _disc(_node(c.at), '${c.n}', bad);
      case 'near':
        _text('${c.n}', _node(c.at), _u * .4, ink);
      case 'start':
        final p = _node(c.at);
        _c.drawCircle(p, _u * .3, Paint()..color = colors.cellAlt);
        _icon(Icons.local_shipping_rounded, p, _u * .42, colors.selected);
      case 'obj':
        final p = _node(c.at);
        final box = RRect.fromRectAndRadius(
          Rect.fromCenter(center: p, width: _u * .62, height: _u * .56),
          Radius.circular(_u * .08),
        );
        _c
          ..drawRRect(box, Paint()..color = _cargo(c.text))
          ..drawRRect(
            box,
            Paint()
              ..color = colors.onCell
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2,
          );
        _text('${c.text}${c.n}', p, _u * .3, colors.onCell);
      case 'dst':
        final p = _node(c.at);
        _c
          ..drawCircle(p, _u * .31, Paint()..color = _cargo(c.text))
          ..drawCircle(
            p,
            _u * .31,
            Paint()
              ..color = colors.onCell
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6,
          );
        _text(c.text, p, _u * .32, colors.onCell);
      case 'sl' || 'tn' || 'xpl':
        _text('${c.n}', _face(c.at), _u * .42, ink);
      case 'my' || 'xmy':
        final p = _face(c.at);
        for (final a in c.text.split('')) {
          final d = _way(a);
          _icon(
            _arrow(a),
            p + d * (_u * (c.text.length > 1 ? .25 : 0)),
            _u * (c.text.length > 1 ? .4 : .5),
            ink,
          );
        }
      case 'xln':
        _arrowNumber(_face(c.at), c.n, c.text, ink);
      case 'xpc':
        final (a, b) = g.ends(c.at);
        final p = (_node(a) + _node(b)) / 2;
        final box = Rect.fromCenter(center: p, width: _u * .3, height: _u * .3);
        _c
          ..drawRect(box, Paint()..color = colors.cellAlt)
          ..drawRect(
            box,
            Paint()
              ..color = ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2,
          );
        if (c.n >= 0) _text('${c.n}', p, _u * .23, ink);
      case 'fin' || 'fout' when rule == LoopRule.sheepWolf:
        _beast(_face(c.at), c.kind == 'fin', bad);
      case 'fin' || 'fout':
        _icon(
          c.kind == 'fin' ? Icons.home_rounded : Icons.park_rounded,
          _face(c.at),
          _u * .42,
          bad
              ? colors.wrong
              : (c.kind == 'fin' ? colors.reward : colors.correct),
        );
    }
  }

  /// Морда: овца в белых кудрях, волк серый с острыми ушами.
  void _beast(Offset p, bool sheep, bool bad) {
    Offset at(double x, double y) => p + Offset(x, y) * (_u * .34);
    const dark = WorldLoopPalette.pearlDark,
        light = WorldLoopPalette.pearlLight;
    final edge = Paint()
      ..color = bad ? colors.wrong : colors.onCell
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(bad ? 2 : 1.2, _u * .03)
      ..strokeJoin = StrokeJoin.round;
    void shape(Path path, Color fill) => _c
      ..drawPath(path, Paint()..color = fill)
      ..drawPath(path, edge);
    void dot(double x, double y, double r, Color fill) =>
        _c.drawCircle(at(x, y), _u * .34 * r, Paint()..color = fill);
    if (sheep) {
      var wool = Path();
      for (var i = 0; i < 9; i++) {
        final a = i * 2 * math.pi / 9;
        wool = Path.combine(
          PathOperation.union,
          wool,
          Path()..addOval(
            Rect.fromCircle(
              center: at(.62 * math.cos(a), .62 * math.sin(a) - .05),
              radius: _u * .34 * .38,
            ),
          ),
        );
      }
      wool = Path.combine(
        PathOperation.union,
        wool,
        Path()..addOval(Rect.fromCircle(center: at(0, 0), radius: _u * .24)),
      );
      shape(wool, light);
      _c.drawOval(
        Rect.fromCenter(center: at(0, .12), width: _u * .3, height: _u * .36),
        Paint()..color = dark,
      );
      dot(-.2, .02, .1, light);
      dot(.2, .02, .1, light);
      return;
    }
    shape(
      Path()..addPolygon([
        at(-.9, -1), at(-.35, -.6), at(.35, -.6), at(.9, -1), at(.85, .1), //
        at(.35, .55), at(0, 1), at(-.35, .55), at(-.85, .1),
      ], true),
      WorldLoopPalette.metal,
    );
    _c.drawPath(
      Path()..addPolygon([
        at(-.32, .4), at(.32, .4), at(0, .95), //
      ], true),
      Paint()..color = light,
    );
    dot(0, .78, .14, dark);
    dot(-.38, -.08, .13, dark);
    dot(.38, -.08, .13, dark);
  }

  /// Подсказки дорожек, областей и клеток.
  bool _ownClue(LoopClue c, bool bad) {
    final mode = rule;
    if (mode is LoopRule) return false;
    if (c.kind == 'giv') {
      if (mode == LogicRule.go) {
        _text(
          c.text,
          _node(c.at),
          _u * .36,
          bad
              ? colors.wrong
              : c.n == 1
              ? WorldLoopPalette.pearlLight
              : WorldLoopPalette.pearlDark,
        );
      }
      return true;
    }
    final at = c.at.clamp(0, g.size - 1);
    final ink = bad
        ? colors.wrong
        : _dark(at) && c.kind != 'cor'
        ? colors.cell
        : colors.onCell;
    final p = _node(at);
    switch (c.kind) {
      case 'tapa':
        final part = c.text.split('.');
        if (mode == LogicRule.tapaPossible && c.n == 2) {
          // Два числа из трёх: клетка с подложкой, как в подписи правила.
          _c.drawRRect(
            RRect.fromRectAndRadius(
              _tile(at).deflate(_u * .06),
              Radius.circular(_u * .1),
            ),
            Paint()
              ..color = Color.lerp(colors.cell, WorldLoopPalette.metal, .55)!,
          );
        }
        for (final (i, s) in part.indexed) {
          final d = switch (part.length) {
            1 => Offset.zero,
            2 => Offset(-.18 + .36 * i, -.14 + .28 * i),
            3 => const [
              Offset(0, -.22),
              Offset(-.21, .17),
              Offset(.21, .17),
            ][i],
            _ => const [
              Offset(0, -.26),
              Offset(-.26, 0),
              Offset(.26, 0),
              Offset(0, .26),
            ][i],
          };
          _text(s, p + d * _u, _u * (part.length == 1 ? .5 : .34), ink);
        }
      case 'lin':
        // Столбец читают сверху вниз, строку — слева направо.
        final part = c.text.split('.'), down = c.at < g.w;
        final gap = math.min(.32, .9 / part.length) * _u;
        for (final (i, s) in part.indexed) {
          final d = (i - part.length + 1) * gap + _u * .3;
          _text(
            s,
            p + (down ? Offset(0, d) : Offset(d, 0)),
            math.min(_u * .4, gap * (part.length == 1 ? 1.25 : 1.05)),
            ink,
          );
        }
      case 'cor':
        // Число стоит в узле сетки; у края оно придвинуто внутрь поля.
        final r = _u * .19;
        final o = Offset(
          (c.at % (g.w + 1) * _u).clamp(r, g.w * _u - r),
          (c.at ~/ (g.w + 1) * _u).clamp(r, g.h * _u - r),
        );
        _c
          ..drawCircle(o, r, Paint()..color = colors.cellAlt)
          ..drawCircle(
            o,
            r,
            Paint()
              ..color = ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = bad ? 2.4 : 1.2,
          );
        _text('${c.n}', o, _u * .27, ink);
      case 'num' when mode is LogicRule && mode.frame:
        _text('${c.n}', p, _u * .46, ink);
      case 'arr' when mode == LogicRule.arrowsTapa:
        // Чёрная стрелка — одна клетка, белая — три.
        final light = c.n == 3;
        _pearl(p, light, .36, bad, '');
        _icon(
          _arrow(c.text),
          p,
          _u * .5,
          light ? WorldLoopPalette.pearlDark : WorldLoopPalette.pearlLight,
        );
      case 'arr' when mode == LogicRule.squareChain:
        _c.drawCircle(p, _u * .4, Paint()..color = colors.cellAlt);
        for (final way in c.text.split('')) {
          final sign = bad ? colors.wrong : colors.onCell;
          _icon(_arrow(way), p + _way(way) * (_u * .2), _u * .3, sign);
        }
        if (c.text.isEmpty) _text('×', p, _u * .4, colors.onCell);
      case 'arr' when mode == LogicRule.nemo || mode == LogicRule.pointNumbers:
        _icon(_arrow(c.text), p + _way(c.text) * (_u * .35), _u * .26, ink);
      case 'ring':
        _c.drawCircle(p, _u * .29, Paint()..color = colors.cellAlt);
        _c.drawCircle(
          p,
          _u * .29,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = bad ? 3 : 1.8,
        );
        if (c.n >= 0) _text('${c.n}', p, _u * .34, ink);
      case 'end':
        _c.drawCircle(p, _u * .27, Paint()..color = ink);
      case 'body':
        _c.drawCircle(p, _u * .27, Paint()..color = colors.cell);
        _c.drawCircle(
          p,
          _u * .27,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = bad ? 3 : 2,
        );
      case 'curve':
        _sketch(c, ink);
      case 'way':
        final d = _way(c.text) * (_u * .33);
        _c.drawCircle(p, _u * .06, Paint()..color = ink);
        _text('${c.n}', p + d, _u * .27, ink);
      case 'round':
        final (at, size) = _inCellClue(c.at, .58);
        _c.drawCircle(at, size / 2, Paint()..color = colors.cellAlt);
        _c.drawCircle(
          at,
          size / 2,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
        if (c.n >= 0) _text('${c.n}', at, size * (.34 / .58), ink);
      case 'arrow':
        final (at, size) = _inCellClue(c.at, .5);
        _icon(_arrow(c.text), at, size, ink);
      case 'arr':
        for (final a in c.text.split('')) {
          final d = c.text.length > 1 ? _way(a) * (_u * .27) : Offset.zero;
          _icon(_arrow(a), p + d, _u * (c.text.length > 1 ? .44 : .66), ink);
        }
      case 'op':
        _corner(c.at, '${c.n}${c.text}', bad);
      case 'cnt':
        _corner(c.at, '${c.n}', bad, ink);
      case 'num' || 'size':
        if (mode.ink == WorldInk.line) {
          _disc(p, '${c.n}', bad); // Линия проходит под числом.
        } else {
          _text('${c.n}', p, _u * .44, ink);
        }
      case 'let':
        _text(c.text, p, _u * .42, ink);
      case 'edge':
        // Число за краем рисуется на самой кромке входной клетки.
        final at = _node(edgeCell(g, c)) + _way(c.text) * (_u * .33);
        final box = Rect.fromCenter(
          center: at,
          width: _u * .33,
          height: _u * .31,
        );
        _c.drawRRect(
          RRect.fromRectAndRadius(box, Radius.circular(_u * .07)),
          Paint()..color = bad ? colors.wrong : colors.onCell,
        );
        _text('${c.n}', at, _u * .28, bad ? colors.onCell : colors.cell);
      default:
        return false;
    }
    return true;
  }

  (Offset, double) _inCellClue(int cell, double diameter) {
    if (rule != RegionRule.sashiganeDeshon) {
      return (_node(cell), diameter * _u);
    }
    final sides = {
      for (final clue in board.clues)
        if (clue.kind == 'edge' && edgeCell(g, clue) == cell) clue.text,
    };
    final bounds = sashiganeClueBounds(sides, diameter);
    return (_tile(cell).topLeft + bounds.center * _u, bounds.width * _u);
  }

  /// Схема кривой без длин: повороты и стыки на сжатой сетке.
  void _sketch(LoopClue c, Color ink) {
    final lines = shapeSketch(c.text);
    if (lines.isEmpty) return;
    final points = [
      for (final (a, b) in lines) ...[a, b],
    ];
    final wide = points.map((p) => p.$1).reduce(math.max);
    final tall = points.map((p) => p.$2).reduce(math.max);
    // Знак — образец линии: своя подложка, чтобы линия игрока его не закрыла.
    _c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: _node(c.at), width: _u * .78, height: _u * .78),
        Radius.circular(_u * .12),
      ),
      Paint()..color = colors.cellAlt,
    );
    final unit = _u * .54 / math.max(1, math.max(wide, tall));
    final from = _node(c.at) - Offset(wide * unit / 2, tall * unit / 2);
    final paint = Paint()
      ..color = ink
      ..strokeWidth = math.max(2.4, _u * .07)
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in lines) {
      _c.drawLine(
        from + Offset(a.$1 * unit, a.$2 * unit),
        from + Offset(b.$1 * unit, b.$2 * unit),
        paint,
      );
    }
  }

  Color _cargo(String letter) => Color.lerp(
    colors.cell,
    [colors.link, colors.reward, colors.correct, colors.hint]['ABCD'.indexOf(
      letter,
    )],
    .4,
  )!;

  void _stone(int cell, String kind, bool bad) {
    if (kind == 'any') return;
    final rect = RRect.fromRectAndRadius(
      _tile(cell).deflate(_u * .07),
      Radius.circular(_u * .1),
    );
    _c
      ..drawRRect(
        rect,
        Paint()
          ..color = kind == 'in'
              ? WorldLoopPalette.pearlLight
              : WorldLoopPalette.pearlDark,
      )
      ..drawRRect(
        rect,
        Paint()
          ..color = bad ? colors.wrong : _rim
          ..style = PaintingStyle.stroke
          ..strokeWidth = bad ? 3 : 1.6,
      );
  }

  Color get _rim =>
      dark ? WorldLoopPalette.pearlRimOnDark : WorldLoopPalette.pearlRimOnLight;

  void _pearl(Offset p, bool light, double r, bool bad, String label) {
    _c
      ..drawCircle(
        p,
        _u * r,
        Paint()
          ..color = light
              ? WorldLoopPalette.pearlLight
              : WorldLoopPalette.pearlDark,
      )
      ..drawCircle(
        p,
        _u * r,
        Paint()
          ..color = bad ? colors.wrong : _rim
          ..style = PaintingStyle.stroke
          ..strokeWidth = bad ? 3 : 1.6,
      );
    if (label.isNotEmpty) {
      _text(
        label,
        p,
        _u * .32,
        light ? WorldLoopPalette.pearlDark : WorldLoopPalette.pearlLight,
      );
    }
  }

  void _disc(Offset p, String label, bool bad) {
    _c.drawCircle(p, _u * .25, Paint()..color = colors.cellAlt);
    _text(label, p, _u * .36, bad ? colors.wrong : colors.onCell);
  }

  /// Число области — в углу её первой клетки, чтобы линия его не закрыла.
  void _corner(int cell, String label, bool bad, [Color? ink]) {
    final r = _tile(cell);
    _text(
      label,
      r.topLeft + Offset(_u * (.12 + label.length * .07), _u * .2),
      _u * .27,
      ink ?? (bad ? colors.wrong : colors.onCell),
    );
  }

  Offset _way(String arrow) => switch (arrow) {
    'u' => const Offset(0, -1),
    'r' => const Offset(1, 0),
    'd' => const Offset(0, 1),
    'a' => const Offset(.85, -.85),
    'b' => const Offset(.85, .85),
    'c' => const Offset(-.85, .85),
    'e' => const Offset(-.85, -.85),
    _ => const Offset(-1, 0),
  };
  IconData _arrow(String arrow) => switch (arrow) {
    'u' => Icons.arrow_upward_rounded,
    'r' => Icons.arrow_forward_rounded,
    'd' => Icons.arrow_downward_rounded,
    'a' => Icons.north_east_rounded,
    'b' => Icons.south_east_rounded,
    'c' => Icons.south_west_rounded,
    'e' => Icons.north_west_rounded,
    _ => Icons.arrow_back_rounded,
  };

  void _arrowNumber(Offset p, int n, String arrow, Color ink) {
    final vertical = arrow == 'u' || arrow == 'd';
    final shift = vertical ? Offset(_u * .17, 0) : Offset(0, _u * .19);
    _text('$n', p - shift, _u * .36, ink);
    _icon(_arrow(arrow), p + shift, _u * .32, ink);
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
  bool shouldRepaint(_LoopPainter old) =>
      old.board != board ||
      !old.play.same(play) ||
      old.badCells != badCells ||
      old.picked != picked ||
      old.marks != marks ||
      old.broken != broken ||
      old.won != won ||
      old.cue != cue ||
      old.colors != colors ||
      old.dark != dark;
}
