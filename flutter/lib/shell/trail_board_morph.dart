import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'game_clock.dart';

/// Carries one visible board across guest routes. Only a caller that supplies
/// an explicit successor can start a morph.
class TrailBoardMorph {
  static const duration = Duration(milliseconds: 420);

  OverlayEntry? _entry;
  _BoardFrame? _source;
  _BoardFrame? _target;
  String? _successor;
  Timer? _timeout;
  VoidCallback? _release;

  bool awaits(String path) => _successor == path;

  bool begin(
    OverlayState overlay,
    TrailBoardSurfaceState? surface,
    String successor,
    Color background,
  ) {
    cancel();
    final source = surface?._takeFrame();
    if (source == null) return false;
    _source = source;
    _successor = successor;
    _release = holdGame();
    _entry = OverlayEntry(
      builder: (_) => Positioned.fill(
        child: ExcludeSemantics(
          child: AbsorbPointer(
            child: _MorphView(
              source: source,
              target: _target,
              background: background,
              finish: cancel,
            ),
          ),
        ),
      ),
    );
    overlay.insert(_entry!);
    _timeout = Timer(const Duration(seconds: 2), cancel);
    return true;
  }

  void _arrive(String path, _BoardFrame frame) {
    if (!awaits(path) || _target != null) {
      frame.image.dispose();
      return;
    }
    _target = frame;
    _entry?.markNeedsBuild();
  }

  void cancel() {
    _timeout?.cancel();
    _timeout = null;
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
    final source = _source;
    final target = _target;
    _source = null;
    _target = null;
    _successor = null;
    _release?.call();
    _release = null;
    if (source != null || target != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        source?.image.dispose();
        target?.image.dispose();
      });
    }
  }
}

class TrailBoardSurface extends StatefulWidget {
  const TrailBoardSurface({
    required super.key,
    required this.path,
    required this.morph,
    required this.child,
  });

  final String path;
  final TrailBoardMorph morph;
  final Widget child;

  @override
  State<TrailBoardSurface> createState() => TrailBoardSurfaceState();
}

class TrailBoardSurfaceState extends State<TrailBoardSurface> {
  static final _keys = {
    '/games/corsi': RegExp(r'^corsi-block-\d+$'),
    '/games/memory-matrix': RegExp(r'^mm-cell-\d+$'),
    '/games/picture-pairs': RegExp(r'^карта\d+$'),
    '/games/schulte': RegExp(r'^клетка\d+$'),
    '/games/targets': RegExp(r'^targets-shape-'),
  };

  final _boundary = GlobalKey();
  _BoardFrame? _lastBoard;

  @override
  void initState() {
    super.initState();
    _observe();
  }

  void _observe() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final first = _capture();
      if (first == null) {
        // Startup can include a short preparation phase before the field mounts.
        _observe();
        return;
      }
      _lastBoard = first;
      if (widget.morph.awaits(widget.path)) {
        final incoming = _capture();
        if (incoming != null) widget.morph._arrive(widget.path, incoming);
      }
    });
  }

  _BoardFrame? _takeFrame() {
    final cached = _lastBoard;
    _lastBoard = null;
    final current = _capture();
    if (current == null) return cached;
    cached?.image.dispose();
    return current;
  }

  _BoardFrame? _capture() {
    final boundary = _boundary.currentContext?.findRenderObject();
    final pattern = _keys[widget.path];
    if (pattern == null ||
        boundary is! RenderRepaintBoundary ||
        !boundary.hasSize ||
        boundary.debugNeedsPaint ||
        !boundary.attached) {
      return null;
    }

    final cells = <Rect>[];
    void visit(Element element) {
      if (element.widget.key case ValueKey<String>(:final value)
          when pattern.hasMatch(value)) {
        final box = element.renderObject;
        if (box is RenderBox && box.hasSize && !box.size.isEmpty) {
          cells.add(
            box.localToGlobal(Offset.zero, ancestor: boundary) & box.size,
          );
        }
        return;
      }
      element.visitChildren(visit);
    }

    _boundary.currentContext!.visitChildElements(visit);
    final expected = widget.path == '/games/targets' ? 11 : 9;
    if (cells.length != expected) return null;
    cells.sort((a, b) {
      if ((a.center.dy - b.center.dy).abs() < 2) {
        return a.center.dx.compareTo(b.center.dx);
      }
      return a.center.dy.compareTo(b.center.dy);
    });
    return _BoardFrame(boundary.toImageSync(), cells, boundary.size);
  }

  @override
  void dispose() {
    _lastBoard?.image.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(key: _boundary, child: widget.child);
}

