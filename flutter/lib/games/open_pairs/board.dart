import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import '../../shell/l10n.dart';
import 'model.dart';

class OpenPairsBoard extends StatelessWidget {
  const OpenPairsBoard({
    super.key,
    required this.puzzle,
    this.found = const {},
    this.wrong = const {},
    this.selected,
    this.onPick,
  });

  final OpenPairsPuzzle puzzle;
  final Set<int> found, wrong;
  final int? selected;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    final palette = GamePlaySurface.boardOf(context);
    final columns = puzzle.pictures.length <= 9 ? 3 : 4;
    final rows = (puzzle.pictures.length / columns).ceil();
    const gap = 7.0;
    return LayoutBuilder(
      builder: (context, box) {
        final cell = math.min(
          (box.maxWidth - (columns - 1) * gap) / columns,
          (box.maxHeight - (rows - 1) * gap) / rows,
        );
        if (cell <= 0 || !cell.isFinite) return const SizedBox.shrink();
        return Center(
          child: SizedBox(
            width: columns * cell + (columns - 1) * gap,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final (index, pattern) in puzzle.pictures.indexed)
                  SizedBox.square(
                    dimension: cell,
                    child: Semantics(
                      key: ValueKey('open-pairs-card-$index'),
                      button: onPick != null && !found.contains(index),
                      selected: found.contains(index) || selected == index,
                      label: _label(pattern, index),
                      child: Material(
                        color: wrong.contains(index)
                            ? palette.wrongFill
                            : palette.cell,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                          side: BorderSide(
                            color: wrong.contains(index)
                                ? palette.wrongInk
                                : found.contains(index)
                                ? palette.correct
                                : selected == index
                                ? palette.selected
                                : palette.boardLineStrong,
                            width:
                                wrong.contains(index) ||
                                    found.contains(index) ||
                                    selected == index
                                ? 2
                                : .75,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(11),
                          onTap: onPick == null || found.contains(index)
                              ? null
                              : () => onPick!(index),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Padding(
                                padding: EdgeInsets.all(cell * .13),
                                child: CustomPaint(
                                  painter: _PicturePainter(
                                    pattern,
                                    puzzle.side,
                                    palette.link,
                                    palette.onCell,
                                    palette.boardLine,
                                  ),
                                ),
                              ),
                              if (found.contains(index))
                                Positioned(
                                  right: 2,
                                  top: 2,
                                  child: Icon(
                                    Icons.check_circle_rounded,
                                    size: math.min(18, cell * .22),
                                    color: palette.correct,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _label(String picture, int index) {
    final names = [
      L.t('worldOpenPairsEmpty'),
      L.t('worldOpenPairsDot'),
      L.t('worldOpenPairsSquare'),
    ];
    final rows = [
      for (var row = 0; row < puzzle.side; row++)
        [
          for (var column = 0; column < puzzle.side; column++)
            names[int.parse(picture[row * puzzle.side + column])],
        ].join(', '),
    ];
    return L.f('worldOpenPairsCard', {
      'index': '${index + 1}',
      'pattern': rows.join('; '),
    });
  }
}

class _PicturePainter extends CustomPainter {
  const _PicturePainter(
    this.pattern,
    this.side,
    this.dot,
    this.square,
    this.grid,
  );

  final String pattern;
  final int side;
  final Color dot, square, grid;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.shortestSide / side;
    final background = Paint()
      ..color = grid.withValues(alpha: .4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .65;
    final figure = Paint();
    for (var row = 0; row < side; row++) {
      for (var column = 0; column < side; column++) {
        final rect = Rect.fromLTWH(column * cell, row * cell, cell, cell);
        canvas.drawRect(rect, background);
        switch (pattern[row * side + column]) {
          case '1':
            canvas.drawCircle(rect.center, cell * .29, figure..color = dot);
          case '2':
            canvas.drawRect(
              Rect.fromCenter(
                center: rect.center,
                width: cell * .54,
                height: cell * .54,
              ),
              figure..color = square,
            );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PicturePainter old) =>
      old.pattern != pattern ||
      old.side != side ||
      old.dot != dot ||
      old.square != square ||
      old.grid != grid;
}
