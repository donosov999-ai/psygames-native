import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import '../../shell/game_colors.dart';

import 'model.dart';

part 'illustration.dart';
part 'stencil.dart';

/// Доска «Одной линии»: граф, по рёбрам которого ведут пальцем.
///
/// Трафарет вписывается в доступное место вертикально. Координаты вершин
/// и управляющих точек кривых хранятся в долях от 0 до 1.
class OneLineBoard extends StatefulWidget {
  const OneLineBoard({
    super.key,
    required this.level,
    required this.game,
    required this.fieldHeight,
    required this.onChanged,
  });

  final OneLineLevel level;
  final OneLineGame game;
  final double fieldHeight;
  final VoidCallback onChanged;

  static Rect playArea(Size available) {
    const aspectRatio = 4 / 5;
    final width = math.max(
      1.0,
      math.min(available.width - 28, (available.height - 28) * aspectRatio),
    );
    return Rect.fromCenter(
      center: available.center(Offset.zero),
      width: width,
      height: width / aspectRatio,
    );
  }

  @override
  State<OneLineBoard> createState() => _OneLineBoardState();
}

class _OneLineBoardState extends State<OneLineBoard> {
  Offset _origin = Offset.zero;
  Size _field = Size.zero;
  Offset? _finger;
  int? _activePointer;

  Offset _point(double x, double y) =>
      _origin + Offset(x * _field.width, y * _field.height);
  Offset _pos(Vertex v) => _point(v.x, v.y);

  double get _dot => (_field.shortestSide * .042).clamp(4.5, 10.0);

  Vertex? _vertexAt(Offset p, {bool tracing = false}) {
    Vertex? nearest;
    var limit = tracing ? _dot * 1.6 : _field.shortestSide * .08 + 12;
    for (final v in widget.level.vertices) {
      final distance = (_pos(v) - p).distance;
      if (distance > limit) continue;
      limit = distance;
      nearest = v;
    }
    return nearest;
  }

  /// Палец пришёл в вершину: если из текущей в неё есть свободное ребро — идём.
  void _touch(Vertex v) {
    final g = widget.game;
    if (g.current == null) {
      setState(() => g.startAt(v.id));
      widget.onChanged();
      return;
    }
    if (g.current == v.id) return;
    for (final e in widget.level.edges) {
      final joins =
          (e.a == g.current && e.b == v.id) ||
          (e.b == g.current && e.a == v.id);
      if (!joins) continue;
      if (g.walk(e.id)) {
        setState(() {});
        widget.onChanged();
        return;
      }
    }
  }

  void _startTrace(PointerDownEvent event) {
    if (_activePointer != null) return;
    _activePointer = event.pointer;
    final vertex = _vertexAt(event.localPosition);
    if (vertex != null) _touch(vertex);
  }

  void _dragAt(PointerMoveEvent event) {
    if (_activePointer != event.pointer) return;
    final position = event.localPosition;
    final vertex = _vertexAt(position, tracing: true);
    if (vertex != null) _touch(vertex);
    setState(() => _finger = position);
  }

  void _endDrag(PointerEvent event) {
    if (_activePointer != event.pointer) return;
    _activePointer = null;
    if (_finger != null) setState(() => _finger = null);
  }

  @override
  void didUpdateWidget(covariant OneLineBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.game != widget.game) {
      _activePointer = null;
      _finger = null;
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final area = OneLineBoard.playArea(Size(c.maxWidth, widget.fieldHeight));
      _field = area.size;
      _origin = area.topLeft;
      return Listener(
        onPointerDown: _startTrace,
        onPointerMove: _dragAt,
        onPointerUp: _endDrag,
        onPointerCancel: _endDrag,
        child: CustomPaint(
          size: Size(c.maxWidth, widget.fieldHeight),
          painter: _OneLinePainter(
            level: widget.level,
            game: widget.game,
            point: _point,
            scheme: Theme.of(context).colorScheme,
            finger: _finger,
            dot: _dot,
          ),
        ),
      );
    },
  );
}

class _OneLinePainter extends CustomPainter {
  _OneLinePainter({
    required this.level,
    required this.game,
    required this.point,
    required this.scheme,
    required this.dot,
    required this.finger,
  });

  final OneLineLevel level;
  final OneLineGame game;
  final Offset Function(double, double) point;
  Offset pos(Vertex vertex) => point(vertex.x, vertex.y);

  void _drawTo(Path path, Offset end, Edge? edge) {
    final control = edge?.control;
    if (control == null) {
      path.lineTo(end.dx, end.dy);
      return;
    }
    final bend = point(control.x, control.y);
    path.quadraticBezierTo(bend.dx, bend.dy, end.dx, end.dy);
  }

