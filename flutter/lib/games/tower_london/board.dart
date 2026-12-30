import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'model.dart';
import '../../shell/game_colors.dart';
import '../../shell/l10n.dart';

/// Цвета шаров. ⚠️ Вторая опора рядом с цветом — БУКВА на шаре: шары
/// различаются оттенком, и при дальтонизме красный с зелёным сходятся.
///
/// 🔴 СЕМЬ, А НЕ ЧЕТЫРЕ — И ТРИ ПОСЛЕДНИХ ВЫБРАНЫ ЗАМЕРОМ, А НЕ НА ГЛАЗ.
/// Лестница доходит до шести шаров (`tool/export_tol_levels.dart`): у
/// конфигурации 4-4-3 диаметр 16 ходов против 14 у четырёх шаров. Пятый и
/// шестой цвет подбирались по ΔE76 между ТЁМНЫМИ оттенками всех пар:
///   фиолет+оранжевый — мин ΔE 21,9 (Y-O): оранжевый слишком близок к янтарю;
///   фиолет+бирюза    — мин ΔE 34,4 (B-P): фиолетовый близок к синему;
///   МАДЖЕНТА+БИРЮЗА  — мин ΔE 41,3, и узкое место это пара R-Y, которая в игре
///                      УЖЕ ЕСТЬ. То есть новая пара не становится слабым звеном.
/// Буквы взяты по цвету (M — magenta, C — cyan), чтобы подпись на шаре не врала.
///
/// 🔴 СЕДЬМОЙ (`P`, розовый #DB2777) — 25.09.2026, вместе с семишаровыми
/// ступенями (решение Дениса «растить дальше новой осью»; предел плана у
/// конфигурации 4-4-3 с семью шарами — 21 ход против 16 у шести).
/// Замер ΔE76 тёмных оттенков, двенадцать кандидатов, у каждого взято
/// МИНИМАЛЬНОЕ расстояние до шести нынешних:
///   розовый #DB2777 — 46,5 (узкое место P-R)   ← взят
///   фуксия  #9D174D — 46,2 · коричневый #78350F — 42,2
///   изумруд #047857 — 34,4 · тёмно-синий #1E3A8A — 34,2 · фиолет #7C3AED — 31,8
///   грифель #475569 — 31,0 · лайм #65A30D — 28,1 · бирюзово-зелёный #0F766E — 26,9
///   оранжевый #EA580C — 21,9 · индиго #4338CA — 21,0 · тёмный янтарь #B45309 — 17,9
/// ⚠️ Критерий не «побольше», а «НЕ СТАНОВИТСЯ УЗКИМ МЕСТОМ»: нынешний минимум
/// среди шести — пара R-Y, 41,3. Розовый (46,5), фуксия (46,2) и коричневый
/// (42,2) его проходят, остальные девять сделали бы слабым звеном СЕБЯ.
///
/// ВОСЬМОЙ (`N`, коричневый #5B2C0A) — 24.12.2026, вместе с восьмишаровыми ступенями. Тот же
/// критерий: до ближайшего из семи (янтарь Y) ΔE76 52,7 — слабым местом не становится.
/// Отклонены: сине-серый #475569 (31,0), серый #6B7280 (28,2), тёмно-синий #1E3A8A (34,2).
const Map<String, List<Color>> ballColors = {
  'R': [Color(0xFFFCA5A5), Color(0xFFDC2626)],
  'G': [Color(0xFF86EFAC), Color(0xFF16A34A)],
  'B': [Color(0xFF93C5FD), Color(0xFF2563EB)],
  'Y': [Color(0xFFFDE68A), Color(0xFFD97706)],
  'M': [Color(0xFFF0ABFC), Color(0xFFA21CAF)],
  'C': [Color(0xFF67E8F9), Color(0xFF0891B2)],
  'P': [Color(0xFFF9A8D4), Color(0xFFDB2777)],
  'N': [Color(0xFFB98A6A), Color(0xFF5B2C0A)],
};

/// ПОЛЕ «ЛОНДОНСКОЙ БАШНИ»: сверху мелко цель, в центре рабочие стержни.
///
/// 🔴 ЦЕЛЬ ВИДНА ВСЁ ВРЕМЯ, А НЕ «в справке». Игра на планирование: держать
/// положение-цель в голове — это другая задача (на память), и она мерила бы не
/// то. Поэтому цель нарисована рядом, маленькой копией.
class TolBoard extends StatelessWidget {
  const TolBoard({
    super.key,
    required this.state,
    required this.goal,
    required this.fieldHeight,
    required this.selected,
    this.onTapPeg,
    this.onDrop,
  });

