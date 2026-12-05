import 'dart:math' as math;
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'game_colors.dart';
import 'victory_style.dart';

const rewardEffectsPilot = bool.fromEnvironment('PSYGAMES_REWARD_EFFECTS', defaultValue: false);

bool reducedRewardMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    MediaQuery.accessibleNavigationOf(context);

/// Presentation of an already confirmed level-up. Never awards anything.
class RewardStar extends StatelessWidget {
  const RewardStar({super.key, this.enabled = rewardEffectsPilot, this.size = 56});

  /// Итог уровня ([LevelResult]) включает звезду у всех игр, остальные места — по флагу пилота.
  final bool enabled;
  final double size;
  @override
  Widget build(BuildContext context) {
    final still = Text('⭐', style: TextStyle(fontSize: size * .72));
    if (!enabled || reducedRewardMotion(context)) return still;
    return ExcludeSemantics(child: Lottie.asset(
      'assets/animation_pilot/reward_star.json', key: const ValueKey('reward-lottie'),
      width: size, height: size, repeat: false,
      errorBuilder: (_, _, _) => still,
    ));
  }
}

class VictorySparks extends StatefulWidget {
  const VictorySparks({super.key, this.enabled = rewardEffectsPilot});
  final bool enabled;
  @override
  State<VictorySparks> createState() => _VictorySparksState();
}
class _VictorySparksState extends State<VictorySparks> {
  final game = _Sparks();
  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || reducedRewardMotion(context)) return const SizedBox.shrink();
    game.style = VictoryStyle.of(context);
    return IgnorePointer(child: ExcludeSemantics(child: GameWidget(game: game)));
  }
}
class _Sparks extends FlameGame {
  VictoryStyle style = const VictoryStyle();
  double elapsed = 0;
  @override
  Color backgroundColor() => Colors.transparent;
  @override
  void update(double dt) {
    super.update(dt);
    elapsed = (elapsed + dt).clamp(0, 1.2);
    if (elapsed >= 1.2) pauseEngine();
  }
  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (size.x <= 0 || size.y <= 0 || elapsed >= 1.2) return;
    final time = elapsed / 1.2;
    final spread = 1 - math.pow(1 - time, 2).toDouble();
    final opacity = ((1 - time) / .48).clamp(0.0, 1.0);
    final gold = Paint()
      ..color = ChromePalette.of(true).gold.withValues(alpha: opacity);
    final glint = Paint()
      ..color = style.sparkGlint.withValues(alpha: opacity);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4
      ..color = ChromePilot.victorySparkEdge.withValues(alpha: opacity * .85);
    final rays = Paint()
      ..color = ChromePilot.victorySparkRay.withValues(alpha: opacity * .7)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2;
    final origin = Offset(size.x / 2, size.y / 2);
    final rx = size.x * (.27 + .19 * spread);
    final ry = size.y * (.25 + .18 * spread);
    final scale = (size.y / 110).clamp(.65, 1.0);
    final count = style.sparkCount;
    for (var i = 0; i < count; i++) {
      final angle = 2 * math.pi * (i + .32) / count;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final reach = i.isEven ? 1.0 : .8;
      final center = origin +
          Offset(direction.dx * rx, direction.dy * ry) * reach;
      if (i.isEven) {
        final tip = (i % 4 == 0 ? 8.0 : 6.5) * scale;
        canvas.drawLine(
          center - direction * (tip + 8 * scale),
          center - direction * (tip + 1),
          rays,
        );
        final star = Path()
          ..moveTo(center.dx, center.dy - tip)
          ..lineTo(center.dx + tip * .24, center.dy - tip * .22)
          ..lineTo(center.dx + tip * .78, center.dy)
          ..lineTo(center.dx + tip * .24, center.dy + tip * .22)
          ..lineTo(center.dx, center.dy + tip)
          ..lineTo(center.dx - tip * .24, center.dy + tip * .22)
          ..lineTo(center.dx - tip * .78, center.dy)
          ..lineTo(center.dx - tip * .24, center.dy - tip * .22)
          ..close();
        canvas.drawPath(star, i % 4 == 0 ? glint : gold);
        canvas.drawPath(star, edge);
      } else {
        canvas.drawCircle(center, 2.5 * scale, gold);
        canvas.drawCircle(center, 2.5 * scale, edge);
      }
    }
  }
}
