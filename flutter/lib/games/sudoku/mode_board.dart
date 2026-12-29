/// ПОЛЕ РЕЖИМОВ: «Небоскрёбы» и «Неравенства».
///
/// 🔴 ПОДСКАЗКИ НЕБОСКРЁБОВ — В КЛЕТКАХ ТОГО ЖЕ ШАГА, ЧТО ДОСКА. Это и есть отзыв
/// Дениса f61a4f5c «перенести визуализацию небоскрёбов Тэтхэма в наши небоскрёбы».
/// Замер живого движка Тэтхэма (Towers 5×5, наш мост на dart:ffi): поле 348×348 при
/// доске 5×5 — то есть СЕМЬ клеток по 48 точек, доска плюс кольцо подсказок, и все
/// клетки одного размера; 170 прямоугольников, 60 текстов, ни одной линии.
/// У веб-версии подсказки нарисованы мелкими плашками сбоку (`edgeClue`, ширина
/// `cellSize − 4` при своей высоте) — они читаются как что-то приклеенное к доске, а
/// не как её край. Здесь сетка одна: (n+2)×(n+2), кольцо — подсказки, середина — доска.
///
/// 🔴 ЗНАКИ НЕРАВЕНСТВ РИСУЮТСЯ МЕЖДУ КЛЕТКАМИ, А НЕ В НИХ. Знак принадлежит ПАРЕ
/// соседей: нарисованный внутри клетки, он читался бы как её свойство, и человек искал
/// бы, к какой из двух он относится. Кодировка та же, что в правилах: 1 — левая/верхняя
/// меньше, 2 — больше.
library;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import 'help_view.dart';
import 'highlight.dart';
import 'marks.dart';
import 'modes.dart';

/// Доска режима: сетка, подсказки и знаки. Ввод — тычком в клетку доски.
class ModeBoard extends StatelessWidget {
  const ModeBoard({
    super.key,
    required this.board,
    required this.mode,
    required this.grid,
    required this.given,
    required this.marks,
    required this.colors,
    required this.selected,
    required this.height,
    this.onTap,
    this.help,
    this.showZeroClues = false,
    this.polishedClues = false,
    this.towerArtwork = false,
  });

  /// Помощники (`helpers.dart`); `null` — вид обычный.
  final SudokuBoardHelp? help;
  final bool showZeroClues;
  final bool polishedClues;
  final bool towerArtwork;

  final SideBoard board;
  final SideMode mode;
  final List<List<int>> grid;
  final List<List<bool>> given;

  /// Пометки и раскраска — те же, что у классики: режим это тот же экран.
  final List<List<int>> marks;
  final List<List<int>> colors;
  final ({int r, int c})? selected;
  final double height;
  final void Function(int r, int c)? onTap;

