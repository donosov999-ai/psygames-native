import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/swipe_select.dart';

/// Поле классических анаграмм: набранное слово сверху, колесо букв снизу.
///
/// 🔴 ВСЁ СЧИТАЕТСЯ ОТ ВЫСОТЫ, КОТОРУЮ ДАЛ КАРКАС (`fieldHeight`), а не от окна.
/// Окно не знает про шапку, счётчики, ряд значков и липкий низ — в веб-версии на
/// этом дважды уезжала доска за экран.
class AnagramBoard extends StatelessWidget {
  const AnagramBoard({
    super.key,
    required this.target,
    required this.letters,
    required this.picked,
    required this.fieldHeight,
    required this.onPick,
    this.revealed = 0,
    this.wrong = false,
    this.textDirection,
    this.hint,
  });

  /// Загаданное слово — нужно только для числа клеток и подсказанных букв.
  final String target;

  /// Буквы на колесе в порядке показа.
  final List<String> letters;

  /// Что человек уже набрал: индексы букв колеса.
  final List<int> picked;

  final double fieldHeight;

  /// Нажали букву колеса (индекс). Уже взятые не приходят.
  final ValueChanged<int> onPick;

  /// Сколько первых букв открыто подсказкой.
  final int revealed;

  /// Слово сдано и не принято — клетки краснеют.
  final bool wrong;
  final TextDirection? textDirection;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tiles = target.characters.toList();

    final hintHeight = hint == null ? 0.0 : 48.0;
    final boardHeight = max(0.0, fieldHeight - hintHeight);

    // Делёж высоты: клетки ответа сверху, колесо — остальное, но не больше ширины.
    final slotH = min(64.0, boardHeight * 0.18);
    final wheelH = max(0.0, boardHeight - slotH - 24);

    return SizedBox(
      height: fieldHeight,
      child: LayoutBuilder(
        builder: (context, c) {
          final side = letterWheelSide(min(wheelH, c.maxWidth), letters.length);
          return Column(
            children: [
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hint case final text?)
                        SizedBox(
                          height: hintHeight,
                          child: Center(
                            child: Text(
                              text,
                              key: const Key('anagram-translation-hint'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      SizedBox(
                        height: slotH,
                        child: Row(
                          textDirection: textDirection,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < tiles.length; i++)
                              AnagramCell(
                                key: ValueKey('slot-$i'),
                                text: i < picked.length
                                    ? letters[picked[i]]
                                    : (i < revealed ? tiles[i] : ''),
                                width: max(
                                  8.0,
                                  (c.maxWidth - 16) / tiles.length - 6,
                                ),
                                height: slotH * 0.9,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                filled: i < picked.length || i < revealed,
                                current: i == picked.length,
                                wrong: wrong,
                                textColor: i < picked.length
                                    ? scheme.onSurface
                                    : scheme.primary,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: side,
                height: side,
                child: LetterRing(
                  letters: letters,
                  picked: picked,
                  side: side,
                  onPick: onPick,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class AnagramCell extends StatelessWidget {
  const AnagramCell({
    super.key,
    required this.text,
    required this.width,
    required this.height,
    this.margin,
    this.filled = false,
    this.current = false,
    this.wrong = false,
    this.fontSize = 22,
    this.textColor,
  });

  final String text;
  final double width;
  final double height;
  final EdgeInsetsGeometry? margin;
  final bool filled;
  final bool current;
  final bool wrong;
  final double fontSize;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: height,
      margin: margin,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest,
        border: Border.all(
          color: wrong
              ? scheme.error
              : (filled || current ? scheme.primary : scheme.outline),
          width: current ? 2.5 : 1.5,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            color:
                textColor ??
                (filled ? scheme.onPrimaryContainer : scheme.primary),
          ),
        ),
      ),
    );
  }
}

/// Размер плитки колеса и радиус круга, по которому они стоят.
double ringTileSize(double side) => min(56.0, side / 3.2);
double letterWheelSide(double available, int letters) => min(
  available,
  154.0 + max(0, letters - 4) * 30,
).clamp(0.0, double.infinity);
double ringRadius(double side) =>
    max(0.0, side / 2 - ringTileSize(side) / 2 - 4);

/// КОЛЕСО БУКВ — ОДНО НА ВСЕ РЕЖИМЫ АНАГРАММ.
///
/// Вынесено из поля классики, когда понадобилось второму режиму: второй экземпляр
/// того же круга означал бы две раскладки, которые разъедутся при первой правке.
/// Родня в вебе — `src/components/letterWheel/LetterWheel.tsx`, тоже общий.
///
/// 🔴 ВВОД ДВУМЯ СПОСОБАМИ: тап по плитке и ПРОТЯЖКА пальцем по буквам без отрыва — общий жест
/// каркаса [SwipeSelect] (`shell/swipe_select.dart`), тот же, что в «Считалке» и «Числовых парах».
/// В вебе колесо вело палец (`onResponderMove`), в нативе остались одни тапы — отзыв игрока
/// 2b597852: «смысл круга в том, что буквы соединяют пальцем».
class LetterRing extends StatelessWidget {
  const LetterRing({
    super.key,
    required this.letters,
    required this.picked,
    required this.side,
    required this.onPick,
  });

  final List<String> letters;

  /// Индексы уже взятых букв: их нельзя нажать повторно.
  final List<int> picked;

  final double side;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final r = ringRadius(side);
    final n = letters.length;
    return SwipeSelect(
      key: const Key('letter-ring'),
      innerShare: 0.85,
      isSelected: picked.contains,
      onSelect: onPick,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            key: const Key('letter-ring-disc'),
            width: side,
            height: side,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            ),
          ),
          for (var i = 0; i < n; i++) _tile(context, i, n, r, side),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, int i, int n, double r, double side) {
    final scheme = Theme.of(context).colorScheme;
    // Первая буква сверху, дальше по часовой — как в веб-версии.
    final a = -pi / 2 + 2 * pi * i / n;
    final d = ringTileSize(side);
    final used = picked.contains(i);
    return Transform.translate(
      offset: Offset(r * cos(a), r * sin(a)),
      child: SwipeTarget(
        index: i,
        child: Semantics(
          label: letters[i],
          button: true,
          enabled: !used,
          child: SizedBox(
            width: d,
            height: d,
            child: Material(
              key: ValueKey('letter-$i'),
              color: used
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerHighest,
              shape: CircleBorder(
                side: BorderSide(
                  color: used ? scheme.primary : scheme.outline,
                  width: 1.5,
                ),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: used ? null : () => onPick(i),
                child: Center(
                  child: Text(
                    letters[i],
                    style: TextStyle(
                      fontSize: d * 0.42,
                      fontWeight: FontWeight.w800,
                      color: used ? scheme.outline : scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
