import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import 'model.dart';

/// The lot and cars use the same cell size, including while a car is dragged.
/// All distances here are decorative; the model owns occupied cells and moves.
class ParkingGeometry {
  const ParkingGeometry(this.width);

  static const _rim = .16;
  static const _ramp = .86;
  static const widthInCells = tjSize + _rim * 2 + _ramp;
  static const heightInCells = tjSize + _rim * 2;
  static const aspectRatio = widthInCells / heightInCells;

  final double width;
  double get cell => width / widthInCells;
  double get rim => cell * _rim;
  double get height => cell * heightInCells;
  double get edge => rim + cell * tjSize;
  double get exitTop => rim + tjExitRow * cell;
  Offset at(double col, double row) =>
      Offset(rim + col * cell, rim + row * cell);

  Rect carRect(TjCar car, int position, [double drag = 0]) {
    final start = car.horizontal
        ? at(position + drag / cell, car.fixed.toDouble())
        : at(car.fixed.toDouble(), position + drag / cell);
    return start &
        Size(
          cell * (car.horizontal ? car.length : 1),
          cell * (car.horizontal ? 1 : car.length),
        );
  }
}

class ParkingLotPainter extends CustomPainter {
  const ParkingLotPainter({
    required this.dark,
    required this.colors,
    required this.exitClear,
    this.slideRange,
  });

  final bool dark;
  final GameColors colors;
  final bool exitClear;
  final Rect? slideRange;

