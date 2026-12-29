import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'layout.dart';
import 'model.dart';
import 'nut_rod.dart';
import 'water_pour.dart';
import '../../shell/l10n.dart';

/// Шкурка движка сосудов: одно правило хода, разный вид.
///
/// 🔴 ТРИ ИГРЫ НА ОДНОМ ДВИЖКЕ — решение Дениса 06.09.2026, дословно: «шарики и
/// гайки отдельными играми рядом… значит лепим, в хаб сортировка». Я предлагал
/// сделать их скином одной игры и был переубеждён — записано, чтобы не
/// переигрывать заново.
enum TubeSkin { water, balls, nuts }

/// Цвет игры: заливка, знак и имя ближайшего нарисованного шара/гайки.
///
/// ⚠️ ЗНАК — ВТОРАЯ ОПОРА ДЛЯ ДАЛЬТОНИКА. Двенадцать заливок на экране это
/// предел, за которым оттенки перестают различаться; поэтому у каждого цвета
/// есть ещё и фигура. В вебе за этим следит отдельный гейт.
class PieceColor {
  const PieceColor(this.fill, this.mark, this.piece);

  factory PieceColor.fromJson(Map<String, dynamic> j) => PieceColor(
    Color(int.parse((j['fill'] as String).replaceFirst('#', 'ff'), radix: 16)),
    j['mark'] as String,
    j['piece'] as String,
  );

  final Color fill;
  final String mark;

  /// Имя картинки: `assets/balls/<стиль>-<piece>.webp`, `assets/nuts/nut-<piece>.webp`.
  final String piece;
}

/// ПОЛЕ ДВИЖКА СОСУДОВ.
///
/// 🔴 ХОД ДЕЛАЕТСЯ ДВУМЯ ДОРОГАМИ, И ОБЕ ЗОВУТ ОДИН ПРЕДИКАТ. Тап по сосуду и
/// тап по цели (работает со скринридером) — как в вебе; и ПЕРЕТАСКИВАНИЕ, которого
/// в вебе нет: отчёт тестировщицы 17.09.2026 дословно — «не даёт перетащить нижнюю
/// левую гайку на верхний ряд… гайка не двигается». Человек пробует тащить, потому
/// что так устроены все игры этого жанра.
///
/// 🔴 РАЗМЕР СОСУДА СЧИТАЕТ `GsLayout`-перенос, А НЕ ЭТОТ ФАЙЛ. Замер 11.09.2026:
/// выбор числа колонок по ВЫСОТЕ поля растит сосуд с 62 до 109 точек на том же
/// экране.
class TubesField extends StatelessWidget {
  const TubesField({
    super.key,
    required this.field,
    required this.fieldHeight,
    required this.skin,
    required this.palette,
    required this.hidden,
    required this.selected,
    this.onTapTube,
    this.onPourTo,
    this.ballStyle = 'glossy',
    this.transfer,
  });

  final TubeField field;
  final double fieldHeight;
  final TubeSkin skin;
  final List<PieceColor> palette;

  /// Ключи скрытых слоёв (`сосуд * 100 + глубина`).
  final Set<int> hidden;
  final int? selected;
  final void Function(int tube)? onTapTube;

  /// Перелив перетаскиванием: из сосуда в сосуд.
  final void Function(int from, int to)? onPourTo;

  final String ballStyle;
  final TubeTransfer? transfer;

  static const double insideTop = 0.10; // низ ободка
  static const double insideBottom = 0.955; // внутренняя точка дна

  /// Поля стекла по шкурке. ⚠️ У гаек записи НЕТ намеренно: стекла у них нет
  /// вовсе, и копия чисел пробирки молча ужимала столб гаек до просвета
  /// несуществующего стекла (замер 09.09.2026: гайка 0,636 ширины против
  /// доступных 0,96 — вдвое меньше по площади).
  static const Map<TubeSkin, ({double left, double right})> glassPads = {
    TubeSkin.water: (left: 0.182, right: 0.818),
    TubeSkin.balls: (left: 0.157, right: 0.839),
  };

