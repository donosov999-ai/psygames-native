/// КАДР ДВИЖКА ТЭТХЭМА: разбор потока примитивов и рисование на Flutter.
///
/// Формат задан в `psy_play.c` (мост) и повторён здесь строка в строку с веб-разбором
/// (`tatham-bridge/play.ts`). Менять только парой — иначе один рисует то, чего другой
/// не понимает.
///
///   R x y ш в цвет                  — заливка прямоугольника
///   L x1 y1 x2 y2 цвет              — линия (толщину задаёт последняя N)
///   W тлщ×100 x1 y1 x2 y2 цвет      — толстая линия
///   C cx cy r заливка контур        — круг
///   P заливка контур n x1 y1 …      — многоугольник
///   T x y размер выравнивание цвет … — текст
///   N ширина×100                     — толщина линий дальше
///   K x y ш в / U                    — обрезка и снятие обрезки
///   D 0|1                            — пунктир (на нашем рисовании не сказывается)
///
/// 🔴 НЕЗНАКОМЫЙ ПРИМИТИВ НЕ ГЛОТАЕТСЯ МОЛЧА. Веб-разбор на `default` делает `break`:
/// если автор добавит примитив, он просто исчезнет с экрана, и заметит это игрок, а не
/// проба. Здесь незнакомое складывается в `unknown`, и гейт требует, чтобы там был ноль
/// на всех сорока двух играх.
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter/material.dart';
import '../../shell/board_tile_style.dart';
import '../../shell/game_colors.dart' show StonePuzzlePalette, WarehousePuzzlePalette;
import 'sprite_atlas.dart';

part 'sprite_stamps.dart';
part 'slide_art.dart';
part 'sokoban_art.dart';

sealed class PuzzleOp {
  const PuzzleOp();
}


/// Цвет палитры движка по индексу (`TathamEngine.colours`, RGB 0–255); нет такого — `null`.
/// Один перевод на всё: доска ([PuzzlePainter]) и клавиши «Нежити» (`undead_glyph.dart`).
Color? engineColour(List<List<int>> palette, int i) {
  if (i < 0 || i >= palette.length || palette[i].length < 3) return null;
  final c = palette[i];
  return Color.fromARGB(255, c[0], c[1], c[2]);
}

class OpRect extends PuzzleOp {
  const OpRect(this.x, this.y, this.w, this.h, this.colour);
  final int x, y, w, h, colour;
}

class OpLine extends PuzzleOp {
  const OpLine(this.x1, this.y1, this.x2, this.y2, this.colour, this.width);
  final int x1, y1, x2, y2, colour;
  final double? width;
}

class OpCircle extends PuzzleOp {
  const OpCircle(this.cx, this.cy, this.r, this.fill, this.outline);
  final int cx, cy, r, fill, outline;
}

class OpPoly extends PuzzleOp {
  const OpPoly(this.fill, this.outline, this.points);
  final int fill, outline;
  final List<int> points;
}

class OpText extends PuzzleOp {
  const OpText(this.x, this.y, this.size, this.align, this.colour, this.text);
  final int x, y, size, align, colour;
  final String text;
}

class OpClip extends PuzzleOp {
  const OpClip(this.x, this.y, this.w, this.h);
  final int x, y, w, h;
}

class OpUnclip extends PuzzleOp {
  const OpUnclip();
}

/// Разобранный кадр: примитивы и список непонятого (в норме пуст).
class PuzzleFrame {
  const PuzzleFrame(this.ops, this.unknown);

  final List<PuzzleOp> ops;

  /// Строки, которых разбор не знает. Гейт требует пустоты: незнакомый примитив —
  /// это дыра в рисунке, которую иначе заметит только игрок.
  final List<String> unknown;

  static PuzzleFrame parse(List<String> lines) {
    final ops = <PuzzleOp>[];
    final unknown = <String>[];
    double? width;

    for (final line in lines) {
      if (line.isEmpty) continue;
      final p = line.split(' ');
      int n(int k) => int.tryParse(p[k]) ?? 0;
      switch (p[0]) {
        case 'R':
          ops.add(OpRect(n(1), n(2), n(3), n(4), n(5)));
        case 'L':
          ops.add(OpLine(n(1), n(2), n(3), n(4), n(5), width));
        case 'W':
          ops.add(OpLine(n(2), n(3), n(4), n(5), n(6), n(1) / 100));
        case 'C':
          ops.add(OpCircle(n(1), n(2), n(3), n(4), n(5)));
        case 'P':
          ops.add(OpPoly(n(1), n(2), [for (var i = 4; i < p.length; i++) n(i)]));
        case 'T':
          ops.add(OpText(n(1), n(2), n(3), n(4), n(5), p.skip(6).join(' ')));
        case 'N':
          width = n(1) / 100;
        case 'K':
          ops.add(OpClip(n(1), n(2), n(3), n(4)));
        case 'U':
          ops.add(const OpUnclip());
        case 'D':
          break;   // пунктир: на нашем рисовании не сказывается
        default:
          unknown.add(line);
      }
    }
    return PuzzleFrame(ops, unknown);
  }
}

