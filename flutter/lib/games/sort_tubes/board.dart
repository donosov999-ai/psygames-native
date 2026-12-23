import 'package:flutter/material.dart';

import 'layout.dart';
import 'model.dart';
import 'nut_rod.dart';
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

  static const double insideTop = 0.10;      // низ ободка
  static const double insideBottom = 0.955;  // внутренняя точка дна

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
    return LayoutBuilder(
      builder: (context, c) {
        final n = field.length;
        final w = tubeWidth(n, c.maxWidth, fieldHeight);
        final h = tubeHeight(w);
        final cols = columnsFor(n, c.maxWidth, fieldHeight);
        final rows = (n / cols).ceil();

        return SizedBox(
          width: c.maxWidth,
          height: fieldHeight,
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var r = 0; r < rows; r += 1) ...[
                    if (r > 0) const SizedBox(height: tubeGap),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var k = 0; k < cols; k += 1)
                          if (r * cols + k < n) ...[
                            if (k > 0) const SizedBox(width: tubeGap),
                            _Tube(
                              index: r * cols + k,
                              field: field,
                              width: w,
                              height: h,
                              skin: skin,
                              palette: palette,
                              hidden: hidden,
                              selected: selected == r * cols + k,
                              ballStyle: ballStyle,
                              onTap: onTapTube,
                              onPourTo: onPourTo,
                            ),
                          ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Tube extends StatelessWidget {
  const _Tube({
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
    final tube = field.tubes[index];
    final locked = !field.isOpen(index);
    final insideTopPx = height * TubesField.insideTop;
    final columnH = height * (TubesField.insideBottom - TubesField.insideTop);
    final portionH = columnH / field.cap;
    final nuts = skin == TubeSkin.nuts;
    final round = skin == TubeSkin.balls;

    // 🔴 Гайка шириной в столбец (0,90), а не в просвет стекла: стекла у неё нет.
    // Посадка на болт и ограничение высотой столба — `nut_rod.dart`.
    final pads = TubesField.glassPads[skin] ?? TubesField.glassPads[TubeSkin.water]!;
    final rod = nuts ? NutRodGeometry.fit(width * nutInColumn, columnH, field.cap) : null;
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
                            asset: 'assets/nuts/nut-${palette[tube[k] % palette.length].piece}.webp',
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
                        border: Border(top: BorderSide(color: stoneColor, width: 2)),
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(8)),
                      ),
                    ),
                  ),
                for (var k = tube.length - 1; k >= 0; k -= 1)
                  Positioned(
                    left: 0,
                    bottom: k * portionH,
                    child: _Portion(
                      color: palette[tube[k] % palette.length],
                      visible: layerVisible(field, hidden, index, k),
                      width: pieceW,
                      height: portionH,
                      round: round,
                      bottom: k == 0,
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
                child: Image.asset(
                  round ? 'assets/tubes/tube-glass-balls.png' : 'assets/tubes/tube-glass.png',
                  fit: BoxFit.fill,
                ),
              ),
            ),
          // Запечатанный сосуд гасится и показывает замок: он на поле есть, но в
          // ход не идёт, пока не закрыто нужное число других.
          if (locked)
            Positioned(
              top: height * 0.34,
              left: 0,
              right: 0,
              child: Icon(Icons.lock, size: width * 0.34 < 14 ? 14 : width * 0.34, color: const Color(0xFF3F444B)),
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
      onWillAcceptWithDetails: (d) => d.data != index && canPour(field, d.data, index),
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
    if (tube.isEmpty) return '${L.t('a11yVessel')} ${index + 1}: ${L.t('a11yEmpty')}';
    final marks = <String>[];
    for (var d = 0; d < tube.length; d += 1) {
      marks.add(layerVisible(field, hidden, index, d) ? palette[tube[d] % palette.length].mark : '?');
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
        color: picture != null ? Colors.transparent : (visible ? color.fill : hiddenPieceColor),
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
            Image.asset(picture, width: width, height: height, fit: BoxFit.contain),
          Text(
            visible ? color.mark : '?',
            style: pieceMarkStyle((height * 0.42).clamp(9, 18)),
          ),
        ],
      ),
    );
  }
}
