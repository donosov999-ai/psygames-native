import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';

const pieceTop = 1;
const pieceRight = 2;
const pieceBottom = 4;
const pieceLeft = 8;

Color placementPieceColor(int index) =>
    BlockMaterialPalette.classicPieces[index %
        BlockMaterialPalette.classicPieces.length];

/// One physically beveled face. Flush edges are only drawn where two
/// neighboring cells belong to the same placed (or previewed) piece.
class PlacementFace extends CustomPainter {
  const PlacementFace(
    this.roles,
    this.tint, {
    this.joints = 0,
    this.hex = false,
  });

  final GameColors roles;
  final Color tint;
  final int joints;
  final bool hex;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, edge = size.shortestSide;
    final inset = (edge * .07).clamp(.6, 2.7);
    final rect = Rect.fromLTRB(
      joints & pieceLeft != 0 ? 0 : inset,
      joints & pieceTop != 0 ? 0 : inset,
      w - (joints & pieceRight != 0 ? 0 : inset),
      h - (joints & pieceBottom != 0 ? 0 : inset),
    );
    final face = hex
        ? (Path()
            ..moveTo(w / 2, inset)
            ..lineTo(w - inset, h * .25)
            ..lineTo(w - inset, h * .75)
            ..lineTo(w / 2, h - inset)
            ..lineTo(inset, h * .75)
            ..lineTo(inset, h * .25)
            ..close())
        : (Path()..addRRect(
            RRect.fromRectAndCorners(
              rect,
              topLeft: joints & (pieceTop | pieceLeft) == 0
                  ? Radius.circular(inset * 1.4)
                  : Radius.zero,
              topRight: joints & (pieceTop | pieceRight) == 0
                  ? Radius.circular(inset * 1.4)
                  : Radius.zero,
              bottomLeft: joints & (pieceBottom | pieceLeft) == 0
                  ? Radius.circular(inset * 1.4)
                  : Radius.zero,
              bottomRight: joints & (pieceBottom | pieceRight) == 0
                  ? Radius.circular(inset * 1.4)
                  : Radius.zero,
            ),
          ));
    final highlight = Color.lerp(roles.cell, tint, .43)!;
    final back = Color.lerp(roles.cell, tint, .76)!;
    canvas.drawPath(
      face,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [highlight, back],
        ).createShader(rect),
    );
    final shadow = Paint()
      ..color = Color.lerp(roles.onCell, tint, .57)!
      ..strokeWidth = (edge * .048).clamp(.65, 2.4)
      ..style = PaintingStyle.stroke;
    if (hex) {
      canvas.save();
      canvas.clipPath(face);
      canvas.drawPath(face, shadow);
      canvas.restore();
    } else {
      if (joints & pieceTop == 0) {
        canvas.drawLine(rect.topLeft, rect.topRight, shadow);
      }
      if (joints & pieceRight == 0) {
        canvas.drawLine(rect.topRight, rect.bottomRight, shadow);
      }
      if (joints & pieceBottom == 0) {
        canvas.drawLine(rect.bottomLeft, rect.bottomRight, shadow);
      }
      if (joints & pieceLeft == 0) {
        canvas.drawLine(rect.topLeft, rect.bottomLeft, shadow);
      }
    }
    canvas.save();
    canvas.clipPath(face);
    final gleam = Paint()
      ..color = roles.cell.withValues(alpha: .57)
      ..strokeWidth = (edge * .028).clamp(.45, 1.6);
    canvas.drawLine(Offset(w * .25, h * .25), Offset(w * .64, h * .25), gleam);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PlacementFace old) =>
      old.roles != roles ||
      old.tint != tint ||
      old.joints != joints ||
      old.hex != hex;
}