/// Рисование кадра. Поле движка в ЕГО координатах, поэтому холст масштабируется целиком:
/// так рисунок не зависит от размера телефона, а клик пересчитывается обратно тем же
/// множителем (`PuzzleView.toEngine`).
enum NumberedTileMode { twiddle, fifteen }

class PuzzlePainter extends CustomPainter {
  PuzzlePainter({
    required this.frame,
    required this.palette,
    required this.engineSize,
    required this.background,
    this.fontFamily,
    this.surfaceColours = const {},
    this.viewport,
    this.compactRowClues = false,
    this.numberedTileMode,
    this.numberedTiles,
    this.sprites = const {},
    this.spriteStamps = const {},
    this.slideArt,
    this.sokobanArt,
    this.sokobanPortrait = false,
  });

  final PuzzleFrame frame;
  final List<List<int>> palette;
  final ({int w, int h}) engineSize;
  final Color background;
  final String? fontFamily;
  final Map<int, Color> surfaceColours;
  final Rect? viewport;
  final bool compactRowClues;
  final NumberedTileMode? numberedTileMode;
  final BoardTileStyle? numberedTiles;
  final Map<PuzzlePiece, ui.Image> sprites;
  final Map<int, PuzzleSpriteStamp> spriteStamps;
  final SlideArt? slideArt;
  final SokobanArt? sokobanArt;
  final bool sokobanPortrait;

  Color _colour(int i) => surfaceColours[i] ?? engineColour(palette, i) ?? background;

