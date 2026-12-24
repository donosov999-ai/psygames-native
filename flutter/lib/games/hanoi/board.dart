import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import 'model.dart';
import 'puzzle.dart';
import '../../shell/l10n.dart';

/// ПОЛЕ «ХАНОЙСКОЙ БАШНИ»: стержни, диски, два способа хода.
///
/// 🔴 ПЕРЕТАСКИВАНИЕ — ГЛАВНОЕ ЗДЕСЬ. Отчёт тестировщицы 14.09.2026 дословно:
/// «две проблемы перетаскивания DragandDrop хуёвенько работают, ну тут вроде
/// работает, но лагает». Поэтому диск тащится своим слоем, а не перерисовкой
/// всей доски, и тап остаётся вторым путём — он же путь для скринридера.
///
/// 🔴 ШИРИНА ДИСКА СЧИТАЕТСЯ ОТ СТЕРЖНЯ, А СТЕРЖЕНЬ — ОТ ПОЛЯ, КОТОРОЕ ДАЛ
/// КАРКАС. В вебе высота доски бралась от окна (`height - 210`), и на коротком
/// экране нижний диск подрезало.
/// Цвет цели — тот же зелёный, что у подсветки стержня, принимающего диск.
const Color _goal = Color(0xFF22C55E);

class HanoiBoard extends StatelessWidget {
  const HanoiBoard({
    super.key,
    required this.state,
    required this.fieldHeight,
    required this.selected,
    this.hint,
    this.onTapPeg,
    this.onDrop,
  });

  final HanoiState state;
  final double fieldHeight;

  /// Выбранный стержень (тапом) — с него поедет верхний диск.
  final int? selected;

