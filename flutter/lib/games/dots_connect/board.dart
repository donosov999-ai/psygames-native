import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';

import 'model.dart';

/// Доска «Соедини точки»: сетка, точки пар и пути, которые человек ведёт пальцем.
///
/// 🔴 РАЗМЕР КЛЕТКИ СЧИТАЕТСЯ ОТ МЕСТА, КОТОРОЕ ДАЛ КАРКАС, а не от окна.
/// Каркас отдаёт высоту поля числом (`GameShell.field`), ширину даёт родитель.
/// Берём меньшее из двух — так доска не вылезает ни вверх под шапку, ни вниз
/// под ряд значков. В React-версии этот расчёт дважды был неверным, и это стоило
/// двух выпусков.
class DotsBoard extends StatefulWidget {
  static const freeFinishMaxCellSize = 64.0;

  const DotsBoard({
    super.key,
    required this.level,
    required this.game,
    required this.fieldHeight,
    this.onChanged,
    this.showLetterLabels = false,
  });

  final DotsLevel level;
  final DotsGame game;
  final double fieldHeight;
  final VoidCallback? onChanged;
  final bool showLetterLabels;

  @override
  State<DotsBoard> createState() => _DotsBoardState();
}

class _DotsBoardState extends State<DotsBoard> {
  /// Путь, который ведут прямо сейчас: пара и её клетки.
  String? _pairId;
  List<Cell> _draft = [];

  Cell? _cellAt(Offset p, double cell, Offset origin) {
    final col = ((p.dx - origin.dx) / cell).floor();
    final row = ((p.dy - origin.dy) / cell).floor();
    final c = Cell(row, col);
    return widget.level.inside(c) ? c : null;
  }

  void _start(Cell c) {
    final g = widget.game;
    // Палец опущен на точку пары или на её путь — ведём эту пару.
    for (final p in widget.level.pairs) {
      if (p.isEnd(c)) {
        setState(() {
          _pairId = p.id;
          _draft = [c];
        });
        return;
      }
    }
    final owner = g.owner[c];
    if (owner != null) {
      final path = List<Cell>.from(g.paths[owner] ?? const []);
      final i = path.indexOf(c);
      if (i >= 0) {
        setState(() {
          _pairId = owner;
          _draft = path.sublist(0, i + 1);
        });
      }
    }
  }

  void _extend(Cell c) {
    final id = _pairId;
    if (id == null || _draft.isEmpty) return;
    if (_draft.last == c) return;
    // Шаг назад по своему же пути — стираем хвост, как карандашом.
    if (_draft.length >= 2 && _draft[_draft.length - 2] == c) {
      setState(() => _draft = _draft.sublist(0, _draft.length - 1));
      return;
    }
    final pair = widget.level.pairs.firstWhere((pair) => pair.id == id);
    if (!pair.hasFreeFinish && _draft.length > 1 && pair.isEnd(_draft.last)) {
      return;
    }
    if (_draft.contains(c)) return;
    if (!widget.game.canExtend(id, _draft.last, c)) return;
    setState(() => _draft = [..._draft, c]);
  }

  void _finish() {
    final id = _pairId;
    if (id == null) return;
    final game = widget.game;
    if (!game.drawPath(id, _draft)) game.clearPath(id);
    _cancel();
    widget.onChanged?.call();
  }

