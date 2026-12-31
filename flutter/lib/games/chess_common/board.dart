/// ДОСКА И ФИГУРЫ — ОДНИ НА ВЕСЬ РАЗДЕЛ «ШАХМАТЫ».
///
/// 🔴 ФИГУРЫ НАСТОЯЩИЕ, А НЕ ЗНАКИ ШРИФТА. Слова Дениса 03.09.2026 по кадру
/// «Доски в уме»: «найди нормальную доску и нормальные фигуры, убогие пиздец
/// эти». Веб тогда же перешёл на набор Cburnett (`frontend/src/games/
/// chess-blind/core/pieces.ts`, BSD-3), а перенос на Flutter снова рисовал
/// ♔♕♖ текстом — перенесли правила и раскладку, а фигуры нет.
///
/// ⚠️ ЗНАКИ ЮНИКОДА ОПАСНЫ НЕ ТОЛЬКО ВИДОМ. На iOS система подставляет к ним
/// свой глиф, и цвет, заданный стилем, может не примениться вовсе — обе
/// стороны выходят одного цвета. Такое уже ловилось в соседнем продукте на
/// доске тафла. Здесь цвет несёт сам рисунок, а не стиль текста.
///
/// Набор тот же, что в вебе: двенадцать SVG в `assets/chess/`, ключ — цвет и
/// тип («WK», «BQ»). Обязательная по BSD-3 строка авторства — в [piecesNotice].
library;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../shell/l10n.dart';
import 'board_frame.dart';

/// Строка авторства для экрана «О приложении».
const String piecesNotice =
    'Chess piece images © Colin M.L. Burnett, BSD 3-Clause (via Wikimedia Commons)';

/// Одна фигура.
class ChessPieceImage extends StatelessWidget {
  const ChessPieceImage({
    super.key,
    required this.type,
    required this.white,
    required this.size,
  });

  /// Тип фигуры заглавной буквой: K Q R B N P.
  final String type;
  final bool white;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/chess/${white ? 'W' : 'B'}${type.toUpperCase()}.svg',
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
  }
}

/// Что стоит на клетке доски.
class BoardPiece {
  const BoardPiece(this.type, {required this.white});

  final String type;
  final bool white;
}

/// Compact board frame for a game home. The game supplies a read-only board
/// and data, so setup never has to mount a timed round.
class ChessSetupField extends StatelessWidget {
  const ChessSetupField({super.key, required this.child});

  static const height = 224.0;
  static const side = 208.0;
  // Decks for nearby levels can overlap. Use the level in the preview seed
  // without affecting the independently seeded playable round.
  static int exampleSeed(int level) => 314158 + level;

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, child: child);
}

/// Доска 8×8. Клетка 0 — a8 (левый верхний), как в записи FEN.
class ChessBoardView extends StatelessWidget {
  const ChessBoardView({
    super.key,
    required this.pieces,
    required this.side,
    this.onTapSquare,
    this.selected,
    this.targets = const <int>{},
    this.masked = false,
    this.keyPrefix = 'sq',
    this.hinted,
    this.outlines = const <int, Color>{},
    this.strong,
    this.revealed = const <int>{},
    this.sideDiscs = false,
    this.showCoordinates = true,
    this.whiteBottom = true,
    this.dim = 8,
  });

  /// Клетка → фигура. Пустые клетки просто отсутствуют.
  final Map<int, BoardPiece> pieces;

  /// Сторона доски в точках — считается от высоты поля каркаса, не от окна.
  final double side;

  final void Function(int square)? onTapSquare;

  /// Выбранная клетка и куда с неё можно пойти.
  final int? selected;
  final Set<int> targets;

  /// Маска «Доски в уме»: вместо фигур одинаковые фишки.
  final bool masked;

  /// Приставка к ключам клеток: у каждой игры свои пробы.
  final String keyPrefix;

  /// Клетка, которую показала подсказка («Детский мат»): янтарь, отличный от
  /// рамки выбора, — иначе человек не отличит «ты выбрал» от «начни отсюда».
  final int? hinted;

  /// Рамки клеток цветом: подсветка хода, ждущие ответа клетки, итог ответа.
  final Map<int, Color> outlines;

  /// 🔴 СПРАШИВАЕМАЯ КЛЕТКА — ЗАЛИВКОЙ И ТОЛСТОЙ РАМКОЙ, А НЕ ВОЛОСКОМ (отчёт
  /// a4cc1a7d 04.09.2026: «подсветка, не видно, какую фигуру выделять» — линия
  /// в 7 % клетки терялась под фишкой на охристой доске).
  final int? strong;

  /// Клетки, где фишка маски после ответа ПЕРЕВЁРНУТА в настоящую фигуру
  /// (просьба Дениса трижды: «ответил вслепую — и не знаешь, ошибся ли»).
  final Set<int> revealed;

  /// Фишка маски в цвет СТОРОНЫ: тип скрыт, сторона видна — как в вебе.
  /// Одинаково серые фишки делали задачу другой: вопрос «чья фигура» тоже
  /// приходилось держать в памяти.
  final bool sideDiscs;

  /// The board extent includes the coordinate gutter when it is visible.
  final bool showCoordinates;
  final bool whiteBottom;