  @override
  void paint(Canvas canvas, Size size) {
    final g = ParkingGeometry(size.width);
    final c = g.cell;
    final entry = g.exitTop;
    final edge = g.edge + g.rim;
    final scale = (c / 48).clamp(.65, 1.8);
    final backdrop = Rect.fromLTWH(0, 0, size.width, size.height);
    final asphalt = Color.lerp(
      GameColors.auroraDark.stimulusField,
      GameColors.auroraLight.boardLineStrong,
      dark ? .36 : .62,
    )!;
    final paint = Paint();
    final outline = Path()
      ..moveTo(g.rim, 0)
      ..lineTo(edge - g.rim, 0)
      ..quadraticBezierTo(edge, 0, edge, g.rim)
      ..lineTo(edge, entry)
      ..lineTo(size.width, entry)
      ..lineTo(size.width, entry + c)
      ..lineTo(edge, entry + c)
      ..lineTo(edge, size.height - g.rim)
      ..quadraticBezierTo(edge, size.height, edge - g.rim, size.height)
      ..lineTo(g.rim, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - g.rim)
      ..lineTo(0, g.rim)
      ..quadraticBezierTo(0, 0, g.rim, 0)
      ..close();
    canvas.drawShadow(outline, Colors.black87, 8 * scale, true);
    canvas.save();
    canvas.clipPath(outline);
    canvas.drawRect(
      backdrop,
      paint
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(asphalt, Colors.white, .11)!,
            asphalt,
            Color.lerp(asphalt, Colors.black, .26)!,
          ],
        ).createShader(backdrop),
    );
    paint.shader = null;
    final grain = math.Random(311);
    for (var i = 0; i < 280; i++) {
      final dot = Offset(
        grain.nextDouble() * size.width,
        grain.nextDouble() * size.height,
      );
      final alpha = .035 + grain.nextDouble() * .06;
      canvas.drawCircle(
        dot,
        c * (.006 + grain.nextDouble() * .014),
        paint
          ..color = (i.isEven ? Colors.white : Colors.black).withValues(
            alpha: alpha,
          ),
      );
    }

    final lane = Rect.fromLTRB(g.rim, entry, size.width, entry + c);
    final laneColor = exitClear ? colors.correct : colors.hint;
    final mark = Color.lerp(Colors.white, laneColor, .45)!;
    canvas.drawRect(
      lane,
      paint..color = mark.withValues(alpha: exitClear ? .19 : .10),
    );
    for (final y in [entry, entry + c]) {
      canvas.drawLine(
        Offset(g.rim, y),
        Offset(size.width, y),
        paint
          ..color = mark.withValues(alpha: .74)
          ..strokeWidth = 1.4 * scale,
      );
    }

    // Thin bay lines make every legal snap point visible without extra tiles.
    final line = Colors.white.withValues(alpha: dark ? .26 : .35);
    for (var i = 0; i <= tjSize; i++) {
      for (var j = 0; j < tjSize; j++) {
        final a = g.at(i.toDouble(), j + .13);
        final b = g.at(i.toDouble(), j + .87);
        if (i != tjSize || j != tjExitRow) {
          canvas.drawLine(
            a,
            b,
            paint
              ..color = line
              ..strokeWidth = scale,
          );
        }
        if (i == tjExitRow || i == tjExitRow + 1) continue;
        canvas.drawLine(
          g.at(j + .12, i.toDouble()),
          g.at(j + .88, i.toDouble()),
          paint
            ..color = line
            ..strokeWidth = scale,
        );
      }
    }
    if (slideRange case final range?) {
      final guide = RRect.fromRectAndRadius(
        range.deflate(c * .09),
        Radius.circular(c * .14),
      );
      canvas.drawRRect(guide, paint..color = mark.withValues(alpha: .20));
      canvas.drawRRect(
        guide,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * scale
          ..color = mark.withValues(alpha: .94),
      );
      paint.style = PaintingStyle.fill;
    }

    // Raised curb along the deck, broken at the ramp rather than drawn over it.
    final curb = Color.lerp(asphalt, colors.onCell, dark ? .48 : .24)!;
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, 0, size.width - g.rim * 1.25, size.height),
    );
    canvas.drawPath(
      outline,
      paint
        ..color = Colors.black.withValues(alpha: .57)
        ..style = PaintingStyle.stroke
        ..strokeWidth = g.rim * 2,
    );
    canvas.drawPath(
      outline,
      paint
        ..color = curb
        ..strokeWidth = math.max(1.4, g.rim * .9),
    );
    canvas.restore();
    paint.style = PaintingStyle.fill;
    final laneCenter = entry + c / 2;
    // Paint a road arrow and reflectors inside the ramp, not on top of a cell.
    final tip = size.width - c * .14;
    final tail = g.edge + c * .18;
    final arrow = Path()
      ..moveTo(tail, laneCenter - c * .055)
      ..lineTo(tip - c * .23, laneCenter - c * .055)
      ..lineTo(tip - c * .23, laneCenter - c * .23)
      ..lineTo(tip, laneCenter)
      ..lineTo(tip - c * .23, laneCenter + c * .23)
      ..lineTo(tip - c * .23, laneCenter + c * .055)
      ..lineTo(tail, laneCenter + c * .055)
      ..close();
    canvas.drawPath(arrow, paint..color = mark);
    for (final y in [entry + c * .11, entry + c * .89]) {
      for (var i = 0; i < 3; i++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(tail + i * c * .22, y),
              width: c * .13,
              height: c * .045,
            ),
            const Radius.circular(2),
          ),
          paint..color = mark.withValues(alpha: .88),
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ParkingLotPainter old) =>
      old.dark != dark ||
      old.colors != colors ||
      old.exitClear != exitClear ||
      old.slideRange != slideRange;
}

const _paintJobs = [
  Color(0xFFBEA687),
  Color(0xFF37A1D7),
  Color(0xFFFFA431),
  Color(0xFF8E65C6),
  Color(0xFF23A995),
  Color(0xFF6CB14C),
  Color(0xFF697FD8),
  Color(0xFFC7B855),
  Color(0xFF93A9B6),
  Color(0xFFBD6885),
  Color(0xFF45BACC),
  Color(0xFF83A968),
  Color(0xFFD9945C),
  Color(0xFF5874B5),
];

/// Top-down illustrations, not icons on blocks. The same longitudinal view
/// rotates onto a vertical car without rotating the gesture or changing a cell.
class ParkingCarPainter extends CustomPainter {
  const ParkingCarPainter({
    required this.index,
    required this.horizontal,
    required this.long,
    required this.highlight,
    required this.accent,
  });