  @override
  Widget build(BuildContext context) {
    final motion = transfer;
    return LayoutBuilder(
      builder: (context, c) {
        final available = c.maxWidth;
        Widget board() => _board(available, motion);
        return SizedBox(
          width: available,
          height: fieldHeight,
          child: Center(
            child: SingleChildScrollView(
              clipBehavior: motion == null ? Clip.hardEdge : Clip.none,
              child: motion == null
                  ? board()
                  : AnimatedBuilder(
                      animation: motion.progress,
                      builder: (_, _) => board(),
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _board(double available, TubeTransfer? motion) {
    final shown = motion?.before ?? field;
    final nutMove = motion != null && skin == TubeSkin.nuts;
    final shownHidden = motion?.hidden ?? hidden;
    final n = shown.length;
    final w = tubeWidth(n, available, fieldHeight);
    final h = tubeHeight(w);
    final cols = columnsFor(n, available, fieldHeight);
    final rows = (n / cols).ceil();

    Offset position(int index) {
      final r = index ~/ cols;
      final inRow = math.min(cols, n - r * cols);
      return Offset(
        (available - (inRow * w + (inRow - 1) * tubeGap)) / 2 +
            (index % cols) * (w + tubeGap),
        r * (h + tubeGap),
      );
    }

    Widget tube(int index, {bool flight = false, double tilt = 0}) {
      final receiving = motion != null && index == motion.to;
      final transferred = motion?.transferred ?? 0;
      return _Tube(
        index: index,
        field: shown,
        width: w,
        height: h,
        skin: skin,
        palette: palette,
        hidden: shownHidden,
        selected: selected == index && motion == null,
        ballStyle: ballStyle,
        onTap: motion == null ? onTapTube : null,
        onPourTo: motion == null ? onPourTo : null,
        contents: nutMove
            ? (index == motion.from ? motion.after.tubes[index] : null)
            : receiving
            ? motion.after.tubes[index]
            : null,
        fill: flight
            ? shown.tubes[index].length - transferred
            : receiving
            ? shown.tubes[index].length + transferred
            : null,
        tilt: tilt,
        key: flight ? const ValueKey('tube-pour-source') : null,
      );
    }

    final height = rows * h + math.max(0, rows - 1) * tubeGap;
    return SizedBox(
      width: available,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var index = 0; index < n; index++)
            Positioned(
              key: ValueKey('tube-position-$index'),
              left: position(index).dx,
              top: position(index).dy,
              child: !nutMove && index == motion?.from
                  ? SizedBox(width: w, height: h)
                  : tube(index),
            ),
          if (nutMove)
            ..._nutOverlay(motion, w, h, position)
          else if (motion != null)
            ..._pourOverlay(motion, w, h, available, position, tube),
        ],
      ),
    );
  }

  List<Widget> _nutOverlay(
    TubeTransfer motion,
    double width,
    double height,
    Offset Function(int) position,
  ) {
    final before = motion.before;
    final rod = NutRodGeometry.fit(
      width * nutInColumn,
      height * (insideBottom - insideTop),
      before.cap,
    );
    Offset nutPosition(int index, int depth) =>
        position(index) +
        Offset(
          (width - rod.nutW) / 2,
          height * insideBottom - rod.nutBottom(depth) - rod.nutH,
        );
    double tip(int index) =>
        position(index).dy +
        height * insideBottom -
        rod.boltHeight(before.capOf(index));

    final source = nutPosition(
      motion.from,
      before.stonesIn(motion.from) + motion.after.tubes[motion.from].length,
    );
    final target = nutPosition(
      motion.to,
      before.stonesIn(motion.to) + before.tubes[motion.to].length,
    );
    final overhead = math.min(tip(motion.from), tip(motion.to)) - rod.nutH;
    final progress = motion.progress.value;
    final cross = Curves.easeInOut.transform(
      ((progress - .32) / .36).clamp(0.0, 1.0),
    );
    final lift = Curves.easeOutCubic.transform(
      (progress / .32).clamp(0.0, 1.0),
    );
    final seat = Curves.easeOutCubic.transform(
      ((progress - .68) / .32).clamp(0.0, 1.0),
    );
    final altitude = ui.lerpDouble(
      ui.lerpDouble(source.dy, overhead, lift),
      target.dy,
      seat,
    )!;
    final top = altitude - (motion.amount - 1) * rod.step;
    final spin = progress <= .32 ? lift : seat;
    final color = palette[before.tubes[motion.from].last % palette.length];
    final travelling = Positioned(
      key: const ValueKey('nut-transfer'),
      left: ui.lerpDouble(source.dx, target.dx, cross),
      top: top,
      width: rod.nutW,
      height: rod.nutH + (motion.amount - 1) * rod.step,
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: Transform.scale(
            scaleX: .9 + .1 * math.cos(spin * math.pi * 4),
            scaleY: 1,
            child: Stack(
              children: [
                for (var i = 0; i < motion.amount; i++)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: i * rod.step,
                    height: rod.nutH,
                    child: NutPiece(
                      asset: 'assets/nuts/nut-${color.piece}.webp',
                      mark: color.mark,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    // Redraw only the rod currently threaded through the moving group.
    final threaded = progress <= .32
        ? motion.from
        : progress >= .68
        ? motion.to
        : null;
    return [
      travelling,
      if (threaded != null &&
          top + rod.nutH * NutRodGeometry.holeCy > tip(threaded))
        Positioned(
          key: const ValueKey('nut-transfer-thread'),
          left: position(threaded).dx + (width - rod.nutW) / 2,
          top: tip(threaded),
          width: rod.nutW,
          height: rod.boltHeight(before.capOf(threaded)),
          child: IgnorePointer(
            child: NutBoltFront(
              geometry: rod,
              height: rod.boltHeight(before.capOf(threaded)),
              nutTop: top - tip(threaded),
            ),
          ),
        ),
    ];
  }

  List<Widget> _pourOverlay(
    TubeTransfer motion,
    double w,
    double h,
    double available,
    Offset Function(int) position,
    Widget Function(int, {bool flight, double tilt}) tube,
  ) {
    final mouth = Offset(w / 2, h * .07);
    final start = position(motion.from) + mouth;
    final target = position(motion.to) + mouth;
    final side = target.dx >= available / 2 ? 1 : -1;
    final lift = motion.lift;
    final angle = side * 1.83 * lift;
    final spout = Offset.lerp(
      start,
      target + Offset(-side * w * .13, -w * .64),
      lift,
    )!;
    final rim =
        spout +
        Offset(
          side * w * .32 * math.cos(angle),
          side * w * .32 * math.sin(angle),
        );
    final depth =
        motion.before.tubes[motion.to].length +
        motion.before.stonesIn(motion.to) +
        motion.transferred;
    final surface = Offset(
      target.dx,
      position(motion.to).dy +
          h * insideBottom -
          h * (insideBottom - insideTop) / motion.before.cap * depth,
    );
    final color = waterColor(
      palette[motion.before.tubes[motion.from].last % palette.length].fill,
    );
    return [
      if (motion.progress.value > TubeTransfer.flowStart &&
          motion.progress.value < TubeTransfer.flowEnd)
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              key: const ValueKey('tube-pour-stream'),
              painter: WaterStream(
                spout: rim,
                surface: surface,
                color: color,
                width: (w * .073).clamp(3, 9),
                flow: motion.transferred / motion.amount,
              ),
            ),
          ),
        ),
      Positioned(
        left: spout.dx - mouth.dx,
        top: spout.dy - mouth.dy,
        child: ExcludeSemantics(
          child: IgnorePointer(
            child: Transform.rotate(
              angle: angle,
              alignment: const Alignment(0, -.86),
              child: tube(motion.from, flight: true, tilt: angle),
            ),
          ),
        ),
      ),
    ];
  }
}

class _Tube extends StatelessWidget {
  const _Tube({
    super.key,
    this.contents,
    this.fill,
    this.tilt = 0,
    required this.index,
    required this.field,
    required this.width,
    required this.height,
    required this.skin,
    required this.palette,
    required this.hidden,
    required this.selected,
    required this.ballStyle,
    required this.onTap,
    required this.onPourTo,
  });

  final List<int>? contents;
  final double? fill;
  final double tilt;
  final int index;
  final TubeField field;
  final double width;
  final double height;
  final TubeSkin skin;
  final List<PieceColor> palette;
  final Set<int> hidden;
  final bool selected;
  final String ballStyle;
  final void Function(int tube)? onTap;
  final void Function(int from, int to)? onPourTo;

  @override
  Widget build(BuildContext context) {
    final tube = contents ?? field.tubes[index];
    final full = fill ?? tube.length.toDouble();
    final locked = !field.isOpen(index);
    final insideTopPx = height * TubesField.insideTop;
    final columnH = height * (TubesField.insideBottom - TubesField.insideTop);
    final portionH = columnH / field.cap;
    final nuts = skin == TubeSkin.nuts;
    final round = skin == TubeSkin.balls;

    // 🔴 Гайка шириной в столбец (0,90), а не в просвет стекла: стекла у неё нет.
    // Посадка на болт и ограничение высотой столба — `nut_rod.dart`.
    final pads =
        TubesField.glassPads[skin] ?? TubesField.glassPads[TubeSkin.water]!;
    final rod = nuts
        ? NutRodGeometry.fit(width * nutInColumn, columnH, field.cap)
        : null;
    final pieceW = width * (pads.right - pads.left);
    final left = width * pads.left;

    // Высота ПОРЦИИ одна на все сосуды (по самому высокому), поэтому короткий
    // сосуд выходит визуально коротким — ровно то сообщение, что нужно: приёмы
    // обязаны быть видны, иначе «не льётся» читается как поломка игры.
    final own = field.capOf(index);
    final stones = field.stonesIn(index);
    final ownH = portionH * own;
    final topOwn = insideTopPx + (columnH - ownH);

    final body = SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (rod != null)
            Positioned(
              left: (width - rod.nutW) / 2,
              bottom: height - topOwn - ownH,
              child: NutRod(
                geometry: rod,
                own: own,
                stones: stones,
                nuts: [
                  for (var k = 0; k < tube.length; k += 1)
                    layerVisible(field, hidden, index, k)
                        ? (
                            asset:
                                'assets/nuts/nut-${palette[tube[k] % palette.length].piece}.webp',
                            mark: palette[tube[k] % palette.length].mark,
                          )
                        : (asset: null, mark: '?'),
                ],
              ),
            )
          else
            Positioned(
              left: left,
              top: topOwn,
              width: pieceW,
              height: ownH,
              child: Stack(
                alignment: Alignment.bottomCenter,
                clipBehavior: Clip.none,
                children: [
                  if (tilt != 0 && skin == TubeSkin.water)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      bottom: portionH * stones,
                      child: CustomPaint(
                        painter: _TiltedLiquid(
                          angle: tilt,
                          activeHeight: portionH * full,
                          portionHeight: portionH,
                          colors: [
                            for (var k = 0; k < tube.length; k++)
                              layerVisible(field, hidden, index, k)
                                  ? waterColor(
                                      palette[tube[k] % palette.length].fill,
                                    )
                                  : hiddenPieceColor,
                          ],
                        ),
                      ),
                    ),
                  // Камни на дне: сосуд-буфер, домом цвета он не станет никогда.
                  if (stones > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: portionH * stones,
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Color(0xFF6B6F76),
                          border: Border(
                            top: BorderSide(color: stoneColor, width: 2),
                          ),
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  if (tilt == 0)
                    for (var k = tube.length - 1; k >= 0; k -= 1)
                      if (full > k)
                        Positioned(
                          left: 0,
                          bottom:
                              (k + (skin == TubeSkin.water ? stones : 0)) *
                              portionH,
                          child: _Portion(
                            color: palette[tube[k] % palette.length],
                            visible:
                                k >= field.tubes[index].length ||
                                layerVisible(field, hidden, index, k),
                            width: pieceW,
                            height: portionH * (full - k).clamp(0, 1),
                            round: round,
                            bottom: k == 0 && (round || stones == 0),
                            ballStyle: ballStyle,
                          ),
                        ),
                ],
              ),
            ),
          // Стекло ПОВЕРХ содержимого: блики и ободок ложатся на жидкость, как в
          // настоящей пробирке. У гаек стекла нет — блик поверх металла читался
          // бы как грязь.
          if (!nuts)
            Positioned.fill(
              child: IgnorePointer(
                child: round
                    ? Image.asset(
                        'assets/tubes/tube-glass-balls.png',
                        fit: BoxFit.fill,
                      )
                    : CustomPaint(
                        key: const ValueKey('water-glass'),
                        painter: WaterGlass(
                          edge: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
            ),
          // Запечатанный сосуд гасится и показывает замок: он на поле есть, но в
          // ход не идёт, пока не закрыто нужное число других.
          if (skin == TubeSkin.water && selected)
            Positioned(
              left: width * .19,
              right: width * .19,
              top: height * .035,
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .65),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          if (locked)
            Positioned(
              top: height * 0.34,
              left: 0,
              right: 0,
              child: Icon(
                Icons.lock,
                size: width * 0.34 < 14 ? 14 : width * 0.34,
                color: const Color(0xFF3F444B),
              ),
            ),
        ],
      ),
    );

    final shown = Opacity(opacity: locked ? 0.42 : 1, child: body);
    final tap = onTap;
    final pour = onPourTo;
    if (tap == null || pour == null) {
      return Semantics(
        label: _label(tube),
        child: SizedBox(
          key: ValueKey('tube-$index'),
          width: width,
          height: height,
          child: shown,
        ),
      );
    }

    return DragTarget<int>(
      onWillAcceptWithDetails: (d) =>
          d.data != index && canPour(field, d.data, index),
      onAcceptWithDetails: (d) => pour(d.data, index),
      builder: (context, candidate, rejected) {
        final active = candidate.isNotEmpty;
        return Semantics(
          button: true,
          selected: selected,
          label: _label(tube),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => tap(index),
            child: Container(
              key: ValueKey('tube-$index'),
              // Selection/drag borders belong inside the allocated slot.
              // Adding their width to the slot overflows full later rows.
              width: width,
              height: height,
              // Выбранный сосуд приподнят — как в вебе: видно, чем ходишь.
              transform: Matrix4.translationValues(0, selected ? -14 : 0, 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: active
                      ? const Color(0xFF22C55E)
                      : selected
                      ? const Color(0xFFFBBF24)
                      : Colors.transparent,
                  width: active || selected ? 2 : 0,
                ),
              ),
              child: tube.isEmpty || locked
                  ? shown
                  : Draggable<int>(
                      data: index,
                      dragAnchorStrategy: pointerDragAnchorStrategy,
                      feedback: Transform.translate(
                        offset: Offset(-width / 2, -height / 2),
                        child: Opacity(opacity: 0.85, child: shown),
                      ),
                      childWhenDragging: Opacity(opacity: 0.35, child: shown),
                      child: shown,
                    ),
            ),
          ),
        );
      },
    );
  }

  String _label(List<int> tube) {
    if (tube.isEmpty) {
      return '${L.t('a11yVessel')} ${index + 1}: ${L.t('a11yEmpty')}';
    }
    final marks = <String>[];
    for (var d = 0; d < tube.length; d += 1) {
      marks.add(
        layerVisible(field, hidden, index, d)
            ? palette[tube[d] % palette.length].mark
            : '?',
      );
    }
    return '${L.t('a11yVessel')} ${index + 1}: ${marks.join(' ')}';
  }
}

/// Одна порция: вода — сплошной слой, шарик — круг. Гайки — `nut_rod.dart`.
///
/// 🔴 ФОРМА СЛОЯ — ЕДИНСТВЕННОЕ, ЧЕМ ТРИ ИГРЫ РАЗЛИЧАЮТСЯ НА ПОЛЕ. Правило хода у
/// всех трёх одно, и это честно: шкурка меняет вид, а не задачу.
/// ⚠️ СКРЫТЫЙ СЛОЙ — СЕРЫЙ СО ЗНАКОМ ВОПРОСА, А НЕ ЧЁРНЫЙ: чёрная порция читается
/// как пустое место или поломка, а «?» говорит «цвет здесь есть, и он неизвестен».
class _Portion extends StatelessWidget {
  const _Portion({
    required this.color,
    required this.visible,
    required this.width,
    required this.height,
    required this.round,
    required this.bottom,
    required this.ballStyle,
  });

  final PieceColor color;
  final bool visible;
  final double width;
  final double height;
  final bool round;
  final bool bottom;
  final String ballStyle;

  @override
  Widget build(BuildContext context) {
    final picture = !visible
        ? null
        : round
        ? 'assets/balls/$ballStyle-${color.piece}.webp'
        : null;
    final radius = round ? height / 2 : 0.0;

    return Container(
      // Зазоров между шарами нет — решение Дениса 09.09.2026: «расстояние
      // зачем-то между ними оставил».
      width: width,
      height: height,
      decoration: BoxDecoration(
        // У нарисованного шара фона нет: картинка сама несёт цвет и блик.
        color: picture != null
            ? Colors.transparent
            : (visible ? color.fill : hiddenPieceColor),
        gradient: !visible || round
            ? null
            : LinearGradient(
                colors: [
                  Color.lerp(waterColor(color.fill), Colors.white, .28)!,
                  waterColor(color.fill),
                  Color.lerp(waterColor(color.fill), Colors.black, .16)!,
                ],
                stops: const [0, .29, 1],
              ),
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(radius),
          bottom: Radius.circular(bottom && !round ? width / 2 : radius),
        ),
      ),
      alignment: Alignment.center,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (picture != null)
            // ⚠️ Размер картинки задан ЯВНО: в вебе на этом трижды наступали —
            // натуральная ширина перебивала растяжку, и шар вылезал за трубку.
            Image.asset(
              picture,
              width: width,
              height: height,
              fit: BoxFit.contain,
            ),
          Text(
            visible ? color.mark : '?',
            style: pieceMarkStyle((height * 0.42).clamp(9, 18)),
          ),
        ],
      ),
    );
  }
}

/// The free surface stays level as the coloured layers slide towards the neck.
class _TiltedLiquid extends CustomPainter {
  const _TiltedLiquid({
    required this.angle,
    required this.activeHeight,
    required this.portionHeight,
    required this.colors,
  });