  void _cancel() => setState(() {
    _pairId = null;
    _draft = [];
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final level = widget.level;
        var firstColumn = 0;
        var firstRow = 0;
        var columns = level.size;
        var rows = level.size;
        final freeFinish = level.pairs.first.hasFreeFinish;
        if (freeFinish) {
          final available = [
            for (var row = 0; row < level.size; row++)
              for (var col = 0; col < level.size; col++)
                if (!level.walls.contains(Cell(row, col))) Cell(row, col),
          ];
          firstColumn = available.map((cell) => cell.col).reduce(math.min);
          firstRow = available.map((cell) => cell.row).reduce(math.min);
          columns =
              available.map((cell) => cell.col).reduce(math.max) -
              firstColumn +
              1;
          rows =
              available.map((cell) => cell.row).reduce(math.max) - firstRow + 1;
        }
        final fittedCell = math.max(
          0.0,
          math.min((c.maxWidth - 8) / columns, (widget.fieldHeight - 8) / rows),
        );
        final cell = freeFinish
            ? math.min(fittedCell, DotsBoard.freeFinishMaxCellSize)
            : fittedCell;
        if (cell == 0) return const SizedBox.shrink();
        final origin = Offset(
          (c.maxWidth - cell * columns) / 2 - firstColumn * cell,
          (widget.fieldHeight - cell * rows) / 2 - firstRow * cell,
        );
        final painted = CustomPaint(
          size: Size(c.maxWidth, widget.fieldHeight),
          painter: _DotsPainter(
            level: widget.level,
            game: widget.game,
            draftPair: _pairId,
            draft: _draft,
            cell: cell,
            origin: origin,
            colors: GamePlaySurface.boardOf(context),
            drawSymbols: !widget.showLetterLabels,
          ),
        );
        final board = widget.showLetterLabels
            ? Stack(
                children: [
                  painted,
                  for (final pair in level.pairs)
                    for (final end in pair.ends)
                      Positioned(
                        left: origin.dx + end.col * cell,
                        top: origin.dy + end.row * cell,
                        width: cell,
                        height: cell,
                        child: IgnorePointer(
                          child: Center(
                            child: Text(
                              pair.symbol,
                              style: TextStyle(
                                fontSize: cell * .32,
                                fontWeight: FontWeight.w800,
                                color: GamePlaySurface.boardOf(context)
                                    .onStrong,
                              ),
                            ),
                          ),
                        ),
                      ),
                ],
              )
            : painted;
        if (widget.onChanged == null) return board;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (d) {
            final cc = _cellAt(d.localPosition, cell, origin);
            if (cc != null) _start(cc);
          },
          onPanUpdate: (d) {
            final cc = _cellAt(d.localPosition, cell, origin);
            if (cc != null) _extend(cc);
          },
          onPanEnd: (_) => _finish(),
          onPanCancel: _cancel,
          child: board,
        );
      },
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter({
    required this.level,
    required this.game,
    required this.draftPair,
    required this.draft,
    required this.cell,
    required this.origin,
    required this.colors,
    required this.drawSymbols,
  });

  final DotsLevel level;
  final DotsGame game;
  final String? draftPair;
  final List<Cell> draft;
  final double cell;
  final Offset origin;
  final GameColors colors;
  final bool drawSymbols;

  Offset _center(Cell c) =>
      origin + Offset(c.col * cell + cell / 2, c.row * cell + cell / 2);

  Color _color(String hex) =>
      Color(int.parse(hex.substring(1), radix: 16) | 0xFF000000);

  @override
  void paint(Canvas canvas, Size size) {
    final ink = {for (final pair in level.pairs) pair.id: _color(pair.color)};
    final pigments = {
      for (final entry in ink.entries)
        entry.key: HSLColor.fromColor(entry.value),
    };
    // Keep the same hue in the tile and stroke. Using the board surface as
    // the tint base washed out visited cells in light mode and hid them in dark.
    final fills = {
      for (final entry in pigments.entries)
        entry.key: entry.value
            .withSaturation(entry.value.saturation.clamp(.58, .80))
            .withLightness(.57)
            .toColor(),
    };
    final strokes = {
      for (final entry in pigments.entries)
        entry.key: entry.value
            .withLightness(math.min(entry.value.lightness, .33))
            .toColor(),
    };
    final occupied = {
      for (final entry in game.owner.entries)
        if (entry.value != draftPair) entry.key: entry.value,
      if (draftPair != null)
        for (final c in draft) c: draftPair!,
    };
    final radius = Radius.circular(cell * .14);
    for (var r = 0; r < level.size; r++) {
      for (var col = 0; col < level.size; col++) {
        final c = Cell(r, col);
        final blocked = level.walls.contains(c);
        if (blocked && level.pairs.first.hasFreeFinish) continue;
        final rect = Rect.fromCenter(
          center: _center(c),
          width: cell * .93,
          height: cell * .93,
        );
        final tile = RRect.fromRectAndRadius(rect, radius);
        final fill = fills[occupied[c]];
        final gate = ink[level.gates[c]];
        canvas.drawRRect(
          tile,
          Paint()
            ..color = blocked
                ? Color.lerp(colors.cell, colors.onCell, .19)!
                : fill ??
                      (gate == null
                          ? colors.cell
                          : Color.lerp(colors.cell, gate, .27)!),
        );
        canvas.drawRRect(
          tile,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = colors.boardLine,
        );
        if (blocked) {
          final center = _center(c);
          final slash = Offset(cell * .16, -cell * .16);
          canvas.drawLine(
            center - slash,
            center + slash,
            Paint()
              ..color = colors.onCell
              ..strokeWidth = 1.5,
          );
        }
      }
    }

    void drawPath(List<Cell> cells, Color color, {double alpha = 1}) {
      if (cells.length < 2) return;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.31
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: alpha);
      final path = Path()
        ..moveTo(_center(cells.first).dx, _center(cells.first).dy);
      for (final c in cells.skip(1)) {
        path.lineTo(_center(c).dx, _center(c).dy);
      }
      canvas.drawPath(path, paint);
    }

