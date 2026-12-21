import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/l10n.dart';
import 'soft_entry.dart';

/// Учебный фрагмент мягкого входа: несколько клеток реальной ситуации и
/// ОДИН показываемый ход. Фрагмент — не полная доска и не зачёт: кнопка
/// «Показать ход» раскрывает ответ, «Дальше» открывает самостоятельную доску.
///
/// Цвета — только роли темы и `GameColors`, как у `TowersRuleExample`
/// (сторож `hardcoded_colors_ratchet_test`).
class SoftEntryDemoPanel extends StatefulWidget {
  const SoftEntryDemoPanel({
    super.key,
    required this.demo,
    required this.onContinue,
  });

  final SoftEntryDemo demo;
  final VoidCallback onContinue;

  @override
  State<SoftEntryDemoPanel> createState() => _SoftEntryDemoPanelState();
}

class _SoftEntryDemoPanelState extends State<SoftEntryDemoPanel> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              L.t('softEntryDemoTitle'),
              key: const Key('soft-entry-demo-title'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              L.t(widget.demo.ruleKey),
              key: const Key('soft-entry-demo-rule'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 18),
            _Fragment(demo: widget.demo, shown: _shown),
            const SizedBox(height: 18),
            if (!_shown)
              FilledButton.tonalIcon(
                key: const Key('soft-entry-show-move'),
                onPressed: () => setState(() => _shown = true),
                icon: const Icon(Icons.visibility_outlined),
                label: Text(L.t('softEntryShowMove')),
              )
            else
              FilledButton.icon(
                key: const Key('soft-entry-continue'),
                onPressed: widget.onContinue,
                icon: const Icon(Icons.arrow_forward),
                label: Text(L.t('softEntryContinue')),
              ),
          ],
        ),
      ),
    );
  }
}

class _Fragment extends StatelessWidget {
  const _Fragment({required this.demo, required this.shown});

  final SoftEntryDemo demo;
  final bool shown;

  static const _cell = 52.0;

  /// Метки, чьи цветовые клетки рисуются кругами (колышки, шар, лампа).
  static const _circleMarks = {
    SoftEntryDemoMark.pegJump,
    SoftEntryDemoMark.inertiaSlide,
    SoftEntryDemoMark.lightBeam,
    SoftEntryDemoMark.guessFeedback,
  };

  /// Метки, чьи цветовые клетки — заливка (области, цвета, группы).
  static const _fillMarks = {
    SoftEntryDemoMark.mosaicClue,
    SoftEntryDemoMark.patternClue,
    SoftEntryDemoMark.rangeArea,
    SoftEntryDemoMark.palisadeRegion,
    SoftEntryDemoMark.mapColours,
    SoftEntryDemoMark.floodFill,
    SoftEntryDemoMark.sameGroup,
  };

  Color _toneFill(int tone, GameColors roles, ColorScheme scheme) =>
      switch (tone) {
        1 => scheme.primary,
        2 => scheme.tertiary,
        3 => roles.highlight,
        9 => scheme.onSurface,
        _ => scheme.surfaceContainerHighest,
      };

  Color _toneInk(int tone, GameColors roles, ColorScheme scheme) =>
      switch (tone) {
        1 => scheme.onPrimary,
        2 => scheme.onTertiary,
        3 => roles.onStrong,
        9 => scheme.surface,
        _ => scheme.onSurface,
      };

