import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import 'model.dart';

Color fleetOcean(GameColors colors, FleetCell point) => Color.lerp(
  colors.cell,
  colors.link,
  (point.row + point.column).isEven ? .13 : .21,
)!;

/// The taper is decorative. Only connect cells that the player has marked
/// as one fleet, or cells that actually belong to the same placed ship.
class FleetHullPainter extends CustomPainter {
  const FleetHullPainter({
    required this.joins,
    required this.body,
    required this.light,
  });

  final Set<FleetHeading> joins;
  final Color body, light;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = size.shortestSide;
    if (edge <= 0) return;
    final vertical =
        !joins.contains(FleetHeading.left) &&
        !joins.contains(FleetHeading.right) &&
        joins.isNotEmpty;
    final sternJoint = joins.contains(
      vertical ? FleetHeading.down : FleetHeading.left,
    );
    final bowJoint = joins.contains(
      vertical ? FleetHeading.up : FleetHeading.right,
    );
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    if (vertical) canvas.rotate(-math.pi / 2);
    canvas.scale(edge, edge);
    canvas.translate(-.5, -.5);
    final stern = sternJoint ? 0.0 : .13;
    final bow = bowJoint ? 1.0 : .93;
    final hull = Path()
      ..moveTo(stern, .28)
      ..lineTo(bowJoint ? 1 : .68, .28);
    if (bowJoint) {
      hull.lineTo(1, .72);
    } else {
      hull.quadraticBezierTo(.85, .30, bow, .50);
      hull.quadraticBezierTo(.85, .70, .68, .72);
    }
    hull
      ..lineTo(stern, .72)
      ..quadraticBezierTo(sternJoint ? stern : .07, .50, stern, .28)
      ..close();
    canvas.drawPath(hull, Paint()..color = body);
    canvas.clipPath(hull);
    final ink = Paint()
      ..color = light.withValues(alpha: .45)
      ..strokeWidth = .023;
    canvas.drawLine(Offset(stern, .38), Offset(bow, .38), ink);
    canvas.drawLine(Offset(stern, .62), Offset(bow, .62), ink);
    if (!sternJoint) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(.23, .42, .24, .16),
          const Radius.circular(.035),
        ),
        ink..color = light.withValues(alpha: .84),
      );
    } else {
      canvas.drawCircle(const Offset(.54, .50), .045, ink);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FleetHullPainter old) =>
      body != old.body ||
      light != old.light ||
      joins.length != old.joins.length ||
      !joins.containsAll(old.joins);
}