  @override
  void paint(Canvas canvas, Size size) {
    if (engineSize.w <= 0 || engineSize.h <= 0) return;
    final view = PuzzleViewport.fit(size, engineSize, viewport);

    canvas.save();
    canvas.translate(view.origin.dx, view.origin.dy);
    canvas.scale(view.scale);

    if (slideArt case final art?) {
      art.paint(canvas, sprites[PuzzlePiece.slideWood]);
      canvas.restore();
      return;
    }
    final stone = sprites[PuzzlePiece.sokobanStone];
    if (sokobanArt case final art?) {
      art.paint(canvas, stone, portrait: sokobanPortrait);
      canvas.restore();
      return;
    }
    var clips = 0;
    var bevels = 0;
    var cursor = false;
    final tiles = numberedTiles;
    final twiddle = numberedTileMode == NumberedTileMode.twiddle;

    Paint tilePaint(BoardTileStyle style, {bool edge = false}) => Paint()
      ..color = edge ? style.edge(selected: cursor).color : style.fill(selected: cursor)
      ..style = edge ? PaintingStyle.stroke : PaintingStyle.fill
      ..strokeWidth = (edge ? style.edge(selected: cursor).width : 1) / view.scale;

    for (var i = 0; i < frame.ops.length; i++) {
      final stamp = spriteStamps[i];
      final sprite = stamp == null ? null : sprites[stamp.piece];
      if (stamp != null && sprite != null) {
        paintPuzzlePiece(canvas, sprite, stamp.box);
        if (stamp.error) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(stamp.box.deflate(1), const Radius.circular(3)),
            Paint()
              ..color = _colour(6)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5,
          );
        }
        i += stamp.ops - 1;
        continue;
      }
      final op = frame.ops[i];
      switch (op) {
        case OpRect(:final x, :final y, :final w, :final h, :final colour):
          final rect = Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble());
          if (tiles != null && bevels > 0) {
            final shape = RRect.fromRectAndRadius(rect, Radius.circular(BoardTileStyle.radius / view.scale));
            canvas.drawRRect(shape, tilePaint(tiles));
            canvas.drawRRect(shape, tilePaint(tiles, edge: true));
            bevels = 0;
            cursor = false;
          } else {
            final boardMat = tiles != null && colour == 0 &&
                x == 0 && y == 0 && w == engineSize.w && h == engineSize.h;
            if (!boardMat) canvas.drawRect(rect, Paint()..color = _colour(colour));
          }
        case OpLine(:final x1, :final y1, :final x2, :final y2, :final colour, :final width):
          canvas.drawLine(
            Offset(x1.toDouble(), y1.toDouble()),
            Offset(x2.toDouble(), y2.toDouble()),
            Paint()
              ..color = _colour(colour)
              ..strokeWidth = width ?? 1
              ..strokeCap = StrokeCap.round,
          );
        case OpCircle(:final cx, :final cy, :final r, :final fill, :final outline):
          final centre = Offset(cx.toDouble(), cy.toDouble());
          if (fill >= 0) {
            canvas.drawCircle(centre, r.toDouble(), Paint()..color = _colour(fill));
          }
          canvas.drawCircle(
            centre,
            r.toDouble(),
            Paint()
              ..color = _colour(outline)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
        case OpPoly(:final fill, :final outline, :final points):
          if (points.length < 4) break;
          // Tatham emits bevel triangles immediately before each tile face.
          // Replace that decoration only; cursor, rotation and hit coordinates
          // are still emitted by the original engine.
          if (tiles != null &&
              (fill == 2 || fill == (twiddle ? 4 : 3)) &&
              (points.length == 6 || points.length == 10)) {
            if (points.length == 6) {
              bevels++;
              cursor = cursor || (twiddle && (outline == 6 || outline == 7));
            }
            break;
          }
          final path = Path()..moveTo(points[0].toDouble(), points[1].toDouble());
          for (var i = 2; i + 1 < points.length; i += 2) {
            path.lineTo(points[i].toDouble(), points[i + 1].toDouble());
          }
          path.close();
          if (tiles != null && bevels > 0 && points.length == 8) {
            canvas.drawPath(path, tilePaint(tiles));
            canvas.drawPath(path, tilePaint(tiles, edge: true));
            bevels = 0;
            cursor = false;
            break;
          }
          if (fill >= 0) canvas.drawPath(path, Paint()..color = _colour(fill));
          canvas.drawPath(
            path,
            Paint()
              ..color = _colour(outline)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
        case OpText(:final x, :final y, :final size, :final align, :final colour, :final text):
          _text(canvas, x, y, size, align, colour, text);
        case OpClip(:final x, :final y, :final w, :final h):
          canvas.save();
          clips++;
          canvas.clipRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()));
        case OpUnclip():
          if (clips > 0) {
            canvas.restore();
            clips--;
          }
      }
    }
    while (clips-- > 0) {
      canvas.restore();
    }
    canvas.restore();
  }

  /// Выравнивание автора: 0x001 — по центру, 0x002 — вправо, 0x100 — по вертикали в центр.
  void _text(Canvas canvas, int x, int y, int size, int align, int colour, String text) {
    final tp = TextPainter(
      text: TextSpan(
        text: _canvasLabel(text, align, compactRowClues),
        style: TextStyle(
          color: numberedTiles?.colors.onCell ?? _colour(colour),
          fontWeight: numberedTiles == null ? null : FontWeight.w700,
          fontSize: size.toDouble(),
          height: 1,
          fontFamily: fontFamily,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    var dx = x.toDouble();
    if (align & 0x001 != 0) dx -= tp.width / 2;
    if (align & 0x002 != 0) dx -= tp.width;
    // По вертикали автор задаёт БАЗОВУЮ линию, а с 0x100 — середину буквы.
    final dy = align & 0x100 != 0 ? y - tp.height / 2 : y - tp.height * 0.8;
    tp.paint(canvas, Offset(dx, dy));
    tp.dispose();
  }

  @override
  bool shouldRepaint(covariant PuzzlePainter old) =>
      old.frame != frame || old.palette != palette || old.engineSize != engineSize ||
      old.fontFamily != fontFamily || old.background != background || old.viewport != viewport ||
      old.compactRowClues != compactRowClues ||
      old.numberedTileMode != numberedTileMode ||
      old.numberedTiles?.colors != numberedTiles?.colors ||
      old.slideArt != slideArt || old.sokobanArt != sokobanArt ||
      old.sokobanPortrait != sokobanPortrait ||
      old.sprites != sprites || old.spriteStamps != spriteStamps ||
      !mapEquals(old.surfaceColours, surfaceColours);
}

/// Tatham coordinates stay identical. Painting and hit testing share this
/// transform, including a viewport with a nonzero origin.
class PuzzleViewport {
  const PuzzleViewport(this.scale, this.origin, this.visibleSize);
  final double scale;
  final Offset origin;
  final Size visibleSize;

  static PuzzleViewport fit(Size box, ({int w, int h}) engine, [Rect? crop]) {
    final bounds = crop ?? Rect.fromLTWH(0, 0, engine.w.toDouble(), engine.h.toDouble());
    if (bounds.isEmpty || box.isEmpty) return const PuzzleViewport(0, Offset.zero, Size.zero);
    final scaleX = box.width / bounds.width;
    final scaleY = box.height / bounds.height;
    final scale = scaleX < scaleY ? scaleX : scaleY;
    final visibleSize = bounds.size * scale;
    final offset = Offset(box.width - visibleSize.width, box.height - visibleSize.height);
    return PuzzleViewport(scale, offset / 2 - bounds.topLeft * scale, visibleSize);
  }
}

/// Stable trim derived once from the initial frame. Plain background rectangles
/// do not contribute. Outside clues, total counters and their glyphs do.
final _rowClueGap = RegExp(r' {2,}');

String _canvasLabel(String text, int align, bool compactRowClues) =>
    compactRowClues && (align & 2) != 0 ? text.replaceAll(_rowClueGap, ' ') : text;

Rect? puzzleInkBounds(
  PuzzleFrame frame,
  ({int w, int h}) engine, {
  bool compactRowClues = false,
  String? fontFamily,
  double padding = 4,
}) {
  Rect? ink;
  void add(Rect rect) => ink = ink?.expandToInclude(rect) ?? rect;
  for (final op in frame.ops) {
    switch (op) {
      case OpRect(:final x, :final y, :final w, :final h, :final colour) when colour != 0:
        add(Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()));
      case OpLine(:final x1, :final y1, :final x2, :final y2, :final width):
        add(Rect.fromPoints(Offset(x1.toDouble(), y1.toDouble()), Offset(x2.toDouble(), y2.toDouble()))
            .inflate((width ?? 1) / 2));
      case OpCircle(:final cx, :final cy, :final r):
        add(Rect.fromCircle(center: Offset(cx.toDouble(), cy.toDouble()), radius: r.toDouble()));
      case OpPoly(:final points):
        for (var i = 0; i + 1 < points.length; i += 2) {
          add(Rect.fromLTWH(points[i].toDouble(), points[i + 1].toDouble(), 1, 1));
        }
      case OpText(:final x, :final y, :final size, :final align, :final text)
          when text.isNotEmpty && x >= 0 && y >= 0:
        if (compactRowClues) {
          // Nonogram clues are fixed. Use the exact font and spacing that the
          // painter uses, without reserving width for digits that won't change.
          final painter = TextPainter(
            text: TextSpan(
              text: _canvasLabel(text, align, true),
              style: TextStyle(fontSize: size.toDouble(), height: 1, fontFamily: fontFamily),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          final dx = (align & 1) != 0 ? painter.width / 2 : (align & 2) != 0 ? painter.width : 0.0;
          final dy = (align & 0x100) != 0 ? painter.height * .5 : painter.height * .8;
          add(Rect.fromLTWH(x - dx, y - dy, painter.width, painter.height));
          painter.dispose();
          continue;
        }
        // Allow room for a later two-digit replacement (e.g. Undead totals).
        final width = (text.length == 1 ? 2 : text.length) * size * .69;
        final dx = (align & 1) != 0 ? width / 2 : (align & 2) != 0 ? width : 0.0;
        final dy = (align & 0x100) != 0 ? size * .5 : size * .8;
        add(Rect.fromLTWH(x - dx, y - dy, width, size.toDouble()));
      default:
        break;
    }
  }
  if (ink == null) return null;
  final crop = ink!.inflate(padding).intersect(
    Rect.fromLTWH(0, 0, engine.w.toDouble(), engine.h.toDouble()),
  );
  return crop.isEmpty ? null : crop;
}

/// Перевод точки экрана в координаты движка — тем же множителем, каким рисовали.
({int x, int y}) toEngine(Offset at, Size widget, ({int w, int h}) engine, {Rect? viewport}) {
  final view = PuzzleViewport.fit(widget, engine, viewport);
  if (view.scale <= 0) return (x: 0, y: 0);
  final point = (at - view.origin) / view.scale;
  return (x: point.dx.round(), y: point.dy.round());
}

/// Кадр как картинка — для проб: нарисовать и посмотреть, что вышло не пусто.
Future<ui.Image> renderFrame(PuzzlePainter painter, Size size) {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), size);
  return recorder.endRecording().toImage(size.width.round(), size.height.round());
}
