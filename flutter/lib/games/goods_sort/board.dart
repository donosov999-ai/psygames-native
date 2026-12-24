import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'layout.dart';
import 'model.dart';
import 'motion.dart';
import '../../shell/l10n.dart';

/// Что держит человек: ниша и место товара в ней.
///
/// ⚠️ МЕСТО, А НЕ ТОЛЬКО ТИП. Товары стоят на полке в ряд, и берут ЛЮБОЙ, а не
/// верхний: иначе половина ходов игры недоступна.
class GoodsPick {
  const GoodsPick(this.cell, this.index, this.type);
  final int cell;
  final int index;
  final int type;
}

/// ПОЛЕ «СОРТИРОВКИ ТОВАРОВ»: шкаф, полки-ниши, товары, два способа хода.
///
/// 🔴 ВСЯ АРИФМЕТИКА — ИЗ `GsLayout`, ПЕРЕНОСА ЖИВОГО `gsLayout`. Считать её
/// здесь заново нельзя: в вебе такая вторая копия формулы уже была, формулы
/// разъехались молча, и гейт шесть недель проверял ту, которой на экране нет
/// (отчёт Вали 05.09.2026 со скриншотом обрезанного нижнего ряда — при зелёных
/// пробах). Высоту поля каркас отдаёт числом, ширину даёт родитель.
///
/// 🔴 ХОДОВ ДВА, И ОБА ЖИВУТ ЗДЕСЬ: тап по товару и тап по нише (доступно со
/// скринридером) и перетаскивание. В вебе это два разных пути с разными
/// проверками, и они разъезжались; здесь оба зовут один предикат [canDrop].
class GoodsField extends StatelessWidget {
  const GoodsField({
    super.key,
    required this.level,
    required this.board,
    required this.fieldHeight,
    required this.shelf,
    required this.obstacles,
    required this.covered,
    required this.frozenRow,
    required this.selection,
    required this.canDrop,
    required this.onPickItem,
    required this.onTapNiche,
    required this.onDrop,
    this.motion,
    this.interactive = true,
    this.scrollTick = 0,
  });

  final GoodsLevel level;
  final GoodsMotion? motion;
  final bool interactive;

  /// Растёт на каждый сдвиг полки со стрелкой.
  final int scrollTick;
  final GoodsBoard board;
  final double fieldHeight;

  /// Стиль шкафа: имя плитки `assets/goods/niche-<стиль>.webp`. Его выбирает
  /// профиль (`shelfForProfile`), а не экран — таблица в `model.dart`.
  final String shelf;

  final List<Obstacle?> obstacles;
  final Set<String> covered;
  final int? frozenRow;
  final GoodsPick? selection;

  /// Ляжет ли взятое в нишу. ОДИН предикат на тап, на перетаскивание и на подсветку.
  final bool Function(GoodsPick pick, int toCell) canDrop;

  final void Function(GoodsPick pick) onPickItem;
  final void Function(int cell) onTapNiche;
  final void Function(GoodsPick pick, int toCell) onDrop;