class _BoardFrame {
  const _BoardFrame(this.image, this.cells, this.size);

  final ui.Image image;
  final List<Rect> cells;
  final Size size;

  Rect get bounds => cells.reduce((a, b) => a.expandToInclude(b));
}

class _MorphView extends StatefulWidget {
  const _MorphView({
    required this.source,
    required this.target,
    required this.background,
    required this.finish,
  });

  final _BoardFrame source;
  final _BoardFrame? target;
  final Color background;
  final VoidCallback finish;

  @override
  State<_MorphView> createState() => _MorphViewState();
}

class _MorphViewState extends State<_MorphView>
    with SingleTickerProviderStateMixin {
  late final _animation =
      AnimationController(vsync: this, duration: TrailBoardMorph.duration)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) widget.finish();
        });

  @override
  void initState() {
    super.initState();
    if (widget.target != null) _animation.forward();
  }

  @override
  void didUpdateWidget(_MorphView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.target == null && widget.target != null) _animation.forward();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const Key('trail-board-morph'),
    painter: _MorphPainter(
      widget.source,
      widget.target,
      widget.background,
      _animation,
    ),
  );
}

class _MorphPainter extends CustomPainter {
  _MorphPainter(this.from, this.to, this.background, this.progress)
    : super(repaint: progress);

  final _BoardFrame from;
  final _BoardFrame? to;
  final Color background;
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final destination = to;
    final t = Curves.easeInOutCubic.transform(progress.value);
    final paint = Paint()..filterQuality = FilterQuality.low;

    void draw(ui.Image image, Rect source, Rect rect, double opacity) {
      paint.color = Colors.white.withValues(alpha: opacity);
      canvas.drawImageRect(image, source, rect, paint);
    }

    canvas.save();
    canvas.scale(size.width / from.size.width, size.height / from.size.height);
    final screen = Offset.zero & from.size;
    draw(from.image, screen, screen, 1);
    if (destination != null && t > 0) {
      // Keep the surrounding instructions legible while the field moves.
      if (t >= 0.5) {
        draw(destination.image, Offset.zero & destination.size, screen, 1);
      }
      final boardArea = from.bounds.expandToInclude(destination.bounds);
      canvas.drawRect(boardArea, Paint()..color = background);
      // In the 4-column field add the extra cells at the end of their rows.
      // The existing third row stays the third row throughout the morph.
      final anchors = destination.cells.length == 11
          ? const [0, 1, 3, 4, 5, 7, 8, 9, 10]
          : const [0, 1, 2, 3, 4, 5, 6, 7, 8];
      for (final (index, end) in destination.cells.indexed) {
        final origin = anchors.indexOf(index);
        if (origin == -1) {
          final start = Rect.fromCenter(
            center: end.center,
            width: 0,
            height: 0,
          );
          draw(destination.image, end, Rect.lerp(start, end, t)!, t);
          continue;
        }
        final start = from.cells[origin];
        final slot = Rect.lerp(start, end, t)!;
        draw(from.image, start, slot, 1);
        draw(destination.image, end, slot, t);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MorphPainter oldDelegate) =>
      from != oldDelegate.from ||
      to != oldDelegate.to ||
      background != oldDelegate.background;
}
