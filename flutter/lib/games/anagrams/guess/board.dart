/// Поле «Угадай слово» — без состояния, всё приходит параметрами.
///
/// 🎨 ПАЛИТРА СВОЯ. Жанр знаком игроку по цветам чужой игры; мы их не берём:
/// «на месте» — бирюза, «есть, но не там» — фиалка, «нет» — приглушённая плитка.
/// Цвет не единственный носитель: у «на месте» точка внизу, у «есть» — кольцо,
/// чтобы различал и человек, не видящий разницы оттенков.
library;

import 'package:flutter/material.dart';

import '../../../shell/game_colors.dart';
import '../../../shell/l10n.dart';
import 'model.dart';

const guessExactColor = GuessGamePalette.exact;
const guessPresentColor = GuessGamePalette.present;

Color guessAbsentColor(ColorScheme s) =>
    s.surfaceContainerHighest.withValues(alpha: 0.55);

Color? _fill(LetterMark? m, ColorScheme s) => switch (m) {
  LetterMark.exact => guessExactColor,
  LetterMark.present => guessPresentColor,
  LetterMark.absent => guessAbsentColor(s),
  null => null,
};

/// Сетка попыток: сделанные строки раскрашены, текущая — набираемое слово.
class GuessGrid extends StatelessWidget {
  const GuessGrid({
    super.key,
    required this.guesses,
    required this.marks,
    required this.typing,
    required this.rows,
    required this.length,
    required this.fieldHeight,
    this.shake = false,
  });

  final List<String> guesses;
  final List<List<LetterMark>> marks;
  final String typing;
  final int rows;
  final int length;
  final double fieldHeight;

  /// Текущая строка отвергнута (нет такого слова) — подсветить рамкой.
  final bool shake;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 6.0;
        final byH = (fieldHeight - 24 - gap * (rows - 1)) / rows;
        final byW = (box.maxWidth - 32 - gap * (length - 1)) / length;
        final cell = byH < byW ? byH : byW;
        final side = cell.clamp(28.0, 64.0);
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var r = 0; r < rows; r++) ...[
                if (r > 0) const SizedBox(height: gap),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var c = 0; c < length; c++) ...[
                      if (c > 0) const SizedBox(width: gap),
                      _tile(context, scheme, r, c, side),
                    ],
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _tile(
    BuildContext context,
    ColorScheme scheme,
    int r,
    int c,
    double side,
  ) {
    String ch = '';
    LetterMark? mark;
    var current = false;
    if (r < guesses.length) {
      ch = guesses[r][c];
      mark = marks[r][c];
    } else if (r == guesses.length) {
      current = true;
      if (c < typing.length) ch = typing[c];
    }
    final fill = _fill(mark, scheme);
    final onFill = mark == null || mark == LetterMark.absent
        ? scheme.onSurface
        : Colors.white;
    final border = current
        ? (shake
              ? scheme.error
              : (ch.isNotEmpty ? scheme.primary : scheme.outline))
        : (mark == null || mark == LetterMark.absent
              ? scheme.outlineVariant
              : Colors.transparent);
    return Semantics(
      label: ch.isEmpty ? null : '$ch ${_markName(mark)}',
      child: AnimatedContainer(
        key: Key('guess-tile-$r-$c'),
        duration: const Duration(milliseconds: 180),
        width: side,
        height: side,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(side * 0.18),
          border: Border.all(
            color: border,
            width: current && ch.isNotEmpty ? 2 : 1.2,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              ch,
              style: TextStyle(
                fontSize: side * 0.5,
                fontWeight: FontWeight.w700,
                color: onFill,
              ),
            ),
            if (mark == LetterMark.exact)
              Positioned(
                bottom: side * 0.08,
                child: _dot(side * 0.12, filled: true),
              ),
            if (mark == LetterMark.present)
              Positioned(
                bottom: side * 0.08,
                child: _dot(side * 0.12, filled: false),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _dot(double d, {required bool filled}) => Container(
  width: d,
  height: d,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    color: filled ? Colors.white : null,
    border: filled ? null : Border.all(color: Colors.white, width: 1.4),
  ),
);

String _markName(LetterMark? m) => switch (m) {
  LetterMark.exact => L.t('anagramGuessExact'),
  LetterMark.present => L.t('anagramGuessPresent'),
  LetterMark.absent => L.t('anagramGuessAbsent'),
  null => '',
};