  /// Номер ниши по месту сетки: маска задаёт дыры, генератор отдаёт плотный список.
  int? _nicheAtPlace(int place) {
    if (place >= level.mask.length || !level.mask[place]) return null;
    var seen = -1;
    for (var p = 0; p <= place; p += 1) {
      if (level.mask[p]) seen += 1;
    }
    return seen;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        // Самая вместительная ниша доски: по ней считается ряд, но НЕ размер
        // товара в каждой нише (см. `itemBox`).
        final capWide = board.caps.isEmpty ? 3 : board.caps.reduce((a, b) => a > b ? a : b);
        final lay = GsLayout(
          width: c.maxWidth,
          availH: fieldHeight,
          cols: level.cols,
          rows: level.rows,
          capWide: capWide,
          // Строка цели у каркаса живёт ВНЕ поля (свой ряд кнопок), поэтому
          // вычитать её высоту тут нечего — в отличие от веба.
          hintH: 0,
          floorItem: level.floorItem,
        );
        // Смешанная ёмкость на доске — тогда и только тогда рисуются насечки:
        // там, где все ниши одинаковы, это лишний шум.
        final mixedCaps = board.caps.toSet().length > 1;

        final cabinet = Container(
          width: lay.boardW.toDouble(),
          decoration: const BoxDecoration(
            color: Color(0xFFE6C49A),
            borderRadius: BorderRadius.all(Radius.circular(14)),
            border: Border(bottom: BorderSide(color: Color(0xFFB98A55), width: 9)),
            boxShadow: [
              BoxShadow(color: Color(0x4D5A3A18), blurRadius: 8, offset: Offset(0, 4)),
            ],
          ),
          padding: EdgeInsets.all(GsLayout.shelfPad.toDouble()),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var r = 0; r < level.rows; r += 1) ...[
                if (r > 0) SizedBox(height: GsLayout.shelfGap.toDouble()),
                DecoratedBox(
                  // Полка со стрелкой — одной лентой: видно, что ниши едут вместе.
                  decoration: BoxDecoration(
                    color: r == level.scrollRow ? Colors.amber.shade700 : null,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var col = 0; col < level.cols; col += 1) ...[
                      if (col > 0) SizedBox(width: GsLayout.shelfGap.toDouble()),
                      SizedBox(
                        width: lay.cellW.toDouble(),
                        height: lay.nicheH.toDouble(),
                        child: switch (_nicheAtPlace(r * level.cols + col)) {
                          final int i => Center(
                              child: _Niche(
                                motion: motion,
                                interactive: interactive,
                                index: i,
                                row: r,
                                board: board,
                                lay: lay,
                                shelf: shelf,
                                mixedCaps: mixedCaps,
                                hiddenLevel: level.hidden,
                                goal: level.goal,
                                obstacle: i < obstacles.length ? obstacles[i] : null,
                                frozen: frozenRow != null && r == frozenRow,
                                scrolls: r == level.scrollRow,
                                scrollTick: scrollTick,
                                covered: covered,
                                selection: selection,
                                canDrop: canDrop,
                                onPickItem: onPickItem,
                                onTapNiche: onTapNiche,
                                onDrop: onDrop,
                              ),
                            ),
                          _ => const SizedBox.shrink(),
                        },
                      ),
                    ],
                  ],
                )),
              ],
            ],
          ),
        );

        // Витрина (с L46) НАМЕРЕННО не влезает в поле: ряды растут, колонки нет,
        // товар при этом не ужимается ниже пола читаемости. Об этом говорит сама
        // раскладка (`scrolls`) — здесь только оборачиваем в прокрутку.
        final field = SizedBox(
          width: c.maxWidth,
          height: fieldHeight,
          child: lay.scrolls
              ? SingleChildScrollView(child: Center(child: cabinet))
              : Center(child: cabinet),
        );
        return motion == null ? field : GoodsMotionLayer(motion: motion!, child: field);
      },
    );
  }
}

class _Niche extends StatelessWidget {
  const _Niche({
    required this.index,
    required this.row,
    required this.board,
    required this.lay,
    required this.shelf,
    required this.mixedCaps,
    required this.hiddenLevel,
    required this.goal,
    required this.obstacle,
    required this.frozen,
    required this.covered,
    required this.selection,
    required this.canDrop,
    required this.onPickItem,
    required this.onTapNiche,
    required this.onDrop,
    this.motion,
    required this.interactive,
    required this.scrolls,
    required this.scrollTick,
  });

  final bool scrolls;
  final int scrollTick;

