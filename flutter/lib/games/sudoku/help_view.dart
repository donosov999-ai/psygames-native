import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/l10n.dart';
import 'helpers.dart';

/// ВИД ПОМОЩНИКОВ «СУДОКУ» — по кадрам, утверждённым Денисом 25.12.2026.

/// Что доске показать: цифра, чьи пометки подсвечены, мешающая клетка, объяснение подсказки.
class SudokuBoardHelp {
  const SudokuBoardHelp({this.highlight = 0, this.conflict, this.hint});

  final int highlight;
  final SudokuCellRef? conflict;
  final SudokuHintReason? hint;
}

/// Слой помощников поверх содержимого клетки: красная помеха, затемнение вне области, «×».
class SudokuCellHelp extends StatelessWidget {
  const SudokuCellHelp({super.key, required this.help, required this.r, required this.c, required this.size});

  final SudokuBoardHelp help;
  final int r, c;
  final double size;

  @override
  Widget build(BuildContext context) {
    final at = (r: r, c: c), why = help.hint;
    final gc = GameColors.of(context);
    Widget fill(Color color, String name, [Widget? child]) => IgnorePointer(
          child: ColoredBox(key: Key('$name-${r}_$c'), color: color, child: child),
        );
    if (help.conflict == at) return fill(gc.wrong.withValues(alpha: 0.38), 'help-conflict');
    if (why == null) return const SizedBox.shrink();
    if (why.blockers.contains(at)) return fill(gc.highlight.withValues(alpha: 0.38), 'help-blocker');
    if (why.crossed.contains(at)) {
      return fill(
        Colors.transparent,
        'help-cross',
        Center(child: Icon(Icons.close, size: size * 0.5, color: gc.wrong)),
      );
    }
    if (why.area.contains(at)) return const SizedBox.shrink();
    return fill(Theme.of(context).colorScheme.surface.withValues(alpha: 0.62), 'help-dim');
  }
}

/// Объяснение подсказки на месте клавиш. Подсказка потрачена при показе; «Поставить» и повторный показ бесплатны.
class SudokuHintPanel extends StatelessWidget {
  const SudokuHintPanel({
    super.key,
    required this.why,
    required this.glyph,
    required this.onClose,
    required this.onPlace,
  });

  final SudokuHintReason why;
  final String Function(int) glyph;
  final VoidCallback onClose;
  final VoidCallback? onPlace;

  @override
  Widget build(BuildContext context) {
    final d = glyph(why.digit);
    final (title, text) = switch (why.unit) {
      SudokuUnit.box => (L.t('sudokuHintTitleBox'), L.f('teachSudokuHiddenBox', {'d': d})),
      SudokuUnit.row => (L.t('sudokuHintTitleRow'), L.f('teachSudokuHiddenRow', {'d': d, 'n': '${why.r + 1}'})),
      SudokuUnit.col => (L.t('sudokuHintTitleCol'), L.f('teachSudokuHiddenCol', {'d': d, 'n': '${why.c + 1}'})),
      null when why.plain => (L.t('btn_hint'), L.f('teachSudokuPlain', {'d': d})),
      null => (L.t('sudokuHintTitleCell'), L.f('teachSudokuNaked', {'d': d})),
    };
    final cross = why.crossed.isEmpty ? '' : ' ${L.f('sudokuHintCross', {'d': d})}';
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 6, 8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              IconButton(
                key: const Key('sudoku-hint-close'),
                tooltip: L.t('close'),
                visualDensity: VisualDensity.compact,
                onPressed: onClose,
                icon: const Icon(Icons.close, size: 20),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 6),
              child: Text('$text$cross', key: const Key('sudoku-hint-text'), style: const TextStyle(fontSize: 13.5, height: 1.25)),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SizedBox(
                width: double.infinity,
                height: 44,
                child: FilledButton(
                  key: const Key('sudoku-hint-place'),
                  onPressed: onPlace,
                  child: Text(L.f('sudokuHintPlace', {'d': d})),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