  final TolState state;
  final TolState goal;
  final double fieldHeight;
  final int? selected;
  final void Function(int peg)? onTapPeg;
  final void Function(int from, int to)? onDrop;

  /// Шаг шаров образца: шар 32 и зазор 2.
  static const double _goalPitch = 34;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        /*
         * 🔴 РАБОЧАЯ ДОСКА — В ЦЕНТРЕ, ОБРАЗЕЦ — МЕЛКО НАД НЕЙ (отзыв b7bce17c,
         * 11.10.2026: «подними в центр что решаем и пример мелко под ним или над
         * ним»). Раньше образец стоял слева на треть ширины, обе доски жались к
         * низу поля, а над ними пустовало две трети экрана. Теперь образец —
         * сверху посередине и вдвое уже рабочей доски, рабочая — в центре
         * оставшегося места. Порядок стержней один и тот же — сравнивать сверху
         * вниз так же легко, как раньше слева направо.
         */
        // Шар образца не мельче 32 (GAME_STANDARDS, правило 23), рабочий крупнее.
        final tallest = goal.caps.reduce((a, b) => a > b ? a : b);
        final n = goal.pegs.length;
        final boardW = c.maxWidth < 560 ? c.maxWidth : 560.0;
        // Подпись «Цель» растёт вместе с крупным шрифтом, шары от этого не мельчают.
        final caption = MediaQuery.textScalerOf(context).scale(12) * 1.5 + 4;
        final wanted = _goalPitch * tallest + 14 + caption;
        final least = 40.0 * tallest + 14;
        // В маленьком предпросмотре входа образец остаётся долей высоты.
        final preview = fieldHeight < wanted + 12 + least;
        final goalH = preview ? (fieldHeight * 0.18).clamp(56.0, 110.0) : wanted;
        final goalW = preview
            ? (boardW * 0.5).clamp(110.0, 260.0)
            : n * (_goalPitch + 14) + 8 * (n + 1);
        // Рабочая доска не ниже середины больше чем на 40 (UI_LAYOUT_RULES, ДОПУСК).
        final free = fieldHeight - goalH - 12;
        final boardH = preview
            ? free
            : math.min(free, math.max(least, free - goalH - 12 + 80));
        return SizedBox(
          width: c.maxWidth,
          height: fieldHeight,
          child: Column(
            children: [
              SizedBox(
                key: const ValueKey('tol-goal-panel'),
                height: goalH,
                // Крупный шрифт растит подпись «Цель» — образец ужимается, а не
                // вылезает из своей полосы (проба tower_london_layout_test, ×1,6).
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: goalW,
                    child: _Pegs(
                      state: goal,
                      // Подпись «Цель» берёт строку над стержнями — её место вычитаем.
                      height: preview ? goalH - 18 : _goalPitch * tallest + 26,
                      width: goalW,
                      title: L.t('goalLabel'),
                      maxBall: preview ? 24 : _goalPitch,
                      interactive: false,
                      prefix: 'goal',
                      selected: null,
                      onTapPeg: (_) {},
                      onDrop: (_, _) {},
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                key: const ValueKey('tol-work-panel'),
                height: boardH,
                child: Center(
                  child: SizedBox(
                    width: boardW,
                    child: _Pegs(
                      state: state,
                      height: boardH,
                      width: boardW,
                      title: null,
                      maxBall: 64,
                      interactive: onTapPeg != null && onDrop != null,
                      prefix: 'peg',
                      selected: selected,
                      onTapPeg: onTapPeg ?? (_) {},
                      onDrop: onDrop ?? (_, _) {},
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Pegs extends StatelessWidget {
  const _Pegs({
    required this.state,
    required this.height,
    required this.width,
    required this.title,
    required this.maxBall,
    required this.interactive,
    required this.prefix,
    required this.selected,
    required this.onTapPeg,
    required this.onDrop,
  });

  final TolState state;
  final double height;
  final double width;
  final String? title;

  /// Потолок шара: образец мельче (34), рабочая доска крупная (64).
  final double maxBall;
  final bool interactive;
  final String prefix;
  final int? selected;
  final void Function(int peg) onTapPeg;
  final void Function(int from, int to) onDrop;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final n = state.pegs.length;
    final pegW = (width - 8 * (n + 1)) / n;
    final tallest = state.caps.reduce((a, b) => a > b ? a : b);
    // Шар считается от МЕСТА: и по ширине стержня, и по высоте самого высокого.
    final ball = (pegW * 0.78 < (height - 26) / tallest ? pegW * 0.78 : (height - 26) / tallest)
        .clamp(12.0, maxBall);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(title!, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          ),
        SizedBox(
          height: ball * tallest + 14,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < n; i += 1)
                _Peg(
                  index: i,
                  state: state,
                  pegW: pegW,
                  ball: ball.toDouble(),
                  interactive: interactive,
                  selected: selected == i,
                  prefix: prefix,
                  onTapPeg: onTapPeg,
                  onDrop: onDrop,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Peg extends StatelessWidget {
  const _Peg({
    required this.index,
    required this.state,
    required this.pegW,
    required this.ball,
    required this.interactive,
    required this.selected,
    required this.prefix,
    required this.onTapPeg,
    required this.onDrop,
  });

  final int index;
  final TolState state;
  final double pegW;
  final double ball;
  final bool interactive;
  final bool selected;
  final String prefix;
  final void Function(int peg) onTapPeg;
  final void Function(int from, int to) onDrop;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final peg = state.pegs[index];
    final cap = state.caps[index];

    Widget column(bool active) => Container(
          key: ValueKey('$prefix-$index'),
          width: pegW,
          height: ball * state.caps.reduce((a, b) => a > b ? a : b) + 14,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active
                  ? GameColors.of(context).correct
                  : selected
                      ? GameColors.of(context).selected
                      : Colors.transparent,
              width: active || selected ? 2 : 0,
            ),
          ),
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // Стержень ровно на свою вместимость: ВИДНО, сколько шаров влезет,
              // ещё до хода — иначе «не кладётся» читается как поломка.
              Positioned(
                bottom: 6,
                child: Container(
                  width: 5,
                  height: ball * cap,
                  decoration: BoxDecoration(
                    color: scheme.onSurface.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                child: Container(
                  width: pegW - 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: scheme.onSurface.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              for (var k = 0; k < peg.length; k += 1)
                Positioned(
                  bottom: 6 + k * ball,
                  child: _Ball(
                    color: peg[k],
                    size: ball - 2,
                    peg: index,
                    prefix: prefix,
                    draggable: interactive && k == peg.length - 1,
                  ),
                ),
            ],
          ),
        );

    if (!interactive) return column(false);

    return DragTarget<int>(
      onWillAcceptWithDetails: (d) => state.canMove(d.data, index),
      onAcceptWithDetails: (d) => onDrop(d.data, index),
      builder: (context, candidate, rejected) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTapPeg(index),
        child: Semantics(
          button: true,
          selected: selected,
          label: peg.isEmpty
              ? '${L.t('a11yPeg')} ${index + 1}: ${L.t('a11yEmpty')}, ${L.f('a11yPegRoom', {'c': '$cap'})}'
              : '${L.t('a11yPeg')} ${index + 1}: ${peg.join(' ')}, ${L.f('a11yPegRoom', {'c': '$cap'})}',
          child: column(candidate.isNotEmpty),
        ),
      ),
    );
  }
}

class _Ball extends StatelessWidget {
  const _Ball({
    required this.color,
    required this.size,
    required this.peg,
    required this.prefix,
    required this.draggable,
  });

  final String color;
  final double size;
  final int peg;
  final String prefix;
  final bool draggable;

  @override
  Widget build(BuildContext context) {
    final grad = ballColors[color] ?? ballColors['R']!;
    final body = Container(
      key: ValueKey('$prefix-ball-$peg-$color'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: grad, begin: Alignment.topLeft, end: Alignment.bottomRight),
        border: Border.all(color: Colors.black.withValues(alpha: 0.15)),
      ),
      alignment: Alignment.center,
      child: FittedBox(
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Text(color,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
        ),
      ),
    );
    if (!draggable) return body;
    return Draggable<int>(
      data: peg,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Transform.translate(
        offset: Offset(-size / 2, -size / 2),
        child: Opacity(opacity: 0.9, child: body),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: body),
      child: body,
    );
  }
}