  final int index;
  final GoodsMotion? motion;
  final bool interactive;
  final int row;
  final GoodsBoard board;
  final GsLayout lay;
  final String shelf;
  final bool mixedCaps;
  final bool hiddenLevel;
  final Goal goal;
  final Obstacle? obstacle;
  final bool frozen;
  final Set<String> covered;
  final GoodsPick? selection;
  final bool Function(GoodsPick pick, int toCell) canDrop;
  final void Function(GoodsPick pick) onPickItem;
  final void Function(int cell) onTapNiche;
  final void Function(GoodsPick pick, int toCell) onDrop;

  @override
  Widget build(BuildContext context) {
    final cell = board.cells[index];
    final cap = board.capOf(index);
    final hint = interactive && selection != null && canDrop(selection!, index);
    final box = lay.itemBox(cap);
    final width = lay.nicheW(cap).toDouble();
    final back = board.back;
    final behind = back != null && index < back.length ? back[index].length : 0;
    final flagged = goal.kind == 'free' && goal.niches.contains(index);

    Widget content(bool active) {
        return Semantics(
          button: interactive,
          label: _label(cell, cap),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: interactive ? () => onTapNiche(index) : null,
            child: Container(
              key: ValueKey('niche-$index'),
              width: width,
              height: lay.nicheH.toDouble(),
              clipBehavior: Clip.hardEdge,   // тень товара не вылезает из ниши
              decoration: BoxDecoration(
                /*
                 * 🔴 ПЛИТКА ПОЛКИ — ТА, ЧТО РИСУЕТ ВЕБ СЕГОДНЯ, А НЕ ПЕРВАЯ
                 * НАЙДЕННАЯ ПОХОЖАЯ.
                 *
                 * 📍 Денис 24.09.2026 на живой сборке: «входит визуально 2 шт».
                 * Замер: в переносе лежал файл из `assets/images/goods/_styles/`
                 * — 160×160, просвет между стойками 62,5 % ширины. Ряд из трёх
                 * товаров занимает 110 px из 111, то есть стоял ПОВЕРХ стоек, и
                 * глазами это читается как «два влезло, третий не поместился».
                 * Веб давно рисует другой файл — `assets/images/shelves/`,
                 * 150×150, просвет 89 % (замер по восьми плиткам: 89–98 %).
                 *
                 * Я чуть не «починил» это растяжкой картинки на 1,6 — то есть
                 * подгонкой под сломанное данное. Правильный ответ был в том,
                 * чтобы взять ТЕКУЩИЙ файл: формула раскладки не виновата.
                 */
                color: const Color(0xFF6B4A2B),   // пока картинка грузится — не дыра цветом экрана
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: active
                      ? const Color(0xFF22C55E)
                      : hint
                          ? const Color(0xFFFBBF24)
                          : Colors.transparent,
                  width: active || hint ? 3 : 0,
                ),
              ),
              foregroundDecoration: frozen || obstacle != null
                  ? BoxDecoration(
                      color: (frozen ? const Color(0xFF38BDF8) : Colors.black).withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(4),
                    )
                  : null,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  // Полка во всю нишу. Растягивать её (как в первой попытке
                  // починки) не нужно: у ПРАВИЛЬНОЙ плитки просвет и так 89 %
                  // ширины — разбор в комментарии выше.
                  Positioned.fill(
                    child: Image.asset('assets/goods/niche-$shelf.webp', fit: BoxFit.fill),
                  ),
                  // За нишей второй ряд — видно ДО хода, а не после. Рисуем
                  // ПОЗАДИ товаров: значок поверх закрыл бы товар (та самая
                  // ошибка, что чинилась в сосудах шариков).
                  if (behind > 0)
                    Positioned(
                      top: 0,
                      child: Column(
                        children: [
                          Container(
                            width: width * 0.78,
                            height: 5,
                            decoration: const BoxDecoration(
                              color: Color(0x8CC8AA82),
                              borderRadius: BorderRadius.vertical(bottom: Radius.circular(4)),
                              border: Border(bottom: BorderSide(color: Color(0x731E1006))),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var k = 0; k < (behind > 4 ? 4 : behind); k += 1)
                                Container(
                                  width: 3,
                                  height: 3,
                                  margin: const EdgeInsets.symmetric(horizontal: 1),
                                  decoration: const BoxDecoration(
                                    color: Color(0xBFE8CDA8),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  _Belt(
                    tick: scrolls && obstacle == null ? scrollTick : 0,
                    child: _Stack(
                    stuck: board.stuck.contains(index),
                    motion: motion,
                    niche: index,
                    cell: cell,
                    box: box,
                    covered: covered,
                    hiddenLevel: hiddenLevel,
                    selection: selection,
                    enabled: interactive && obstacle == null && !frozen,
                    onPick: onPickItem,
                  )),
                  // Полка едет вправо после каждого хода — видно до первого из них.
                  if (scrolls && obstacle == null)
                    Positioned(
                      top: 2,
                      left: 3,
                      child: Icon(Icons.keyboard_double_arrow_right,
                          key: Key('goods-belt-$index'), size: 22, color: Colors.amberAccent),
                    ),
                  // Сколько влезет — видно до хода. Со смешанной ёмкостью ниши
                  // выглядят одинаково, и вместимость узнавалась бы угадайкой.
                  if (mixedCaps)
                    Positioned(
                      bottom: 3,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var k = 0; k < cap; k += 1)
                            Container(
                              width: 7,
                              height: 3,
                              margin: const EdgeInsets.symmetric(horizontal: 1.5),
                              decoration: BoxDecoration(
                                color: k < cell.length
                                    ? const Color(0xD9FFECBE)
                                    : const Color(0x4DFFFFFF),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                        ],
                      ),
                    ),
                  // Джокер виден ДО хода: он снимает правило укладки, и без метки
                  // об этом узнают единственным способом — попробовав.
                  if (board.isJoker(index))
                    const Positioned(
                      top: 2,
                      right: 4,
                      child: Text('★', style: TextStyle(fontSize: 11, height: 1.1, color: Color(0xE6FBBF24))),
                    ),
                  // Помеченная ниша цели «освободить»: без флажка цель превращается
                  // в загадку, какие именно ниши.
                  if (flagged)
                    const Positioned(
                      top: 3,
                      right: 3,
                      child: Icon(Icons.flag, size: 13, color: Color(0xFFF97316)),
                    ),
                  if (obstacle?.kind == 'blocked')
                    const Icon(Icons.lock, size: 22, color: Color(0xFFF8E3C4)),
                  if (obstacle?.kind == 'locked')
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.timer_outlined, size: 20, color: Color(0xFFF8E3C4)),
                        Text('${obstacle!.movesLeft}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, color: Color(0xFFF8E3C4))),
                      ],
                    ),
                  if (frozen && obstacle == null)
                    const Icon(Icons.ac_unit, size: 20, color: Color(0xFFE8F6FF)),
                ],
              ),
            ),
          ),
        );
    }

