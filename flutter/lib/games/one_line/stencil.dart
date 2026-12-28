part of 'board.dart';

class _GraphiteStencil {
  _GraphiteStencil(this.canvas, this.surface, this.unit);

  final Canvas canvas;
  final Rect surface;
  final double unit;

  static const _cutColor = StencilMaterialPalette.cutBacking;
  static const _hot = StencilMaterialPalette.laser;
  static const _whiteHot = StencilMaterialPalette.laserCore;
  static const _copper = StencilMaterialPalette.copper;
  static const _start = StencilMaterialPalette.startMark;

  void paintBoard(
    VoidCallback paintIllustration,
    Iterable<Path> grooves,
    List<Offset> holes,
  ) {
    final plate = RRect.fromRectAndRadius(surface, Radius.circular(unit * 1.7));
    canvas.drawShadow(
      Path()..addRRect(plate),
      StencilMaterialPalette.shadow,
      5,
      false,
    );
    canvas.drawRRect(
      plate.shift(Offset(0, unit * .55)),
      Paint()..color = StencilMaterialPalette.plateEdge,
    );
    canvas.drawRRect(plate, Paint()..color = _cutColor);

    canvas.save();
    canvas.clipRRect(plate);
    // The cutouts remove the painted face and reveal the backing beneath it.
    canvas.saveLayer(surface, Paint());
    canvas.drawRect(
      surface,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [StencilMaterialPalette.faceLight, StencilMaterialPalette.faceMid, StencilMaterialPalette.faceDark],
        ).createShader(surface),
    );
    _brushFinish();
    canvas.saveLayer(surface, Paint()..color = StencilMaterialPalette.illustrationOpacity);
    paintIllustration();
    canvas.restore();

    final bevel = _stroke(StencilMaterialPalette.bevel, 1.38);
    final burn = _stroke(StencilMaterialPalette.groove, 1.16);
    for (final path in grooves) {
      canvas.drawPath(path.shift(Offset(0, unit * .19)), bevel);
    }
    for (final path in grooves) {
      canvas.drawPath(path, burn);
    }
    for (final hole in holes) {
      canvas.drawCircle(
        hole + Offset(0, unit * .12),
        unit * .86,
        bevel..style = PaintingStyle.fill,
      );
      canvas.drawCircle(hole, unit * .76, burn..style = PaintingStyle.fill);
    }
    final cut = _stroke(Colors.black, .88)..blendMode = BlendMode.clear;
    for (final path in grooves) {
      canvas.drawPath(path, cut);
    }
    cut.style = PaintingStyle.fill;
    for (final hole in holes) {
      canvas.drawCircle(hole, unit * .61, cut);
    }
    canvas.restore();
    canvas.drawRRect(
      plate.deflate(.65),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = StencilMaterialPalette.rim,
    );
    canvas.restore();
  }

  void _brushFinish() {
    final paint = Paint()..strokeWidth = .5;
    for (var row = 0; row < 92; row++) {
      final y = surface.top + surface.height * row / 92;
      final start = surface.left + surface.width * ((row * 17) % 23) / 115;
      final end = surface.right - surface.width * ((row * 7) % 19) / 100;
      paint.color = row.isEven
          ? StencilMaterialPalette.brushLight
          : StencilMaterialPalette.brushDark;
      canvas.drawLine(Offset(start, y), Offset(end, y), paint);
    }
  }

  Paint _stroke(Color color, double scale) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = unit * scale
    ..strokeCap = StrokeCap.round;

  void engrave(Path path) {
    canvas.drawPath(path, _stroke(StencilMaterialPalette.engraving, .76));
    canvas.drawPath(path, _stroke(_copper, .31));
  }

  void laser(Path path, Offset tip) {
    canvas.drawPath(path, _stroke(_hot.withValues(alpha: .44), .81));
    canvas.drawPath(path, _stroke(_hot, .43));
    canvas.drawPath(path, _stroke(_whiteHot, .18));

    final radius = unit * 1.55;
    canvas.drawCircle(
      tip,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [StencilMaterialPalette.laserHaloCore, StencilMaterialPalette.laserHalo, StencilMaterialPalette.clearHalo],
          stops: [0, .38, 1],
        ).createShader(Rect.fromCircle(center: tip, radius: radius)),
    );
    canvas.drawCircle(tip, unit * .28, Paint()..color = _whiteHot);
  }

  void direction(Path path, {required bool lit}) {
    final metric = path.computeMetrics().first;
    final tangent = metric.getTangentForOffset(metric.length / 2)!;
    final mid = tangent.position;
    final forward = tangent.vector * (unit * .54);
    final normal = Offset(-forward.dy, forward.dx) * .67;
    final tip = mid + forward;
    final left = mid - forward + normal;
    final right = mid - forward - normal;
    canvas.drawPath(
      Path()
        ..moveTo(left.dx, left.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(right.dx, right.dy),
      _stroke(lit ? _cutColor : _start, .22),
    );
  }

  void marker(Offset center, {required bool here, required bool start}) {
    if (!here && !start) {
      canvas.drawCircle(
        center,
        unit * .32,
        _stroke(StencilMaterialPalette.markerOutline, .13),
      );
      return;
    }
    final ink = here ? _hot : _start;
    canvas.drawCircle(
      center,
      unit * .87,
      _stroke(ink.withValues(alpha: .69), .22),
    );
    canvas.drawCircle(center, unit * .45, Paint()..color = ink);
    canvas.drawCircle(
      center,
      unit * .16,
      Paint()..color = here ? _whiteHot : _cutColor,
    );
  }
}
