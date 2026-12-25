import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/design_template.dart';
import '../../shell/aurora_glass.dart';
import '../../shell/game_colors.dart';
import '../../shell/l10n.dart';
import 'marks.dart';

/// 🔴 КЛАВИШИ ПОД «АВРОРОЙ» — ТЁМНЫЕ ПЛИТКИ ПОЛЯ, НЕ АКЦЕНТ (лист 11, «Судоку»): фон `cell`, цифра `onCell`,
/// рамка `boardLine`, скруглённый квадрат. Сборка 29.10 под «Авророй» заливала цифры акцентом профиля
/// (жёлтым у ODV999). В Classic стиля нет (`null`) — кнопки как были.
ButtonStyle? _auroraKeyStyle(BuildContext context) {
  if (Theme.of(context).extension<UiTemplateTheme>()?.template != UiTemplate.aurora) return null;
  final gc = GameColors.of(context);
  return FilledButton.styleFrom(
    padding: EdgeInsets.zero,
    backgroundColor: Colors.transparent,
    foregroundColor: gc.onCell,
    side: BorderSide.none,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  );
}

/// КЛАВИШИ СУДОКУ — ОДНИ НА ВСЕ ЭКРАНЫ РАЗДЕЛА: цифры, «Стереть» и палитра цвета.
///
/// 🔴 ПОЧЕМУ ОБЩИЙ ВИДЖЕТ, А НЕ КОПИЯ В КАЖДОМ ЭКРАНЕ. Отзыв Дениса 18.09 (4b95bced):
/// «Почему тут не как в судоку классический интерфейс?» — фрактал жил на своей копии
/// ряда клавиш, и копия отстала: без карандаша, без цвета, без палитры на месте
/// клавиш. Вынос сюда — ровно то, что сделано со слоем пометок (`marks.dart`): вторая
/// копия разъезжается первой.
///
/// Ряды делятся ПОРОВНУ — правка веб-версии 23.09 (отзывы «почему цифры не в два
/// ряда»). Ключи кнопок — `digit1`…`digitN`, `erase`, `swatch0`…`swatch8`: на них
/// стоят пробы всех экранов раздела.
class SudokuKeys extends StatelessWidget {
  const SudokuKeys({
    super.key,
    required this.n,
    required this.onDigit,
    required this.onErase,
    this.paint,
    required this.onPaint,
    this.label,
    this.icon,
    this.feedback,
    this.zero = false,
    this.left,
  });

  /// Сколько цифр `v` осталось поставить (помощники); `null` — счётчика нет.
  final int Function(int)? left;

  final AnswerFeedback? feedback;

  /// Клавиша «0» (клетки Шрёдингера, цифры 0–9): шлёт код 10 — 0 занят под «Стереть».
  final bool zero;

  /// Сколько цифр: 9 у классики и фрактала, 6 у малых досок.
  final int n;
  final void Function(int) onDigit;
  final VoidCallback onErase;

  /// Выбранный цвет: не `null` — вместо клавиш стоит палитра.
  final int? paint;
  final void Function(int) onPaint;

  /// Надпись клавиши цифры `v` — та же, что на доске (буквы Wordoku и т. п.).
  /// `null` — сама цифра. Клавиша, подписанная иначе, чем клетка, — это игра вслепую.
  final String Function(int)? label;

  /// Картинка клавиши цифры `v` (рисованные наборы веба); `null` — надпись.
  final Widget? Function(int)? icon;

  Widget _counted(int v, Widget face) {
    final rest = left?.call(v);
    if (rest == null) return face;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(height: 25, child: Center(child: face)),
        SizedBox(
          height: 14,
          child: rest == 0
              ? Icon(Icons.check, key: Key('left$v'), size: 14)
              : Text(L.f('sudokuLeftShort', {'n': '$rest'}), key: Key('left$v'), style: const TextStyle(fontSize: 11, height: 1.2)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final glass = Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora;
    Widget keySurface(Widget child) => glass
        ? DecoratedBox(
            decoration: AuroraGlass.panel(Theme.of(context).brightness == Brightness.dark, radius: 10, glow: false),
            child: child,
          )
        : child;
    Widget marked(int value, Widget child) {
      final f = feedback;
      if (f == null) return child;
      return AnswerMark(feedback: f, value: value, radius: 10, child: child);
    }
    return LayoutBuilder(
      builder: (context, c) {
        const keyWidth = 48.0, gap = 6.0;
        final keys = n + 1 + (zero ? 1 : 0);                  // цифры, «0» у Шрёдингера и «Стереть»
        final fit = ((c.maxWidth - 8 + gap) / (keyWidth + gap)).floor().clamp(1, keys);
        final rows = (keys / fit).ceil();
        final perRow = (keys / rows).ceil();
        final width = perRow * keyWidth + (perRow - 1) * gap;

        // 🔴 ПАЛИТРА ВСТАЁТ НА МЕСТО КЛАВИАТУРЫ И ТОЙ ЖЕ ВЫСОТЫ — правило веб-версии
        // (`слотКлавиатуры`). Иначе при переключении режима доска прыгает вверх-вниз,
        // и человек теряет клетку, которую только что смотрел.
        final slot = rows * keyWidth + (rows - 1) * gap;
        if (paint != null) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: slot, maxWidth: width),
                child: Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  alignment: WrapAlignment.center,
                  children: [
                    for (var i = 0; i < sudokuColorCount; i++)
                      SizedBox(
                        width: 40,
                        height: 40,
                        child: Material(
                          color: cellColors[i].withValues(alpha: 0.55),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                              color: paint == i
                                  ? Theme.of(context).colorScheme.onSurface
                                  : Theme.of(context).colorScheme.outlineVariant,
                              width: paint == i ? 2 : 1,
                            ),
                          ),
                          child: InkWell(
                            key: Key('swatch$i'),
                            onTap: () => onPaint(i),
                            child: paint == i
                                ? Icon(Icons.check,
                                    size: 16, color: Theme.of(context).colorScheme.onSurface)
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: SizedBox(
              width: width,
              child: Wrap(
                spacing: gap,
                runSpacing: gap,
                alignment: WrapAlignment.center,
                children: [
                  if (zero)
                    SizedBox(
                      width: keyWidth,
                      height: keyWidth,
                      child: marked(10, keySurface(FilledButton(
                        key: const Key('digit0'),
                        onPressed: () => onDigit(10),
                        style: _auroraKeyStyle(context) ?? FilledButton.styleFrom(padding: EdgeInsets.zero),
                        child: const Text('0', style: TextStyle(fontSize: 20)),
                      ))),
                    ),
                  for (var v = 1; v <= n; v++)
                    SizedBox(
                      width: keyWidth,
                      height: keyWidth,
                      child: marked(v, keySurface(FilledButton(
                        key: Key('digit$v'),
                        onPressed: left?.call(v) == 0 ? null : () => onDigit(v),
                        style: _auroraKeyStyle(context) ?? FilledButton.styleFrom(padding: EdgeInsets.zero),
                        child: _counted(v, icon?.call(v) ??
                            Text(label?.call(v) ?? '$v', style: const TextStyle(fontSize: 20))),
                      ))),
                    ),
                  SizedBox(
                    width: keyWidth,
                    height: keyWidth,
                    child: marked(0, keySurface(OutlinedButton(
                      key: const Key('erase'),
                      onPressed: onErase,
                      style: _auroraKeyStyle(context) ?? OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                      child: const Icon(Icons.backspace_outlined, size: 18),
                    ))),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
