import 'dart:math';

import 'board.dart';

import 'package:flutter/material.dart';

import 'model.dart';

/// Поле режима «Все слова»: список целей клетками сверху, колесо букв снизу.
///
/// 🔴 ПУСТЫЕ КЛЕТКИ ПОКАЗЫВАЮТ ДЛИНУ КАЖДОГО СЛОВА, И ЭТО ЧАСТЬ ИГРЫ, А НЕ
/// ОФОРМЛЕНИЕ. По ним человек понимает, сколько букв искать; спрятать их значило
/// бы поменять игру — то же решение, что в веб-версии.
///
/// Высота берётся у каркаса числом (`fieldHeight`), а не от окна: окно не знает
/// про шапку, счётчики, ряд значков и липкий низ.
class AllWordsBoard extends StatelessWidget {
  const AllWordsBoard({
    super.key,
    required this.pack,
    required this.letters,
    required this.picked,
    required this.found,
    required this.fieldHeight,
    required this.onPick,
    this.opened = const {},
    this.bonuses = const [],
    this.translations = const {},
    this.wrong = false,
  });

  final WordPack pack;
  final List<String> letters;

  /// Индексы букв колеса, уже набранные в черновик.
  final List<int> picked;

  /// Найденные цели.
  final List<String> found;

  final double fieldHeight;
  final ValueChanged<int> onPick;

  /// Сколько первых букв цели открыто подсказкой.
  final Map<String, int> opened;

  /// Слова вне списка целей, но настоящие — идут отдельной строкой.
  final List<String> bonuses;

  final Map<String, String> translations;

  final bool wrong;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    /*
     * 🔴 ВЫСОТА ДЕЛИТСЯ ЦЕЛИКОМ, ВКЛЮЧАЯ ЧЕРНОВИК И ЗАЗОРЫ.
     *
     * Первая редакция делила только «список + колесо» и забыла строку черновика
     * (26) и два зазора (8 + 8) — поле переполнялось на 18 точек, и это поймала
     * проба экрана, а не глаз. Ровно поэтому каркас и отдаёт высоту ЧИСЛОМ:
     * считать надо всё, что рисуешь, а не то, что помнишь.
     */
    const draftH = 26.0;
    const gaps = 16.0;
    final listH = fieldHeight * 0.46;
    final wheelH = fieldHeight - listH - draftH - gaps;

    return LayoutBuilder(
      builder: (context, c) {
        final side = letterWheelSide(min(wheelH, c.maxWidth), letters.length);
        final longest = pack.words.fold<int>(
          1,
          (length, word) => max(length, pack.wordTiles(word).length),
        );
        final cell = min(
          44.0,
          min((c.maxWidth - 16) / longest - 3, listH / pack.words.length - 4),
        ).clamp(18.0, 44.0).toDouble();
        return Column(
          children: [
            SizedBox(
              height: listH,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final w in pack.words) _target(context, w, cell),
                    if (bonuses.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '+ ${bonuses.join(", ")}',
                          key: const ValueKey('all-words-bonuses'),
                          style: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Черновик: что набрано прямо сейчас.
            SizedBox(
              height: draftH,
              child: Text(
                [for (final i in picked) letters[i]].join(),
                key: const ValueKey('all-words-draft'),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  color: wrong ? scheme.error : scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: wheelH,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: side,
                  height: side,
                  child: LetterRing(
                    letters: letters,
                    picked: picked,
                    side: side,
                    onPick: onPick,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Одна цель: клетки по числу букв. Найденная показывает слово, открытая
  /// подсказкой — первые буквы, остальные пусты.
  Widget _target(BuildContext context, String word, double cell) {
    final scheme = Theme.of(context).colorScheme;
    final done = found.contains(word);
    final open = opened[word] ?? 0;
    final tiles = pack.wordTiles(word).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        children: [
          if (translations[word] case final translation?)
            Text(
              translation,
              key: ValueKey('all-words-translation-$word'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          Row(
            key: ValueKey('target-$word'),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < tiles.length; i++)
                AnagramCell(
                  text: done || i < open ? tiles[i].toUpperCase() : '',
                  width: cell,
                  height: cell,
                  margin: const EdgeInsets.only(right: 3),
                  filled: done || i < open,
                  fontSize: cell * 0.55,
                  textColor: done ? scheme.onPrimaryContainer : scheme.primary,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
