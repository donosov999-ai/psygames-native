import 'dart:math' as math;

import 'package:flutter/gestures.dart'
    show DeviceGestureSettings, DragStartBehavior;
import 'package:flutter/material.dart';
import '../../shell/board_tile_style.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../shell/direction_pad.dart';
import '../../shell/game_play_surface.dart';
import 'geometry.dart';
import 'session.dart';
import 'strings.dart';
import 'types.dart';

/// Цвета игры — те же, что у веб-версии (`GRADIENT` в `frontend/app/games/navigator.tsx`).
const navigatorGradient = [Color(0xFF2563EB), Color(0xFF14B8A6)];

/// Пол стороны клетки: ниже номера на карте не читаются (замер веба 16.09.2026). На мелких окнах
/// и старших сетках пол честно даёт прокрутку, а не нечитаемую карту.
const navigatorMinCell = 28.0;

/// Подпись поверх заливки — по яркости САМОЙ заливки. Один цвет на оба конца градиента не
/// проходит: белый на бирюзовом конце и чёрный на синем оба ниже нормы контраста.
Color navigatorOn(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.dark
    ? Colors.white
    : Colors.black;

/// Глифы кнопок ответа — те же, что у веба; ими же подписан ответ в разборе.
const navigatorDirectionGlyphs = {
  Cardinal.north: '↑',
  Cardinal.east: '→',
  Cardinal.south: '↓',
  Cardinal.west: '←',
};
const navigatorTurnGlyphs = {
  Turn.left: '↰',
  Turn.straight: '↑',
  Turn.right: '↱',
};
const navigatorHomeGlyphs = {
  HomeSector.north: '↑',
  HomeSector.northEast: '↗',
  HomeSector.east: '→',
  HomeSector.southEast: '↘',
  HomeSector.south: '↓',
  HomeSector.southWest: '↙',
  HomeSector.west: '←',
  HomeSector.northWest: '↖',
};

String _landmarkGlyph(String symbol) => switch (symbol) {
  'diamond' => '◆',
  'circle' => '●',
  'triangle' => '▲',
  'star' => '✦',
  _ => '■',
};

/// Клавиши, на которые партия отвечает, — те же, что у веба (`keyMap` в `NavigatorGame.tsx`):
/// стрелки, WASD, пробел на «прямо», цифры 1–9 без 5 на восемь сторон, P — пауза, R — заново.
/// Имя клавиши — как у `KeyboardEvent.key` в вебе: так его понимает ядро (`handleNavigatorKey`).
String? navigatorKeyName(KeyEvent event) {
  final logical = event.logicalKey;
  if (logical == LogicalKeyboardKey.arrowUp) return 'ArrowUp';
  if (logical == LogicalKeyboardKey.arrowDown) return 'ArrowDown';
  if (logical == LogicalKeyboardKey.arrowLeft) return 'ArrowLeft';
  if (logical == LogicalKeyboardKey.arrowRight) return 'ArrowRight';
  final char = event.character?.toLowerCase();
  const accepted = {
    'w',
    'a',
    's',
    'd',
    ' ',
    '1',
    '2',
    '3',
    '4',
    '6',
    '7',
    '8',
    '9',
    'p',
    'r',
  };
  return char != null && accepted.contains(char) ? char : null;
}

/// КАРТА: клетки сетки в экранном повороте, маршрут или текущая позиция, ориентиры.
class NavigatorMap extends StatelessWidget {
  const NavigatorMap({
    super.key,
    required this.session,
    required this.strings,
    required this.side,
    required this.showRoute,
    required this.showCurrent,
  });

  final NavigatorSession session;
  final NavigatorStrings strings;
  final double side;
  final bool showRoute;
  final bool showCurrent;

  @override
  Widget build(BuildContext context) {
    final tile = BoardTileStyle.of(context);
    final board = tile.colors;
    final round = session.round;
    final n = round.gridSize;
    final cell = side / n;
    // Первый индекс, как `findIndex` в вебе.
    final routeIndex = <String, int>{};
    for (var i = 0; i < round.route.length; i++) {
      routeIndex.putIfAbsent(cellKey(round.route[i]), () => i);
    }
    final landmarkIndex = <String, int>{};
    for (var i = 0; i < round.landmarks.length; i++) {
      landmarkIndex.putIfAbsent(cellKey(round.landmarks[i].cell), () => i);
    }
    final branches = {for (final b in round.falseBranches) cellKey(b.to)};
    final current = cellKey(session.currentCell);
    final label =
        '${strings.mode(round.mode)}. ${strings.fill('grid', {'size': n, 'steps': round.routeSteps})}.';

    final cells = <Widget>[];
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final logical = GridCell(x, y);
        final key = cellKey(logical);
        final visual = rotateCell(logical, n, round.mapRotation);
        final ri = routeIndex[key];
        final li = landmarkIndex[key];
        final onRoute = showRoute && ri != null;
        final isCurrent = showCurrent && key == current;
        final isStart = ri == 0;
        final isFinish = ri == round.routeSteps;
        final selected = onRoute || isCurrent;
        final background = branches.contains(key) && !selected
            ? board.cellAlt
            : tile.fill(selected: selected);
        final ink = board.onCell;
        final gap = math.min(BoardTileStyle.gap, cell * .09);
        cells.add(
          Positioned(
            key: Key('nav-cell-$x-$y'),
            left: visual.x * cell + gap / 2,
            top: visual.y * cell + gap / 2,
            width: cell - gap,
            height: cell - gap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(BoardTileStyle.radius),
                border: Border.fromBorderSide(tile.edge(selected: selected)),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (onRoute)
                    Semantics(
                      label: isStart
                          ? strings.t('startCell')
                          : isFinish
                          ? strings.t('finishCell')
                          : strings.fill('routeCell', {'index': ri}),
                      child: ExcludeSemantics(
                        child: Text(
                          isStart
                              ? 'S'
                              : isFinish
                              ? 'H'
                              : '$ri',
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.25,
                            fontWeight: FontWeight.w900,
                            color: ink,
                          ),
                        ),
                      ),
                    )
                  else if (isCurrent)
                    Semantics(
                      label: strings.t('currentCell'),
                      child: ExcludeSemantics(
                        child: Text(
                          '●',
                          style: TextStyle(
                            fontSize: 20,
                            height: 1.2,
                            fontWeight: FontWeight.w900,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                  if (li != null)
                    Positioned(
                      right: 3,
                      bottom: 1,
                      child: Semantics(
                        label: strings.fill('landmark', {'index': li + 1}),
                        child: ExcludeSemantics(
                          child: Text(
                            _landmarkGlyph(round.landmarks[li].symbol),
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.15,
                              fontWeight: FontWeight.w900,
                              color: isCurrent || onRoute
                                  ? ink
                                  : navigatorGradient[0],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      }
    }
    return Semantics(
      label: label,
      image: true,
      child: Container(
        key: const Key('nav-map'),
        width: side,
        height: side,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Stack(children: cells),
      ),
    );
  }
}

/// Поле для свайпа: подпись вопроса и подсказка. Свайп считается от касания до отпускания —
/// как `PanResponder` веба, который отдаёт полный сдвиг жеста.
class NavigatorSwipeSurface extends StatefulWidget {
  const NavigatorSwipeSurface({
    super.key,
    required this.label,
    required this.hint,
    required this.onSwipe,
    this.compact = false,
    this.child,
    this.surfaceKey = const Key('nav-swipe'),
  });

  final String label;
  final String hint;
  final void Function(double dx, double dy) onSwipe;
  final Widget? child;
  final Key surfaceKey;

  /// Низкое поле (360×640): ниже и мельче — иначе ответ уходит за край.
  final bool compact;

  @override
  State<NavigatorSwipeSurface> createState() => _NavigatorSwipeSurfaceState();
}

class _NavigatorSwipeSurfaceState extends State<NavigatorSwipeSurface> {
  Offset _travel = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final board = GamePlaySurface.boardOf(context);
    // 🔴 ЖЕСТ БЕРЁТСЯ С 12 ТОЧЕК, КАК У ВЕБА (`onMoveShouldSetPanResponder: hypot >= 12`). У Flutter
    // протяжка по умолчанию начинается с 36 точек, а засчитывает ядро с 24: свайп в 24–36 точек в
    // вебе — ответ, здесь пропал бы молча. И вертикальный свайп перехватила бы прокрутка поля — её
    // порог 18. Порог протяжки — удвоенный `touchSlop`, поэтому 6.
    return MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(gestureSettings: const DeviceGestureSettings(touchSlop: 6)),
      child: Semantics(
        label: '${widget.label}. ${widget.hint}',
        child: GestureDetector(
          key: widget.surfaceKey,
          behavior: HitTestBehavior.opaque,
          // Сдвиг — от точки КАСАНИЯ, как `gesture.dx` у `PanResponder` веба. По умолчанию жест
          // отсчитывается от места, где он выиграл спор жестов, и первые 18 точек пропадают:
          // свайп в 30 точек засчитался бы как 12 и ушёл бы под порог 24.
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (_) => _travel = Offset.zero,
          onPanUpdate: (d) => _travel += d.delta,
          onPanEnd: (_) => widget.onSwipe(_travel.dx, _travel.dy),
          onPanCancel: () => _travel = Offset.zero,
          child: widget.child ?? Container(
            constraints: BoxConstraints(minHeight: widget.compact ? 64 : 96),
            padding: EdgeInsets.all(widget.compact ? 8 : 14),
            decoration: BoxDecoration(
              color: board.cell,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: board.boardLine),
            ),
            child: ExcludeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: widget.compact ? 14 : 17,
                      height: 1.3,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(height: widget.compact ? 2 : 5),
                  Text(
                    widget.hint,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: widget.compact ? 12 : 13,
                      height: widget.compact ? 1.25 : 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The compass/route uses the shared physical pad; relative turns keep a row.
class NavigatorChoices extends StatelessWidget {
  const NavigatorChoices({
    super.key,
    required this.session,
    required this.strings,
    required this.onAnswer,
    this.compact = false,
  });

  final NavigatorSession session;
  final NavigatorStrings strings;
  final void Function(Object answer) onAnswer;

  /// Низкое поле: по четыре кнопки в ряд. У веба основа кнопки не уже 82 точек, и на ширине 344
  /// в ряд входят три — восемь сторон «Домой» встают в три ряда и на 360×640 уходят за край.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final round = session.round;
    const positions = {
      'north': PadDirection.up,
      'south': PadDirection.down,
      'west': PadDirection.left,
      'east': PadDirection.right,
      'north-west': PadDirection.upLeft,
      'north-east': PadDirection.upRight,
      'south-west': PadDirection.downLeft,
      'south-east': PadDirection.downRight,
    };
    final items = <({String id, String glyph, String label, Object value})>[
      if (round.mode == NavigatorMode.routeRecall)
        for (final d in Cardinal.values)
          (
            id: d.wire,
            glyph: navigatorDirectionGlyphs[d]!,
            label: strings.direction(d),
            value: d,
          ),
      if (round.mode == NavigatorMode.turnSequence)
        for (final t in Turn.values)
          (
            id: t.wire,
            glyph: navigatorTurnGlyphs[t]!,
            label: strings.turn(t),
            value: t,
          ),
      if (round.mode == NavigatorMode.homeDirection)
        for (final h in HomeSector.values)
          (
            id: h.wire,
            glyph: navigatorHomeGlyphs[h]!,
            label: strings.home(h),
            value: h,
          ),
    ];
    if (round.mode != NavigatorMode.turnSequence) {
      return DirectionPad(slots: {
        for (final item in items)
          positions[item.id]!: DirectionPadAction(
            key: Key('nav-choice-${item.id}'),
            label: item.label,
            onPressed: () => onAnswer(item.value),
          ),
      });
    }
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 8.0;
        final basis = compact ? math.min(82.0, (c.maxWidth - 3 * gap) / 4) : math.max(82.0, c.maxWidth * 0.21);
        final perRow = math.max(
          1,
          math.min(items.length, ((c.maxWidth + gap) / (basis + gap)).floor()),
        );
        final rows = <Widget>[];
        for (var i = 0; i < items.length; i += perRow) {
          final row = items.sublist(i, math.min(items.length, i + perRow));
          if (rows.isNotEmpty) rows.add(const SizedBox(height: gap));
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = 0; j < row.length; j++) ...[
                    if (j > 0) const SizedBox(width: gap),
                    Expanded(
                      child: _ChoiceButton(
                        key: Key('nav-choice-${row[j].id}'),
                        glyph: row[j].glyph,
                        label: row[j].label,
                        onPressed: () => onAnswer(row[j].value),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(mainAxisSize: MainAxisSize.min, children: rows);
      },
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    super.key,
    required this.glyph,
    required this.label,
    required this.onPressed,
  });

  final String glyph;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: ExcludeSemantics(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      glyph,
                      style: const TextStyle(
                        fontSize: 25,
                        height: 1.16,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.27,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Показ поворотов в режиме «Повороты»: куда смотришь на старте и цепочка лево/прямо/право.
class NavigatorTurnStudy extends StatelessWidget {
  const NavigatorTurnStudy({
    super.key,
    required this.session,
    required this.strings,
    this.compact = false,
  });

  final NavigatorSession session;
  final NavigatorStrings strings;

  /// Низкое поле: карточки мельче — пятнадцать поворотов старших ступеней встают в три ряда, а не в
  /// четыре, и изучение не уходит за край (замер 30.09.2026, 360×640: +33 точки на 32-й ступени).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final round = session.round;
    final ink = navigatorOn(navigatorGradient[0]);
    return Container(
      key: const Key('nav-turn-study'),
      padding: EdgeInsets.all(compact ? 12 : 18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Text(
            '${strings.direction(round.startingFacing)} ${navigatorDirectionGlyphs[round.startingFacing]}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.4,
              fontWeight: FontWeight.w800,
              color: scheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: compact ? 8 : 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: compact ? 6 : 8,
            runSpacing: compact ? 6 : 8,
            children: [
              for (var i = 0; i < round.turns.length; i++)
                Semantics(
                  label: '${i + 1}. ${strings.turn(round.turns[i])}',
                  child: ExcludeSemantics(
                    child: Container(
                      width: compact ? 50 : 62,
                      constraints: BoxConstraints(minHeight: compact ? 56 : 70),
                      decoration: BoxDecoration(
                        color: navigatorGradient[0],
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            navigatorTurnGlyphs[round.turns[i]]!,
                            style: TextStyle(
                              fontSize: compact ? 24 : 30,
                              height: 1.13,
                              fontWeight: FontWeight.w900,
                              color: ink,
                            ),
                          ),
                          Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.27,
                              fontWeight: FontWeight.w800,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Заглушка вместо карты, когда на уровне карта в ответе спрятана. Одной строкой, а не карточкой
/// в 150 точек, как в вебе: на 360×640 карточка вместе со свайпом и восемью кнопками сторон
/// выталкивала ответ за край поля (замер 30.09.2026: до 282 точек прокрутки).
class NavigatorHiddenMap extends StatelessWidget {
  const NavigatorHiddenMap({super.key, required this.strings});

  final NavigatorStrings strings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('nav-hidden-map'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const ExcludeSemantics(
            child: Text(
              '⌖',
              style: TextStyle(
                fontSize: 22,
                height: 1.1,
                fontWeight: FontWeight.w900,
                color: Color(0xFF2563EB),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              strings.t('mapHidden'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.35,
                fontWeight: FontWeight.w800,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// РАСКЛАДКА ПАРТИИ сверху вниз: шапка, строка хода, карта, органы ответа.
///
/// 🔴 СТОРОНА КАРТЫ СЧИТАЕТСЯ В ТОМ ЖЕ ПРОХОДЕ, ЧТО И ВСЁ ПРОЧЕЕ. Веб меряет высоту прочего ПОСЛЕ
/// кадра и перерисовывает, поэтому его первый кадр идёт по запасным константам. Здесь шапка,
/// строка хода и органы ответа раскладываются первыми, их высоты известны сразу, и карте
/// достаётся остаток поля: `min(ширины, max(пола, поле − прочее))` — формула веба (`сторонаКарты`).
///
/// 🔴 ПРОЧЕЕ ОДНО И ТО ЖЕ ПРИ ИЗУЧЕНИИ И ПРИ ОТВЕТЕ, ГДЕ КАРТА ЕСТЬ В ОБЕИХ ФАЗАХ, — это обязанность
/// вызывающего: там в фазе изучения органы ответа стоят невидимыми, но с размером. Правило
/// веба 16.09.2026: карта обязана быть одной и той же в запоминании и в ответе, иначе меняется
/// сама задача.
class NavigatorPlayLayout extends MultiChildRenderObjectWidget {
  NavigatorPlayLayout({
    super.key,
    required this.fieldHeight,
    required this.widthLimit,
    required this.minSide,
    required this.squareMap,
    this.gap = 10,
    required Widget header,
    required Widget progress,
    required Widget map,
    required Widget bottom,
  }) : super(children: [header, progress, map, bottom]);

  final double fieldHeight;

  /// Предел ширины карты — у веба `min(600, max(220, ширина − 24))`.
  final double widthLimit;

  /// Пол стороны карты: `сетка × 28`.
  final double minSide;

  /// Карта в третьем слоте квадратная (карта сетки), а не карточка (повороты, скрытая карта).
  final bool squareMap;

  /// Зазор между слотами; на низком поле меньше.
  final double gap;

  @override
  RenderNavigatorPlayLayout createRenderObject(BuildContext context) =>
      RenderNavigatorPlayLayout(
        fieldHeight: fieldHeight,
        widthLimit: widthLimit,
        minSide: minSide,
        squareMap: squareMap,
        gap: gap,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderNavigatorPlayLayout renderObject,
  ) {
    renderObject
      ..fieldHeight = fieldHeight
      ..widthLimit = widthLimit
      ..minSide = minSide
      ..squareMap = squareMap
      ..gap = gap;
  }
}

class _PlayParentData extends ContainerBoxParentData<RenderBox> {}

class RenderNavigatorPlayLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PlayParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PlayParentData> {
  RenderNavigatorPlayLayout({
    required double fieldHeight,
    required double widthLimit,
    required double minSide,
    required bool squareMap,
    double gap = 10,
    // ignore: prefer_initializing_formals — поля приватные, а параметры именованные
  }) : _fieldHeight = fieldHeight,
       _widthLimit = widthLimit, // ignore: prefer_initializing_formals
       _minSide = minSide, // ignore: prefer_initializing_formals
       _squareMap = squareMap, // ignore: prefer_initializing_formals
       _gap = gap; // ignore: prefer_initializing_formals

  static const double padding = 8;

  double _gap;
  double get gap => _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  double _fieldHeight;
  set fieldHeight(double v) {
    if (v == _fieldHeight) return;
    _fieldHeight = v;
    markNeedsLayout();
  }

  double _widthLimit;
  set widthLimit(double v) {
    if (v == _widthLimit) return;
    _widthLimit = v;
    markNeedsLayout();
  }

  double _minSide;
  set minSide(double v) {
    if (v == _minSide) return;
    _minSide = v;
    markNeedsLayout();
  }

  bool _squareMap;
  set squareMap(bool v) {
    if (v == _squareMap) return;
    _squareMap = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PlayParentData) {
      child.parentData = _PlayParentData();
    }
  }

  List<RenderBox> get _kids {
    final out = <RenderBox>[];
    var child = firstChild;
    while (child != null) {
      out.add(child);
      child = childAfter(child);
    }
    return out;
  }

  /// Одна формула для настоящей и для «сухой» раскладки: иначе они разъедутся молча.
  Size _layout(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints c) lay, [
    void Function(RenderBox child, Offset at)? place,
  ]) {
    final kids = _kids;
    assert(kids.length == 4, 'раскладка партии ждёт ровно четыре слота');
    final width = constraints.maxWidth;
    final inner = math.max(0.0, width - 2 * padding);
    final row = BoxConstraints(minWidth: inner, maxWidth: inner);
    final header = lay(kids[0], row);
    final progress = lay(kids[1], row);
    final bottom = lay(kids[3], row);
    final other =
        2 * padding + header.height + progress.height + bottom.height + 3 * gap;
    final side = math.min(
      math.min(_widthLimit, inner),
      math.max(_minSide, _fieldHeight - other),
    );
    final map = lay(
      kids[2],
      _squareMap ? BoxConstraints.tight(Size(side, side)) : row,
    );
    if (place != null) {
      var y = padding;
      place(kids[0], Offset(padding, y));
      y += header.height + gap;
      place(kids[1], Offset(padding, y));
      y += progress.height + gap;
      place(kids[2], Offset(padding + (inner - map.width) / 2, y));
      y += map.height + gap;
      place(kids[3], Offset(padding, y));
    }
    final total = other + map.height;
    return constraints.constrain(Size(width, math.max(_fieldHeight, total)));
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _layout(constraints, (child, c) => child.getDryLayout(c));

  @override
  void performLayout() {
    size = _layout(constraints, (child, c) {
      child.layout(c, parentUsesSize: true);
      return child.size;
    }, (child, at) => (child.parentData! as _PlayParentData).offset = at);
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