  /// Сторона доски в клетках. 8 — шахматная; «Шахматный пасьянс» играет на 4×4.
  /// Клетка — `ряд * dim + столбец`, ряд 0 — верхний, как и у 8×8.
  final int dim;

  static const _light = Color(0xFFE8C48A);
  static const _dark = Color(0xFFC8A06A);

  /// Имя поля для экранного чтеца: у перевёрнутой доски клетка в левом верхнем
  /// углу — h1, а не a8.
  String _squareName(int row, int col) => whiteBottom
      ? '${'abcdefgh'[col]}${dim - row}'
      : '${'abcdefgh'[dim - 1 - col]}${row + 1}';

  @override
  Widget build(BuildContext context) {
    final boardSide = showCoordinates ? side - ChessBoardFrame.labels : side;
    final step = boardSide / dim;
    final mark = Theme.of(context).colorScheme.primary;
    return ChessBoardFrame(
      cellSize: step,
      rows: dim,
      cols: dim,
      coords: showCoordinates,
      whiteBottom: whiteBottom,
      board: SizedBox(
        width: boardSide,
        height: boardSide,
        child: Column(
          children: [
            for (var row = 0; row < dim; row++)
              Row(
                children: [
                  for (var col = 0; col < dim; col++)
                    _Square(
                      index: row * dim + col,
                      step: step,
                      light: (row + col) % 2 == 0,
                      lightColor: _light,
                      darkColor: _dark,
                      mark: mark,
                      piece: pieces[row * dim + col],
                      selected: selected == row * dim + col,
                      target: targets.contains(row * dim + col),
                      masked: masked,
                      keyPrefix: keyPrefix,
                      onTap: onTapSquare,
                      spokenSquare: _squareName(row, col),
                      hinted: hinted == row * dim + col,
                      outline: outlines[row * dim + col],
                      strong: strong == row * dim + col,
                      revealed: revealed.contains(row * dim + col),
                      sideDiscs: sideDiscs,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Square extends StatelessWidget {
  const _Square({
    required this.index,
    required this.step,
    required this.light,
    required this.lightColor,
    required this.darkColor,
    required this.mark,
    required this.piece,
    required this.selected,
    required this.target,
    required this.masked,
    required this.keyPrefix,
    required this.onTap,
    required this.spokenSquare,
    this.hinted = false,
    this.outline,
    this.strong = false,
    this.revealed = false,
    this.sideDiscs = false,
  });

  final int index;
  final double step;
  final bool light;
  final Color lightColor;
  final Color darkColor;
  final Color mark;
  final BoardPiece? piece;
  final bool selected;
  final bool target;
  final bool masked;
  final String keyPrefix;
  final void Function(int square)? onTap;

  /// Имя поля для экранного чтеца.
  final String spokenSquare;
  final bool hinted;
  final Color? outline;
  final bool strong;
  final bool revealed;
  final bool sideDiscs;

  @override
  Widget build(BuildContext context) {
    final p = piece;
    // Скрытую маской фигуру чтец не называет: иначе «Доска в уме» теряет смысл.
    final spoken = p == null || (masked && !revealed)
        ? spokenSquare
        : '$spokenSquare, ${L.t('chessPc${p.white ? 'W' : 'B'}${p.type.toUpperCase()}')}';
    return Semantics(
      label: spoken,
      button: onTap != null,
      selected: selected,
      onTap: onTap == null ? null : () => onTap!(index),
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('$keyPrefix-$index'),
        onTap: onTap == null ? null : () => onTap!(index),
        child: Container(
          width: step,
          height: step,
          decoration: BoxDecoration(
            color: hinted
                ? const Color(0xFFF3B95F)
                : light
                ? lightColor
                : darkColor,
            border: outline != null
                ? Border.all(
                    color: outline!,
                    width: step * (strong ? 0.1 : 0.06),
                  )
                : selected
                ? Border.all(color: mark, width: step * 0.06)
                : null,
          ),
          alignment: Alignment.center,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Куда можно пойти — точкой под фигурой, а не вместо неё: иначе
              // взятие выглядит как пустая клетка.
              if (target)
                Container(
                  width: step * (p == null ? 0.3 : 0.86),
                  height: step * (p == null ? 0.3 : 0.86),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p == null ? mark.withValues(alpha: 0.55) : null,
                    border: p == null
                        ? null
                        : Border.all(color: mark, width: step * 0.07),
                  ),
                ),
              if (strong)
                Positioned.fill(
                  child: ColoredBox(color: const Color(0x5538BDF8)),
                ),
              if (p != null)
                masked && !revealed
                    ? sideDiscs
                          ? Container(
                              key: Key(
                                '$keyPrefix-disc-$index-${p.white ? 'w' : 'b'}',
                              ),
                              width: step * 0.62,
                              height: step * 0.62,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: p.white
                                    ? const Color(0xFFCBD5E1)
                                    : const Color(0xFF475569),
                                border: Border.all(
                                  color: p.white
                                      ? const Color(0xFF94A3B8)
                                      : const Color(0xFF1E293B),
                                  width: 2,
                                ),
                              ),
                            )
                          : Icon(
                              Icons.circle,
                              size: step * 0.42,
                              color: const Color(0xFF5B5B5B),
                            )
                    : ChessPieceImage(
                        type: p.type,
                        white: p.white,
                        size: step * 0.92,
                      ),
            ],
          ),
        ),
      ),
    );
  }
}