    for (final e in game.paths.entries) {
      if (e.key != draftPair) drawPath(e.value, strokes[e.key]!);
    }
    if (draftPair != null && draft.isNotEmpty) {
      final color = strokes[draftPair]!;
      final center = _center(draft.last);
      canvas.drawCircle(
        center,
        cell * .42,
        Paint()..color = color.withValues(alpha: .23),
      );
      drawPath(draft, color);
    }

    for (final p in level.pairs) {
      for (final end in p.ends) {
        final o = _center(end);
        final marker = occupied[end] == p.id ? strokes[p.id]! : ink[p.id]!;
        canvas.drawCircle(o, cell * 0.3, Paint()..color = marker);
        final contrast =
            ThemeData.estimateBrightnessForColor(marker) == Brightness.dark
            ? Colors.white
            : Colors.black;
        if (drawSymbols) _drawMarker(canvas, o, p.symbol, contrast);
      }
    }
  }

  // The symbols distinguish colours even when the system font has no glyph.
  void _drawMarker(Canvas canvas, Offset o, String symbol, Color contrast) {
    final r = cell * .115;
    final paint = Paint()..color = contrast;
    void polygon(int count, {double inner = 1, double angle = -math.pi / 2}) {
      final path = Path();
      for (var i = 0; i < count; i++) {
        final a = angle + i * 2 * math.pi / count;
        final d = r * (i.isEven ? 1 : inner);
        final at = o + Offset(math.cos(a), math.sin(a)) * d;
        if (i == 0) {
          path.moveTo(at.dx, at.dy);
        } else {
          path.lineTo(at.dx, at.dy);
        }
      }
      canvas.drawPath(path..close(), paint);
    }

    final square = Rect.fromCenter(
      center: o,
      width: r * 1.55,
      height: r * 1.55,
    );
    switch (symbol) {
      case '■':
        canvas.drawRect(square, paint);
      case '▣':
        canvas.drawRect(
          square,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * .21,
        );
        canvas.drawRect(
          square.deflate(r * .38),
          paint..style = PaintingStyle.fill,
        );
      case '◆':
        polygon(4);
      case '❖':
        polygon(8, inner: .86);
      case '▲':
        polygon(3);
      case '▼':
        polygon(3, angle: math.pi / 2);
      case '⬟':
        polygon(5);
      case '⬢':
        polygon(6);
      case '★':
        polygon(10, inner: .47);
      case '✦':
        polygon(8, inner: .32);
      case '✚' || '✖':
        canvas.save();
        canvas.translate(o.dx, o.dy);
        if (symbol == '✖') canvas.rotate(math.pi / 4);
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: r * 1.76,
            height: r * .48,
          ),
          paint,
        );
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: r * .48,
            height: r * 1.76,
          ),
          paint,
        );
        canvas.restore();
      case '◉':
        canvas.drawCircle(
          o,
          r * .82,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * .2,
        );
        canvas.drawCircle(o, r * .41, paint..style = PaintingStyle.fill);
      default:
        canvas.drawCircle(o, r * .72, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DotsPainter old) => true;
}