  Path _outline(List<int> corners) {
    final ids = [for (final corner in corners) 'v$corner'];
    final first = pos(level.vertexById(ids.first));
    final path = Path()..moveTo(first.dx, first.dy);
    for (var i = 0; i < ids.length; i++) {
      final a = ids[i];
      final b = ids[(i + 1) % ids.length];
      final edge = level.edges
          .where(
            (edge) =>
                (edge.a == a && edge.b == b) || (edge.a == b && edge.b == a),
          )
          .firstOrNull;
      _drawTo(path, pos(level.vertexById(b)), edge);
    }
    return path..close();
  }

  final ColorScheme scheme;
  final double dot;
  final Offset? finger;

  Path _channel(
    Edge edge, {
    Offset offset = Offset.zero,
    bool reverse = false,
  }) {
    final from = pos(level.vertexById(reverse ? edge.b : edge.a)) + offset;
    final to = pos(level.vertexById(reverse ? edge.a : edge.b)) + offset;
    final path = Path()..moveTo(from.dx, from.dy);
    _drawTo(path, to, edge);
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final surface = Rect.fromPoints(point(0, 0), point(1, 1)).inflate(7);
    final stencil = _GraphiteStencil(canvas, surface, dot);
    final channels = <({Edge edge, Path path, bool traced})>[];
    for (final edge in level.edges) {
      final used = game.used[edge.id] ?? 0;
      if (edge.passes == 2) {
        final delta =
            pos(level.vertexById(edge.b)) - pos(level.vertexById(edge.a));
        final offset =
            Offset(-delta.dy, delta.dx) / delta.distance * (dot * .61);
        channels.add((
          edge: edge,
          path: _channel(edge, offset: -offset),
          traced: used >= 1,
        ));
        channels.add((
          edge: edge,
          path: _channel(edge, offset: offset),
          traced: used >= 2,
        ));
      } else {
        channels.add((edge: edge, path: _channel(edge), traced: used >= 1));
      }
    }
    final holes = level.vertices.map(pos).toList();

    stencil.paintBoard(
      () {
        final silhouetteColor = level.silhouetteColor;
        if (silhouetteColor != null) {
          final color = Color(silhouetteColor).withValues(alpha: 1);
          final outline = _outline(
            List.generate(level.vertices.length, (i) => i),
          );
          canvas.drawPath(
            outline,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  color.withValues(alpha: game.isWon ? .76 : .55),
                  color.withValues(alpha: game.isWon ? .50 : .24),
                ],
              ).createShader(outline.getBounds()),
          );
        }
        final illustration = _OneLineIllustration.forLevel(level.id);
        illustration?.paint(
          canvas,
          scheme,
          game.isWon,
          (id) => pos(level.vertexById('v$id')),
          _outline,
          dot,
        );
      },
      channels.map((channel) => channel.path),
      holes,
    );

    for (final channel in channels) {
      if (channel.traced) stencil.engrave(channel.path);
      if (channel.edge.oneWay) {
        stencil.direction(channel.path, lit: channel.traced);
      }
    }
    _paintTouch(stencil);

    for (final vertex in level.vertices) {
      final here = game.current == vertex.id;
      final start = game.current == null && level.startHint == vertex.id;
      stencil.marker(pos(vertex), here: here, start: start);
    }
  }

  void _paintTouch(_GraphiteStencil stencil) {
    final pointer = finger;
    final current = game.current;
    if (pointer == null || current == null || game.isWon) return;
    ({PathMetric metric, double distance, double nearby, Offset tip})? best;
    for (final edge in level.edges) {
      if (!game.canWalk(edge)) continue;
      final reverse = edge.b == current;
      var offset = Offset.zero;
      if (edge.passes == 2) {
        final delta =
            pos(level.vertexById(edge.b)) - pos(level.vertexById(edge.a));
        final lane = (game.used[edge.id] ?? 0) == 0 ? -.61 : .61;
        offset = Offset(-delta.dy, delta.dx) / delta.distance * (dot * lane);
      }
      final metric = _channel(
        edge,
        offset: offset,
        reverse: reverse,
      ).computeMetrics().first;
      for (var step = 1; step <= 24; step++) {
        final distance = metric.length * step / 24;
        final tangent = metric.getTangentForOffset(distance)!;
        final nearby = (pointer - tangent.position).distance;
        if (nearby < (best?.nearby ?? dot * 1.9)) {
          best = (
            metric: metric,
            distance: distance,
            nearby: nearby,
            tip: tangent.position,
          );
        }
      }
    }
    if (best != null && best.distance > dot) {
      stencil.laser(best.metric.extractPath(0, best.distance), best.tip);
    }
  }

  @override
  bool shouldRepaint(covariant _OneLinePainter old) => true;
}
