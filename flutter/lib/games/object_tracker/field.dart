import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/l10n.dart';
import 'circle.dart';
import 'model.dart';

/// Шары фиолетовые у всех профилей: золотое кольцо цели на оранжевой теме терялось.
final Color _tone = MagicPuzzlePalette.gem(0);

enum TrackerStage { preview, moving, selection, answer }

/// Поле «Трекера»: объёмные шары на тёмной подложке, одинаковой в обеих темах.
///
/// 🔴 ПОЛЕ ЗАНИМАЕТ ДАННОЕ МЕСТО, А ФИЗИКА ОСТАЁТСЯ КВАДРАТНОЙ. Мир живёт в долях
/// 0…1 по обеим осям; выше квадрата вытягивается только показ. Шары от этого
/// расходятся дальше, а не ближе, поэтому друг на друга не налезают.
///
/// ⚠️ Шар не мельче 48 точек: иначе в него не попасть пальцем.
class TrackerField extends StatelessWidget {
  const TrackerField({
    super.key,
    required this.circle,
    required this.world,
    required this.stage,
    required this.selected,
    required this.height,
    this.onTap,
    this.setup = false,
  });

  static const double minBall = 48, maxWidth = 640, pad = 8, tallest = 1.35;

  final TrackerCircle circle;
  final TrackerWorld world;
  final TrackerStage stage;
  final List<String> selected;
  final double height;
  final void Function(String)? onTap;
  final bool setup;

  static Size sizeFor(double width, double height) {
    final w = math.max(0.0, math.min(maxWidth, width - pad * 2));
    final h = math.max(0.0, height - pad * 2);
    return h < w ? Size(h, h) : Size(w, math.min(h, w * tallest));
  }

  @override
  Widget build(BuildContext context) {
    // Подложка тёмная всегда, и роли берутся тёмные: светлые на ней не читаются.
    const roles = GameColors.auroraDark;
    final ms = world.timeMs;
    final targets = circle.round.targetIds.toSet();
    final answer = circle.answer.targetIds.toSet();
    final swapping = stage == TrackerStage.moving && circle.swapShown(ms);
    final flash = stage == TrackerStage.moving ? circle.flashAt(ms) : null;
    final closed = stage == TrackerStage.moving ? circle.shutterAt(ms) : 0.0;

    TrackerMark markOf(String id) {
      final chosen = selected.contains(id);
      return switch (stage) {
        TrackerStage.preview => targets.contains(id) ? TrackerMark.target : TrackerMark.none,
        TrackerStage.moving when swapping && id == circle.swap!.to => TrackerMark.target,
        TrackerStage.moving when swapping && id == circle.swap!.from => TrackerMark.wrong,
        TrackerStage.moving => flash == id ? TrackerMark.flash : TrackerMark.none,
        TrackerStage.selection => chosen ? TrackerMark.target : TrackerMark.none,
        TrackerStage.answer when answer.contains(id) => chosen ? TrackerMark.right : TrackerMark.missed,
        TrackerStage.answer => chosen ? TrackerMark.wrong : TrackerMark.none,
      };
    }

    return LayoutBuilder(builder: (context, c) {
      final size = sizeFor(c.maxWidth, height);
      final ball = math.min(size.width, math.max(minBall, size.width * circle.round.objectRadius * 2));
      Widget ballAt(int i) {
        final object = world.objects[i];
        final mark = markOf(object.id);
        final live = stage == TrackerStage.selection && onTap != null;
        return Positioned(
          key: Key('${setup ? 'setup-' : ''}шарик$i'),
          left: (object.x * size.width - ball / 2).clamp(0.0, size.width - ball),
          top: (object.y * size.height - ball / 2).clamp(0.0, size.height - ball),
          child: Semantics(
            button: live,
            label: [
              L.f('trkBallA11y', {'n': '${i + 1}'}),
              if (stage != TrackerStage.selection && mark == TrackerMark.target) L.t('trkA11yTarget'),
              if (selected.contains(object.id)) L.t('trkA11yChosen'),
              if (stage == TrackerStage.answer && answer.contains(object.id)) L.t('trkA11yWasTarget'),
            ].join(', '),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: live ? () => onTap!(object.id) : null,
              child: CustomPaint(size: Size.square(ball), painter: _Ball(roles, mark)),
            ),
          ),
        );
      }

      // Отмеченное по ходу движения видно и над шторкой: иначе смену цели можно было
      // бы не увидеть вовсе.
      final above = [
        for (var i = 0; i < world.objects.length; i += 1)
          if (stage == TrackerStage.moving && markOf(world.objects[i].id) != TrackerMark.none) i,
      ];
      return Center(
        child: SizedBox.fromSize(
          key: Key(setup ? 'setup-поле' : 'поле'),
          size: size,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color.lerp(roles.cellAlt, _tone, 0.22)!, roles.stimulusField],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: roles.reward, width: 2),
            ),
            child: Stack(clipBehavior: Clip.none, children: [
              for (var i = 0; i < world.objects.length; i += 1)
                if (!above.contains(i)) ballAt(i),
              if (closed > 0) _shutter(size, closed, roles),
              for (final i in above) ballAt(i),
            ]),
          ),
        ),
      );
    });
  }

  /// Две створки сходятся к середине полосы.
  Widget _shutter(Size size, double closed, GameColors roles) {
    const from = TrackerCircle.shutterTop, to = TrackerCircle.shutterBottom;
    final leaf = size.width / 2 * closed;
    Widget side(bool left) => Positioned(
      left: left ? 0 : null,
      right: left ? null : 0,
      top: size.height * from,
      width: leaf,
      height: size.height * (to - from),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(roles.warning, roles.onCell, 0.45)!,
              roles.warning,
              Color.lerp(roles.warning, roles.stimulusField, 0.45)!,
            ],
          ),
          border: Border.symmetric(horizontal: BorderSide(color: roles.reward, width: 2)),
        ),
      ),
    );
    return Positioned.fill(
      key: const Key('tracker-shutter'),
      child: IgnorePointer(child: Stack(children: [side(true), side(false)])),
    );
  }
}

enum TrackerMark { none, target, flash, right, wrong, missed }

/// Шар: свет сверху слева, тень под ним, знак — кольцом поверх.
class _Ball extends CustomPainter {
  const _Ball(this.roles, this.mark);

  final GameColors roles;
  final TrackerMark mark;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final center = Offset(r, r);
    final body = r * 0.86;
    final light = roles.onCell, dark = roles.stimulusField;
    final tone = mark == TrackerMark.right ? roles.correct : _tone;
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
  bool shouldRepaint(_Ball old) => old.mark != mark;
}