  final double angle, activeHeight, portionHeight;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (activeHeight <= 0 || colors.isEmpty) return;
    final radius = Radius.circular(size.width / 2);
    canvas.clipRRect(
      RRect.fromRectAndCorners(
        Offset.zero & size,
        bottomLeft: radius,
        bottomRight: radius,
      ),
    );
    final crossSection = math.sin(angle).abs();
    final projected = MatrixUtils.transformRect(
      Matrix4.rotationZ(angle),
      Offset.zero & size,
    );
    final stretch = ui.lerpDouble(1, size.height / activeHeight, crossSection)!;
    final uprightSurface = projected.bottom - activeHeight;
    final tiltedSurface =
        projected.bottom -
        projected.height * (.28 + .52 * activeHeight / size.height);
    final surface = ui.lerpDouble(uprightSurface, tiltedSurface, crossSection)!;
    canvas.rotate(-angle);
    canvas.clipRect(
      Rect.fromLTRB(projected.left, surface, projected.right, projected.bottom),
    );
    canvas.rotate(angle);
    var bottom = size.height;
    var remaining = activeHeight;
    for (final color in colors) {
      final band = math.min(portionHeight, remaining);
      if (band <= 0) break;
      final top = bottom - band * stretch;
      canvas.drawRect(
        Rect.fromLTRB(0, top, size.width, bottom + .3),
        Paint()..color = color,
      );
      remaining -= band;
      bottom = top;
    }
  }

  @override
  bool shouldRepaint(_TiltedLiquid oldDelegate) => true;
}