    return KeyedSubtree(
      key: motion?.niche(index),
      child: !interactive
          ? content(false)
          : DragTarget<GoodsPick>(
              onWillAcceptWithDetails: (d) => canDrop(d.data, index),
              onAcceptWithDetails: (d) => onDrop(d.data, index),
              builder: (_, candidate, _) => content(candidate.isNotEmpty),
            ),
    );
  }

  String _label(List<int> cell, int cap) {
    final name = '${L.t('a11yNiche')} ${index + 1}';
    if (obstacle?.kind == 'blocked') return '$name: ${L.t('a11yShelfBlocked')}';
    if (obstacle?.kind == 'locked') return '$name: ${L.t('a11yShelfOpensIn')} ${obstacle!.movesLeft}';
    if (frozen) return '$name: ${L.t('a11yShelfFrozen')}';
    if (cell.isEmpty) return '$name: ${L.f('a11yNicheRoom', {'c': '$cap'})}';
    return '$name: ${L.f('a11yNicheGoods', {'n': '${cell.length}', 'c': '$cap'})}';
  }
}

/// СТОПКА ТОВАРОВ В НИШЕ: внахлёст, передний поверх заднего.
///
/// 🔴 НАХЛЁСТ — НЕ УКРАШЕНИЕ, А РАЗМЕР. Встык три товара делят ширину ячейки на
/// три, внахлёст 0,3 — на 2,4: товар крупнее на четверть линейно и в полтора раза
/// по площади при той же нише. Ровно этим чинился отчёт «ужасно товары мелкие».
/// ⚠️ ПОРЯДОК НАЛОЖЕНИЯ ОБЯЗАТЕЛЕН: передний рисуется ПОВЕРХ заднего, иначе полка
/// растёт «из экрана к зрителю» и читается как сбой отрисовки. Выбранный поднят
/// над всеми: его рамку нельзя прятать под соседом ровно тогда, когда она нужна.
class _Stack extends StatelessWidget {
  const _Stack({
    required this.niche,
    required this.cell,
    required this.box,
    required this.covered,
    required this.hiddenLevel,
    required this.selection,
    required this.enabled,
    required this.onPick,
    this.motion,
    this.stuck = false,
  });