  final int index;
  final bool horizontal;
  final bool long;
  final bool highlight;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (!horizontal) {
      canvas.translate(size.width, 0);
      canvas.rotate(math.pi / 2);
    }
    final len = horizontal ? size.width : size.height;
    final wide = horizontal ? size.height : size.width;
    canvas.scale(len / 100, wide / 44);
    final hero = index == 0;
    final truck = long && index.isOdd;
    final bus = long && !truck;
    final tallCab = !hero && (long || index.isEven);
    final body = hero
        ? const Color(0xFFE43E43)
        : truck
        ? const Color(0xFFD8A36D)
        : bus
        ? const Color(0xFF75BCCA)
        : _paintJobs[(index - 1) % _paintJobs.length];
    const materials = GameColors.auroraDark;
    final shade = Color.lerp(body, materials.stimulusField, .50)!;
    final sheen = Color.lerp(body, Colors.white, .52)!;
    final rubber = Color.lerp(materials.stimulusField, Colors.black, .3)!;
    final glassLight = Color.lerp(
      GameColors.auroraLight.boardLineStrong,
      materials.link,
      .46,
    )!;
    final glassMid = Color.lerp(materials.stimulusField, materials.link, .27)!;
    final headlamp = Color.lerp(materials.warning, Colors.white, .56)!;
    final tailLamp = Color.lerp(
      materials.wrong,
      GameColors.auroraLight.wrong,
      .18,
    )!;
    final paint = Paint();
    void round(
      double x,
      double y,
      double w,
      double h,
      double radius,
      Color color,
    ) => canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        Radius.circular(radius),
      ),
      paint..color = color,
    );
    void line(
      double x1,
      double y1,
      double x2,
      double y2,
      Color color, [
      double width = .8,
    ]) => canvas.drawLine(
      Offset(x1, y1),
      Offset(x2, y2),
      paint
        ..color = color
        ..strokeWidth = width,
    );

    final shell = Path()
      ..moveTo(
        8,
        long
            ? 10
            : tallCab
            ? 11
            : 13,
      )
      ..quadraticBezierTo(11, 7, 18, 7)
      ..lineTo(bus ? 86 : 80, 7)
      ..quadraticBezierTo(93, 7, 95, bus ? 12 : 15)
      ..lineTo(95, bus ? 32 : 29)
      ..quadraticBezierTo(93, 37, bus ? 86 : 80, 37)
      ..lineTo(18, 37)
      ..quadraticBezierTo(11, 37, 8, tallCab ? 33 : 31)
      ..close();
    canvas.drawShadow(shell, Colors.black87, highlight ? 5 : 3, true);
    if (highlight) {
      canvas.drawPath(
        shell,
        paint
          ..style = PaintingStyle.stroke
          ..color = accent
          ..strokeWidth = 3.8
          ..strokeJoin = StrokeJoin.round,
      );
      paint.style = PaintingStyle.fill;
    }

    for (final x in [long ? 16.0 : 19.0, 72.0]) {
      for (final y in [5.0, 33.2]) {
        round(x, y, long ? 12 : 14, 5.8, 1.6, rubber);
        line(
          x + 2,
          y + 1.3,
          x + (long ? 10 : 12),
          y + 1.3,
          GameColors.auroraLight.boardLineStrong,
          1,
        );
      }
    }
    canvas.drawPath(
      shell,
      paint
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sheen, body, body, shade],
          stops: const [0, .28, .69, 1],
        ).createShader(const Rect.fromLTWH(8, 7, 87, 30)),
    );
    paint.shader = null;
    canvas.drawPath(
      shell,
      paint
        ..color = shade
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    paint.style = PaintingStyle.fill;

    // Door mirrors, bonnet panel and rear bumper give each car a readable nose.
    final cabX = truck
        ? 65.0
        : tallCab
        ? 30.0
        : 28.0;
    final nose = tallCab ? 78.0 : 74.0;
    round(nose - 10, 5.7, 7, 4, 1.4, sheen);
    round(nose - 10, 34.3, 7, 4, 1.4, shade);
    round(nose + 2, 12, 13, 20, 4, body);
    round(8.5, 16, 2.1, 12, 1, shade);
    round(93, 17.5, 2.2, 9, 1, shade);
    line(14, 11, 80, 11, sheen.withValues(alpha: .84));
    line(14, 33, 81, 33, shade.withValues(alpha: .78));

    if (truck) {
      // Raised cargo box and the dark coupler gap separate it from the cab.
      round(8, 7.6, 56, 28.8, 2.8, shade);
      round(10, 9.3, 52, 24.8, 2.2, body);
      round(12.5, 11.2, 47, 21.3, 1.6, Color.lerp(body, sheen, .38)!);
      for (final x in [19.0, 28.0, 37.0, 46.0, 55.0]) {
        line(x, 13.5, x, 30, shade.withValues(alpha: .56), 1);
      }
      round(61.5, 9.5, 4.8, 25, 1.2, rubber);
      round(68, 14, 13.5, 16, 3, body);
      round(81, 11, 6, 22, 2, glassMid);
      line(83, 13, 85, 25, glassLight, 1.2);
      line(70, 15.5, 79, 15.5, sheen);
    } else if (bus) {
      // Continuous coach body, two strips of windows and a full-width windscreen.
      for (final y in [9.4, 28.2]) {
        round(13, y, 65, 6.6, 1.6, glassMid);
        for (final x in [15.0, 26.0, 37.0, 48.0, 59.0, 70.0]) {
          round(x, y + .8, 8, 4.5, 1, glassLight);
        }
      }
      round(81, 10.2, 8, 23.6, 2.8, glassMid);
      line(84, 13, 87, 25, glassLight, 1.15);
      round(28, 17.8, 28, 8.4, 2, sheen);
      for (final x in [33.0, 39.0, 45.0, 51.0]) {
        line(x, 19.1, x, 24.7, shade, 1);
      }
    } else {
      final glass = Path()
        ..moveTo(cabX, 15)
        ..quadraticBezierTo(cabX + 5, 10, cabX + 10, 11)
        ..lineTo(nose - 8, 11)
        ..quadraticBezierTo(nose, 13, nose + 3, 16)
        ..lineTo(nose + 3, 28)
        ..quadraticBezierTo(nose, 31, nose - 8, 33)
        ..lineTo(cabX + 10, 33)
        ..quadraticBezierTo(cabX + 5, 34, cabX, 29)
        ..close();
      canvas.drawPath(
        glass,
        paint
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [glassLight, glassMid, materials.stimulusField],
          ).createShader(Rect.fromLTRB(cabX, 11, nose + 3, 33)),
      );
      paint.shader = null;
      final roofStart = cabX + (tallCab ? 5 : 10);
      round(roofStart, 15, nose - roofStart - 10, 14, tallCab ? 2.5 : 4, body);
      line(roofStart + 1, 16, nose - 11, 16, sheen);
      line(nose - 6, 13.5, nose + .5, 18.5, materials.notesInk, .95);
      if (hero) {
        final arrow = Path()
          ..moveTo(13, 20)
          ..lineTo(21, 20)
          ..lineTo(21, 17)
          ..lineTo(28, 22)
          ..lineTo(21, 27)
          ..lineTo(21, 24)
          ..lineTo(13, 24)
          ..close();
        canvas.drawPath(arrow, paint..color = headlamp);
      }
    }
    for (final y in [12.0, 29.0]) {
      round(88, y, 6, 3.6, 1.3, headlamp);
      round(9.5, y, 4.5, 3, 1.3, tailLamp);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ParkingCarPainter old) =>
      old.index != index ||
      old.horizontal != horizontal ||
      old.long != long ||
      old.highlight != highlight ||
      old.accent != accent;
}