  @override
  Widget build(BuildContext context) {
    final roles = GameColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final rows = <Widget>[];
    for (var r = 0; r < demo.rows.length; r++) {
      final cells = <Widget>[];
      for (var c = 0; c < demo.rows[r].length; c++) {
        cells.add(_cellBox(context, r, c, roles, scheme));
        if (demo.mark == SoftEntryDemoMark.unequalSign && r == 0 && c == 0) {
          cells.add(Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '<',
              key: const Key('soft-demo-sign'),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ));
        }
      }
      rows.add(Row(mainAxisSize: MainAxisSize.min, children: cells));
    }
    final grid = Column(mainAxisSize: MainAxisSize.min, children: rows);
    final outlined = demo.outlineOnReveal && shown;
    final arrow = shown ? demo.arrow : null;
    final framed = Container(
      key: const Key('soft-entry-demo-fragment'),
      decoration: demo.mark == SoftEntryDemoMark.soloBlock || outlined
          ? BoxDecoration(
              border: Border.all(color: roles.boardLineStrong, width: 2),
              borderRadius: BorderRadius.circular(8),
            )
          : null,
      padding: demo.mark == SoftEntryDemoMark.soloBlock || outlined
          ? const EdgeInsets.all(6)
          : EdgeInsets.zero,
      child: arrow != null
          ? CustomPaint(
              painter: _ArrowPainter(
                arrow: arrow,
                cell: _cell,
                color: scheme.onSurfaceVariant,
              ),
              child: grid,
            )
          : grid,
    );
    return switch (demo.mark) {
      SoftEntryDemoMark.towersClues => Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _clue(context, '2', const Key('soft-demo-clue-left'), roles, scheme),
            const SizedBox(width: 8),
            framed,
            const SizedBox(width: 8),
            _clue(context, '1', const Key('soft-demo-clue-right'), roles, scheme),
          ],
        ),
      SoftEntryDemoMark.keenCage => Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: roles.boardLineStrong, width: 2),
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.all(6),
              child: framed,
            ),
            Positioned(
              top: -10,
              left: 4,
              child: Container(
                key: const Key('soft-demo-cage'),
                color: scheme.surface,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  '3+',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ),
          ],
        ),
      SoftEntryDemoMark.patternClue ||
      SoftEntryDemoMark.tentsPair ||
      SoftEntryDemoMark.palisadeRegion =>
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (demo.clue case final clue?) ...[
              _clue(context, clue, const Key('soft-demo-clue'), roles, scheme),
              const SizedBox(width: 8),
            ],
            framed,
          ],
        ),
      _ => framed,
    };
  }

  Widget _cellBox(
    BuildContext context,
    int row,
    int col,
    GameColors roles,
    ColorScheme scheme,
  ) {
    final cell = demo.rows[row][col];
    final hidden = cell.reveal && !shown;
    final cleared = shown && cell.clears;
    // Тон показа: у заливки «Наводнения» клетки принимают цвет хода.
    final revealTone = demo.rows
        .expand((r) => r)
        .where((c) => c.reveal)
        .map((c) => c.tone)
        .firstOrNull;
    final tone = hidden || cleared
        ? 0
        : shown && cell.recolours
            ? (revealTone ?? cell.tone)
            : cell.tone;
    final digit = hidden || cleared ? null : cell.digit;
    final glyph = hidden ? cell.beforeGlyph : cleared ? null :
        shown ? (cell.afterGlyph ?? cell.glyph) : cell.glyph;
    final circle = _circleMarks.contains(demo.mark) && digit == null;
    final filled = _fillMarks.contains(demo.mark) ||
        demo.mark == SoftEntryDemoMark.lightBeam ||
        tone == 9;
    final isAnswer = cell.reveal && shown;
    final fill = tone != 0
        ? _toneFill(tone, roles, scheme)
        : isAnswer
            ? roles.highlight
            : filled
                ? scheme.surfaceContainerHighest
                : scheme.surfaceContainerHighest;
    final ink = tone != 0
        ? _toneInk(tone, roles, scheme)
        : isAnswer
            ? scheme.onPrimaryContainer
            : scheme.onSurface;
    return Container(
      key: Key('soft-demo-cell-$row-$col'),
      width: _cell,
      height: _cell,
      margin: const EdgeInsets.all(2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: circle ? null : fill,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(6),
        border: Border.all(
          color: circle && tone != 0 ? _toneFill(tone, roles, scheme) : roles.boardLine,
          width: circle ? 3 : 1,
        ),
      ),
      child: glyph != null
          ? Text(
              glyph,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            )
          : digit == null
              ? const SizedBox.shrink()
              : Text(
                  '$digit',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
    );
  }

  Widget _clue(
    BuildContext context,
    String label,
    Key key,
    GameColors roles,
    ColorScheme scheme,
  ) =>
      Container(
        key: key,
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: roles.boardLineStrong),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
        ),
      );
}

/// Стрелка показываемого хода поверх фрагмента: от центра клетки к центру.
class _ArrowPainter extends CustomPainter {
  const _ArrowPainter({
    required this.arrow,
    required this.cell,
    required this.color,
  });

  final SoftEntryDemoArrow arrow;
  final double cell;
  final Color color;

  Offset _center(int row, int col) => Offset(
        col * (cell + 4) + cell / 2 + 2,
        row * (cell + 4) + cell / 2 + 2,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final from = _center(arrow.fromRow, arrow.fromCol);
    final to = _center(arrow.toRow, arrow.toCol);
    if (from == to) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final direction = (to - from);
    final unit = direction / direction.distance;
    final start = from + unit * (cell / 2);
    final end = to - unit * (cell / 2);
    canvas.drawLine(start, end, paint);
    final wing = Offset(-unit.dy, unit.dx) * 7;
    canvas.drawLine(end, end - unit * 12 + wing, paint);
    canvas.drawLine(end, end - unit * 12 - wing, paint);
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter old) =>
      old.arrow != arrow || old.color != color;
}
