import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';

/// Объёмный шар «Трекера» и «Быстрого счёта».
///
/// Цвет один у всех профилей: золотое кольцо цели на оранжевой теме терялось.
final Color ballViolet = MagicPuzzlePalette.gem(0);

/// Второй цвет — для заданий, где шары двух цветов.
final Color ballAmber = MagicPuzzlePalette.gem(2);

/// Тёмная подложка поля — одна в обеих темах; роли на ней тоже тёмные.
BoxDecoration ballFieldDecoration(GameColors roles) => BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color.lerp(roles.cellAlt, ballViolet, 0.22)!, roles.stimulusField],
  ),
  borderRadius: BorderRadius.circular(22),
  border: Border.all(color: roles.reward, width: 2),
);

BoxDecoration ballCellDecoration(GameColors roles) => BoxDecoration(
  color: roles.cellAlt.withValues(alpha: 0.55),
  border: Border.all(color: roles.boardLine),
  borderRadius: BorderRadius.circular(10),
);

enum TrackerMark { none, target, flash, right, wrong, missed }

/// Шар: свет сверху слева, тень под ним, знак — кольцом поверх.
class GlossyBall extends CustomPainter {
  GlossyBall(this.roles, this.mark, {Color? tone}) : ball = tone ?? ballViolet;

  final GameColors roles;
  final TrackerMark mark;
  final Color ball;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final center = Offset(r, r);
    final body = r * 0.86;
    final light = roles.onCell, dark = roles.stimulusField;
    final tone = mark == TrackerMark.right ? roles.correct : ball;
    canvas.drawOval(
      Rect.fromCenter(center: center + Offset(r * 0.14, r * 0.80), width: body * 1.7, height: body * 0.6),
      Paint()
        ..color = dark.withValues(alpha: 0.75)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.16),
    );
    final sphere = Rect.fromCircle(center: center, radius: body);
    canvas.drawCircle(
      center,
      body,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 0.95,
          colors: [
            Color.lerp(tone, light, 0.75)!,
            Color.lerp(tone, light, 0.18)!,
            tone,
            Color.lerp(tone, dark, 0.55)!,
          ],
          stops: const [0, 0.28, 0.6, 1],
        ).createShader(sphere),
    );
    canvas.drawOval(
      Rect.fromCenter(center: center - Offset(body * 0.32, body * 0.46), width: body * 0.56, height: body * 0.32),
      Paint()..color = light.withValues(alpha: 0.7),
    );
    final ring = switch (mark) {
      TrackerMark.none => null,
      TrackerMark.target || TrackerMark.missed => roles.warning,
      TrackerMark.flash => light,
      TrackerMark.right => roles.correct,
      TrackerMark.wrong => roles.wrong,
    };
    if (ring == null) return;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * 0.16
      ..color = ring;
    canvas.drawCircle(center, r * 0.96, pen);
    if (mark == TrackerMark.wrong) {
      final k = body * 0.34;
      canvas.drawLine(center - Offset(k, k), center + Offset(k, k), pen);
      canvas.drawLine(center + Offset(-k, k), center + Offset(k, -k), pen);
    }
    if (mark == TrackerMark.flash) {
      for (var i = 0; i < 8; i += 1) {
        final a = Offset.fromDirection(i * math.pi / 4);
        canvas.drawLine(center + a * (r * 1.2), center + a * (r * 1.5), pen);
      }
    }
  }

  @override
  bool shouldRepaint(GlossyBall old) => old.mark != mark || old.ball != ball;
}
