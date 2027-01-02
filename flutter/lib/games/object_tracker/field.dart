import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/l10n.dart';
import 'ball.dart';
import 'circle.dart';
import 'model.dart';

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
      // На сетке нажимается вся клетка, а шар в неё вписан: на узком телефоне клетка ниже шара.
      final grid = circle.grid;
      final box = grid == null ? Size.square(ball) : Size(size.width / grid.cols, size.height / grid.rows);
      final drawn = math.min(ball, box.shortestSide * (grid == null ? 1 : .88));
      Widget ballAt(int i) {
        final object = world.objects[i];
        final mark = markOf(object.id);
        final live = stage == TrackerStage.selection && onTap != null;
        return Positioned(
          key: Key('${setup ? 'setup-' : ''}шарик$i'),
          left: (object.x * size.width - box.width / 2).clamp(0.0, size.width - box.width),
          top: (object.y * size.height - box.height / 2).clamp(0.0, size.height - box.height),
          width: box.width,
          height: box.height,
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
              child: Center(
                child: CustomPaint(size: Size.square(drawn), painter: GlossyBall(roles, mark)),
              ),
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
            decoration: ballFieldDecoration(roles),
            child: Stack(clipBehavior: Clip.none, children: [
              if (grid != null) ..._cells(grid, size, roles),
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

  List<Widget> _cells(TrackerGrid grid, Size size, GameColors roles) {
    final w = size.width / grid.cols, h = size.height / grid.rows;
    return [
      for (var i = 0; i < grid.cols * grid.rows; i += 1)
        Positioned(
          key: ValueKey('${setup ? 'setup-' : ''}tracker-cell-$i'),
          left: i % grid.cols * w + 3,
          top: i ~/ grid.cols * h + 3,
          width: w - 6,
          height: h - 6,
          child: DecoratedBox(
            decoration: ballCellDecoration(roles),
          ),
        ),
    ];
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