  /// Сколько клеток в ряду вместе с кольцом подсказок.
  int get _span => mode == SideMode.towers ? board.n + 2 : board.n;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, c) {
        // Сторона — от МЕНЬШЕГО из высоты каркаса и ширины: та же арифметика, что у
        // главной доски. Кольцо подсказок входит в сторону, а не вылезает за неё.
        final side = ((height < c.maxWidth ? height : c.maxWidth) - 16).clamp(
          0.0,
          640.0,
        );
        final cell = side / _span;
        return Center(
          child: SizedBox(
            width: side,
            height: side,
            child: Stack(
              children: [
                Column(
                  children: [
                    for (var row = 0; row < _span; row++)
                      SizedBox(
                        height: cell,
                        child: Row(
                          children: [
                            for (var col = 0; col < _span; col++)
                              _slot(context, scheme, row, col, cell),
                          ],
                        ),
                      ),
                  ],
                ),
                if (mode == SideMode.unequal) ..._signs(scheme, cell),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Одно место сетки: клетка доски или подсказка кольца.
  Widget _slot(
    BuildContext context,
    ColorScheme scheme,
    int row,
    int col,
    double cell,
  ) {
    if (mode == SideMode.towers) {
      final inner = row > 0 && row <= board.n && col > 0 && col <= board.n;
      if (!inner) return _clue(scheme, row, col, cell);
      return _cell(
        scheme,
        row - 1,
        col - 1,
        cell,
        GameColors.of(context),
        sudokuSelectionRing(context),
      );
    }
    return _cell(
      scheme,
      row,
      col,
      cell,
      GameColors.of(context),
      sudokuSelectionRing(context),
    );
  }

  /// Подсказка кольца: сколько зданий видно с этой стороны. Углы пусты.
  Widget _clue(ColorScheme scheme, int row, int col, double cell) {
    final t = board.geometry.towers;
    int? value;
    if (t != null) {
      if (row == 0 && col > 0 && col <= board.n) value = t.top[col - 1];
      if (row == board.n + 1 && col > 0 && col <= board.n) {
        value = t.bottom[col - 1];
      }
      if (col == 0 && row > 0 && row <= board.n) value = t.left[row - 1];
      if (col == board.n + 1 && row > 0 && row <= board.n) {
        value = t.right[row - 1];
      }
    }
    final visible = value != null && (value != 0 || showZeroClues);
    final focused =
        (selected?.r == row - 1 && (col == 0 || col > board.n)) ||
        (selected?.c == col - 1 && (row == 0 || row > board.n));
    final label = Text(
      visible ? '$value' : '',
      key: Key('clue_${row}_$col'),
      style: TextStyle(
        fontSize: cell * (polishedClues ? 0.38 : 0.42),
        fontWeight: FontWeight.w700,
        color: polishedClues && focused
            ? scheme.onTertiaryContainer
            : scheme.onSurfaceVariant,
      ),
    );
    return SizedBox(
      width: cell,
      height: cell,
      child: Center(
        child: !polishedClues || !visible
            ? label
            : Container(
                width: cell * .88,
                height: cell * .72,
                padding: EdgeInsets.symmetric(horizontal: cell * .08),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: focused
                      ? scheme.tertiaryContainer
                      : scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(cell * .13),
                  border: Border.all(
                    color: focused ? scheme.tertiary : scheme.outlineVariant,
                  ),
                ),
                child: FittedBox(fit: BoxFit.scaleDown, child: label),
              ),
      ),
    );
  }

  Widget _cell(
    ColorScheme scheme,
    int r,
    int c,
    double cell,
    GameColors roles,
    bool ring,
  ) {
    final v = grid[r][c];
    final isGiven = given[r][c];
    final mask = r < marks.length && c < marks[r].length ? marks[r][c] : 0;
    final paint = r < colors.length && c < colors[r].length
        ? colors[r][c]
        : noSudokuColor;
    // Подсветка — та же, что на доске лестницы (`highlight.dart`, перенос cellBackground веба).
    final look = sudokuCellLook(grid, board.solution, selected, r, c);
    final tap = onTap;
    return SizedBox(
      width: cell,
      height: cell,
      child: Material(
        color: sudokuCellBackground(
          look,
          colors: roles,
          surface: roles.cell,
          dark: scheme.brightness == Brightness.dark,
          mark: paint >= 0 && paint < sudokuColorCount
              ? cellColors[paint]
              : null,
          ring: ring,
        ),
        child: InkWell(
          key: Key('${tap == null ? 'setup-' : ''}cell_${r}_$c'),
          onTap: tap == null ? null : () => tap(r, c),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: _side(
                  roles,
                  r == 0 || (board.br > 1 && r % board.br == 0),
                ),
                left: _side(roles, c % board.bc == 0),
                bottom: _side(roles, r == board.n - 1),
                right: _side(roles, c == board.n - 1),
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (towerArtwork && v > 0)
                  IgnorePointer(
                    child: CustomPaint(
                      key: Key('tower-art-${r}_$c'),
                      painter: _TowerFacade(
                        floors: v,
                        maxFloors: board.n,
                        roles: roles,
                        focus: look.selected,
                      ),
                    ),
                  ),
                Align(
                  alignment: towerArtwork && v > 0
                      ? const Alignment(.83, -.76)
                      : Alignment.center,
                  child: v == 0 && mask != 0
                      ? PencilMarksLayer(
                          key: Key('marks_${r}_$c'),
                          mask: mask,
                          value: v,
                          cell: cell,
                          color: look.selected && !ring
                              ? roles.onStrong
                              : roles.notesInk,
                          highlight: help?.highlight ?? 0,
                          highlightColor: roles.highlight,
                        )
                      : DecoratedBox(
                          decoration: towerArtwork && v > 0
                              ? BoxDecoration(
                                  color: roles.cell.withValues(alpha: .91),
                                  borderRadius: BorderRadius.circular(4),
                                )
                              : const BoxDecoration(),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: towerArtwork ? cell * .063 : 0,
                            ),
                            child: Text(
                              v == 0 ? '' : '$v',
                              style: TextStyle(
                                fontSize: cell * (towerArtwork ? .34 : .50),
                                fontWeight: isGiven || towerArtwork
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: sudokuDigitInk(
                                  look,
                                  given: isGiven,
                                  colors: roles,
                                  ring: ring || towerArtwork,
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
                if (help != null)
                  SudokuCellHelp(help: help!, r: r, c: c, size: cell),
                // «Аврора», лист 11: выбор — кольцо роли `selected`, а не заливка (как на доске лестницы).
                if (ring && look.selected && !look.wrong)
                  IgnorePointer(
                    child: Container(
                      key: Key('aurora-ring_${r}_$c'),
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        border: Border.all(color: roles.selected, width: 2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  BorderSide _side(GameColors roles, bool thick) => BorderSide(
    color: thick ? roles.boardLineStrong : roles.boardLine,
    width: thick ? 1.6 : 0.5,
  );

  /// Знаки неравенств — поверх сетки, ровно в стыках клеток.
  List<Widget> _signs(ColorScheme scheme, double cell) {
    final u = board.geometry.unequal;
    if (u == null) return const [];
    final out = <Widget>[];
    final size = cell * 0.44;

    for (var r = 0; r < board.n; r++) {
      for (var c = 0; c < board.n; c++) {
        final h = c < board.n - 1 ? u.h[r][c] : 0;
        if (h != 0) {
          out.add(
            Positioned(
              left: (c + 1) * cell - size / 2,
              top: r * cell + (cell - size) / 2,
              width: size,
              height: size,
              child: _sign(scheme, h == 1 ? '‹' : '›', size),
            ),
          );
        }
        final v = r < board.n - 1 ? u.v[r][c] : 0;
        if (v != 0) {
          out.add(
            Positioned(
              left: c * cell + (cell - size) / 2,
              top: (r + 1) * cell - size / 2,
              width: size,
              height: size,
              child: _sign(scheme, v == 1 ? '⌃' : '⌄', size),
            ),
          );
        }
      }
    }
    return out;
  }

  Widget _sign(ColorScheme scheme, String glyph, double size) => DecoratedBox(
    decoration: BoxDecoration(color: scheme.surface, shape: BoxShape.circle),
    child: Center(
      child: Text(
        glyph,
        style: TextStyle(
          fontSize: size * 0.9,
          height: 1,
          fontWeight: FontWeight.w900,
          color: scheme.tertiary,
        ),
      ),
    ),
  );
}

class _TowerFacade extends CustomPainter {
  const _TowerFacade({
    required this.floors,
    required this.maxFloors,
    required this.roles,
    required this.focus,
  });

  final int floors, maxFloors;
  final GameColors roles;
  final bool focus;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final bottom = h * .88;
    final level = h * .65 / maxFloors;
    final top = bottom - level * floors;
    final face = Rect.fromLTRB(w * .17, top, w * .65, bottom);
    final delta = Offset(w * .15, -h * .08);
    final tone = focus ? roles.reward : roles.link;
    final brush = Paint();
    canvas.drawPath(
      Path()..addPolygon([
        face.topLeft,
        face.topRight,
        face.topRight + delta,
        face.topLeft + delta,
      ], true),
      brush..color = Color.lerp(roles.cell, tone, .49)!,
    );
    canvas.drawPath(
      Path()..addPolygon([
        face.topRight,
        face.bottomRight,
        face.bottomRight + delta,
        face.topRight + delta,
      ], true),
      brush..color = Color.lerp(roles.cell, tone, .77)!,
    );
    canvas.drawRect(face, brush..color = Color.lerp(roles.cell, tone, .44)!);
    for (var i = 0; i < floors; i++) {
      final y = bottom - (i + .5) * level;
      for (final x in [.24, .49]) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(w * x, y),
            width: w * .09,
            height: level * .45,
          ),
          brush..color = roles.cell.withValues(alpha: .9),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TowerFacade old) =>
      old.floors != floors ||
      old.maxFloors != maxFloors ||
      old.roles != roles ||
      old.focus != focus;
}