  final bool stuck;

  final int niche;
  final GoodsMotion? motion;
  final List<int> cell;
  final GsItemBox box;
  final Set<String> covered;
  final bool hiddenLevel;
  final GoodsPick? selection;
  final bool enabled;
  final void Function(GoodsPick pick) onPick;

  Widget _motionItem(int index, Widget child) {
    if (motion == null) return child;
    return AnimatedBuilder(animation: motion!, builder: (_, _) => Opacity(
      opacity: motion!.hiddenItem == '$niche:$index' ? 0 : 1,
      child: child,
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (cell.isEmpty) return const SizedBox.shrink();
    final step = (box.w - (box.w * GsLayout.overlap).round() + GsLayout.cellGap).toDouble();
    final rowW = box.w + (cell.length - 1) * step;
    final items = <Widget>[];
    for (var k = 0; k < cell.length; k += 1) {
      final selected = selection?.cell == niche && selection?.index == k;
      items.add(Positioned(
        left: k * step,
        bottom: selected ? 4 : 0,   // выбранный приподнят — как в вебе
        child: KeyedSubtree(key: motion?.item(niche, k), child: _motionItem(k, _Item(
          pick: GoodsPick(niche, k, cell[k]),
          box: box,
          covered: covered.contains('$niche:$k'),
          hiddenLevel: hiddenLevel,
          selected: selected,
          enabled: enabled,
          stuck: stuck && k == 0,
          animateSelection: motion?.enabled ?? false,
          onPick: onPick,
        ))),
      ));
    }
    // Первый товар рисуется последним, то есть поверх; выбранный — над всеми.
    final ordered = items.reversed.toList();
    final selIdx = selection?.cell == niche ? (selection?.index ?? -1) : -1;
    if (selIdx >= 0 && selIdx < cell.length) {
      final top = ordered.removeAt(cell.length - 1 - selIdx);
      ordered.add(top);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: SizedBox(
        width: rowW,
        height: box.h.toDouble() + 4,
        child: Stack(clipBehavior: Clip.none, children: ordered),
      ),
    );
  }
}

/// Товар на полке: его берут пальцем (перетаскивание) или тапом.
class _Item extends StatelessWidget {
  const _Item({
    required this.pick,
    required this.box,
    required this.covered,
    required this.hiddenLevel,
    required this.selected,
    required this.enabled,
    required this.onPick,
    this.animateSelection = false,
    this.stuck = false,
  });

  /// Приклеен: на касание отвечает, но не берётся и не тянется.
  final bool stuck;

  final GoodsPick pick;
  final bool animateSelection;
  final GsItemBox box;
  final bool covered;
  final bool hiddenLevel;
  final bool selected;
  final bool enabled;
  final void Function(GoodsPick pick) onPick;

  @override
  Widget build(BuildContext context) {
    final picture = Image.asset(
      'assets/goods/good${pick.type}.webp',
      width: box.w.toDouble(),
      height: box.h.toDouble() - 2,
      fit: BoxFit.contain,
    );
    final Widget face;
    if (!covered) {
      face = picture;
    } else if (hiddenLevel) {
      /*
       * «?» РЕЖИМА СКРЫТОЙ ИНФОРМАЦИИ — НЕ СИЛУЭТ. Силуэт оставляет форму, то
       * есть половину ответа (бутылку от мишки отличит и тень). Нарисуй его тут —
       * и режим тихо ослабнет до «накрытого товара» с восьмого уровня.
       */
      face = Container(
        width: box.w.toDouble(),
        height: box.h.toDouble() - 2,
        decoration: BoxDecoration(
          color: const Color(0x33231408),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x66E8CDA8)),
        ),
        alignment: Alignment.center,
        child: Text('?',
            style: TextStyle(
                fontSize: box.w * 0.55, fontWeight: FontWeight.w800, color: const Color(0xCCE8CDA8))),
      );
    } else {
      // НАКРЫТЫЙ ТОВАР: силуэт есть, что именно — не видно. Та же картинка с
      // нулевой яркостью: форма сохраняется, вид товара — нет.
      face = ColorFiltered(
        colorFilter: const ColorFilter.mode(Color(0xD1231408), BlendMode.srcATop),
        child: picture,
      );
    }

    final body = Container(
      key: ValueKey('item-${pick.cell}-${pick.index}'),
      width: box.w.toDouble(),
      height: box.h.toDouble(),
      alignment: Alignment.bottomCenter,
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFFFF2C2) : null,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: selected ? const Color(0xFFF7971E) : Colors.transparent,
          width: 2,
        ),
      ),
      child: stuck ? _Glued(key: Key('goods-stuck-${pick.cell}'), child: face) : selected && animateSelection
          ? face.animate().scale(begin: const Offset(1, 1), end: const Offset(1.06, 1.06), duration: 120.ms)
              .shake(rotation: .035, duration: 180.ms, hz: 2)
          : face,
    );

    if (!enabled) return body;
    if (stuck) return GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onPick(pick), child: body);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onPick(pick),
      child: Draggable<GoodsPick>(
        data: pick,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: Transform.translate(
          offset: Offset(-box.w / 2, -box.h / 2),
          child: Opacity(opacity: 0.9, child: body),
        ),
        // Товар в руке на полке гаснет: две копии одного товара читаются как сбой.
        childWhenDragging: Opacity(opacity: 0.2, child: body),
        child: body,
      ),
    );
  }
}

/// Липкий товар: янтарная лужица под ним и кнопка-гвоздик сверху.
class _Glued extends StatelessWidget {
  const _Glued({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        alignment: Alignment.bottomCenter,
        children: [
          FractionallySizedBox(
            widthFactor: 1,
            heightFactor: 0.3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.amber.shade700.withValues(alpha: 0.9),
                borderRadius: const BorderRadius.vertical(top: Radius.elliptical(40, 24), bottom: Radius.circular(5)),
              ),
            ),
          ),
          child,
          const Positioned(
            top: 0,
            left: 0,
            child: Icon(Icons.push_pin, size: 18, color: Colors.amberAccent),
          ),
        ],
      );
}

/// Въезд содержимого слева, когда полка со стрелкой сдвинулась. Край ниши его обрезает.
class _Belt extends StatelessWidget {
  const _Belt({required this.tick, required this.child});
  final int tick;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (tick == 0 || MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey('goods-belt-tick-$tick'),
      tween: Tween(begin: -1, end: 0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (_, x, child) => FractionalTranslation(translation: Offset(x, 0), child: child),
      child: child,
    );
  }
}