  /// Ход-подсказка: оба стержня в рамке роли «подсветка» (`GameColors.highlight`).
  final HanoiMove? hint;
  final void Function(int peg)? onTapPeg;
  final void Function(int from, int to)? onDrop;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final highlight = GameColors.of(context).highlight;
    final tap = onTapPeg;
    final drop = onDrop;
    final interactive = tap != null && drop != null;
    return LayoutBuilder(
      builder: (context, c) {
        final n = state.pegs.length;
        // Ширина стержня — как в вебе: делим поле на число стержней с запасом
        // полустержня, потолок 110.
        final pegW = ((c.maxWidth - 36) / (n + 0.5)).clamp(40.0, 110.0);
        final baseW = pegW * 0.40;
        final maxW = pegW * 0.90;
        final step = (maxW - baseW) / (state.discs - 1 > 0 ? state.discs - 1 : 1);
        // Высота диска: столько, чтобы САМАЯ высокая башня влезла в поле целиком.
        final discH = ((fieldHeight - 44) / (state.discs + 1)).clamp(10.0, 28.0);

        // Башня занимает столько, сколько ей нужно, и стоит ПОСЕРЕДИНЕ поля.
        // Растянутые на всю высоту стержни оставляли сверху пустой экран, а
        // диски жались к нижнему краю — видно только на снимке.
        final towerH = (state.discs + 1) * discH + 12;
        return SizedBox(
          width: c.maxWidth,
          height: fieldHeight,
          child: Center(
            child: SizedBox(
              height: towerH < fieldHeight ? towerH : fieldHeight,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < n; i += 1)
                    Builder(builder: (context) {
                      double widthOf(int size) => baseW + (size - 1) * step;
                      Widget disc(int size) =>
                          _Disc(size: size, width: widthOf(size), height: discH - 2, peg: i);
                      Widget peg(bool active, {bool lifted = false}) {
                        // 🔴 ЦЕЛЬ ВИДНА НА САМОМ ПОЛЕ (отзыв af75de31, 14.10.2026: «what i had
                        // to do»). На старте три стержня выглядели одинаково, и куда нести
                        // башню, знал только тот, кто открыл правила. Цель — последний
                        // стержень: так её проверяет `HanoiState.solved`.
                        final target = i == n - 1;
                        final hinted = hint != null && (hint!.from == i || hint!.to == i);
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: interactive ? () => tap(i) : null,
                          child: Semantics(
                            button: interactive,
                            selected: selected == i,
                            label: (state.pegs[i].isEmpty
                                    ? '${L.t('a11yPeg')} ${i + 1}: ${L.t('a11yEmpty')}'
                                    : '${L.t('a11yPeg')} ${i + 1}: ${L.f('a11yHanoiPeg', {'n': '${state.pegs[i].length}', 't': '${state.pegs[i].last}'})}') +
                                (target ? '. ${L.t('hanoiDesc')}' : ''),
                            child: Container(
                              key: ValueKey('peg-$i'),
                              width: pegW,
                              height: towerH < fieldHeight ? towerH : fieldHeight,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: active
                                      ? const Color(0xFF22C55E)
                                      : selected == i
                                      ? const Color(0xFFF59E0B)
                                      : hinted
                                      ? highlight
                                      : Colors.transparent,
                                  width: active || selected == i ? 2 : (hinted ? 3 : 0),
                                ),
                              ),
                              child: Stack(
                                alignment: Alignment.bottomCenter,
                                children: [
                                  // Штырь и основание: без них стержень не читается
                                  // как стержень, а диски висят в воздухе.
                                  Positioned(
                                    bottom: 6,
                                    child: Container(
                                      width: 8,
                                      height: (state.discs + 1) * discH,
                                      decoration: BoxDecoration(
                                        color: scheme.onSurface.withValues(alpha: 0.45),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 0,
                                    child: Container(
                                      key: target ? const ValueKey('hanoi-goal-base') : null,
                                      width: pegW - 12,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: target ? _goal : scheme.onSurface.withValues(alpha: 0.6),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                  // Стрелка подсказки: откуда снять (вверх) и куда положить (вниз).
                                  if (hinted)
                                    Positioned(
                                      top: 0,
                                      right: 2,
                                      child: Icon(
                                        hint!.from == i ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                                        key: ValueKey(hint!.from == i ? 'hanoi-hint-from' : 'hanoi-hint-to'),
                                        size: discH.clamp(14.0, 22.0),
                                        color: highlight,
                                      ),
                                    ),
                                  // Флажок над целью — в запасе высоты над самой высокой
                                  // башней (`towerH` берёт лишний диск сверху).
                                  if (target)
                                    Positioned(
                                      top: 0,
                                      child: Icon(
                                        Icons.flag_rounded,
                                        key: const ValueKey('hanoi-goal-flag'),
                                        size: discH.clamp(12.0, 20.0),
                                        color: _goal,
                                      ),
                                    ),
                                  for (var k = 0; k < state.pegs[i].length; k += 1)
                                    Positioned(
                                      bottom: 6 + k * discH,
                                      child: Opacity(
                                        opacity: lifted && k == state.pegs[i].length - 1 ? 0.3 : 1,
                                        child: disc(state.pegs[i][k]),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }
                      if (!interactive) return peg(false);
                      // 🔴 ВЕРХНИЙ ДИСК БЕРЁТСЯ ЗА ВЕСЬ СТЕРЖЕНЬ (отзыв 7cf8938d, 12.12.2026).
                      // Раньше тащился только сам диск — полоска не выше 26 точек, и палец
                      // мимо неё не давал ничего: ни хода, ни ошибки.
                      Widget held(bool active) {
                        if (state.pegs[i].isEmpty) return peg(active);
                        final top = state.pegs[i].last;
                        return Draggable<int>(
                          data: i,
                          dragAnchorStrategy: pointerDragAnchorStrategy,
                          feedback: Transform.translate(
                            offset: Offset(-widthOf(top) / 2, -(discH - 2) / 2),
                            child: Opacity(opacity: 0.9, child: disc(top)),
                          ),
                          childWhenDragging: peg(active, lifted: true),
                          child: peg(active),
                        );
                      }
                      return DragTarget<int>(
                        onWillAcceptWithDetails: (d) => state.canMove(d.data, i),
                        onAcceptWithDetails: (d) => drop(d.data, i),
                        builder: (_, candidate, _) => held(candidate.isNotEmpty),
                      );
                    }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Диск — только рисунок: берёт его стержень, на котором он лежит.
class _Disc extends StatelessWidget {
  const _Disc({
    required this.size,
    required this.width,
    required this.height,
    required this.peg,
  });

  final int size;
  final double width;
  final double height;
  final int peg;

  static const List<Color> colors = [
    Color(0xFFEF4444),
    Color(0xFFF59E0B),
    Color(0xFFFDE047),
    Color(0xFF84CC16),
    Color(0xFF10B981),
    Color(0xFF22D3EE),
    Color(0xFF3B82F6),
    Color(0xFFA78BFA),
    Color(0xFFEC4899),
    Color(0xFFF97316),
    Color(0xFF14B8A6),
    Color(0xFF8B5CF6),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('disc-$peg-$size'),
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors[(size - 1) % colors.length],
        borderRadius: BorderRadius.circular(height / 2),
        border: Border.all(color: Colors.black.withValues(alpha: 0.18)),
      ),
      alignment: Alignment.center,
      // Номер диска — вторая опора рядом с цветом и шириной: у двенадцати
      // дисков соседние оттенки различаются хуже, чем кажется.
      child: FittedBox(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            '$size',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
