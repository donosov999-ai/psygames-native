import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/l10n.dart';
import '../diogen/logic_model.dart';
import 'model.dart';

class KakuroBoard extends StatelessWidget {
  const KakuroBoard({
    super.key,
    required this.puzzle,
    required this.values,
    this.marks = const [],
    this.selected = -1,
    this.onTap,
  });

  final KakuroPuzzle puzzle;
  final List<int> values, marks;
  final int selected;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final unit = math.min(
            (bounds.maxWidth - 20) / puzzle.width,
            bounds.maxHeight / puzzle.height,
          );
          if (unit <= 0 || !unit.isFinite) return const SizedBox.shrink();
          return Center(
            child: Table(
              defaultColumnWidth: FixedColumnWidth(unit),
              children: [
                for (var row = 0; row < puzzle.height; row++)
                  TableRow(
                    children: [
                      for (var column = 0; column < puzzle.width; column++)
                        SizedBox.square(
                          dimension: unit,
                          child: _square(
                            colors,
                            unit,
                            dark,
                            row * puzzle.width + column,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _square(GameColors colors, double unit, bool dark, int index) {
    if (puzzle.fixed.contains(index)) {
      return _clue(
        colors,
        unit,
        dark,
        puzzle.across[index],
        puzzle.down[index],
      );
    }
    final value = values[index];
    final wrong = value != unentered && puzzle.localConflict(index, values);
    final active = selected == index;
    final notes = marks.isEmpty ? 0 : marks[index];
    final text = value == unentered
        ? [
            for (var digit = 1; digit <= 9; digit++)
              if ((notes & (1 << digit)) != 0) digit,
          ].join(' ')
        : '$value';
    return Semantics(
      key: ValueKey('kakuro-cell-$index'),
      label: L.f('diogenCell', {
        'row': '${index ~/ puzzle.width + 1}',
        'col': '${index % puzzle.width + 1}',
        'value': text.isEmpty ? L.t('puzzleSecondEmpty') : text,
      }),
      button: onTap != null,
      selected: active,
      child: Material(
        color: wrong ? colors.wrongFill : colors.cell,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: wrong
                ? colors.wrongInk
                : active
                ? colors.selected
                : colors.boardLine,
            width: wrong || active ? 2 : .65,
          ),
        ),
        child: InkWell(
          onTap: onTap == null ? null : () => onTap!(index),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(unit * .12),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: unit * (value == unentered ? .28 : .56),
                    color: wrong ? colors.wrongInk : colors.inkPlaced,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _clue(
    GameColors colors,
    double unit,
    bool dark,
    int? across,
    int? down,
  ) {
    final fill = dark
        ? colors.cellAlt
        : Color.lerp(colors.onCell, colors.cell, .15)!;
    final ink = dark ? colors.onCell : colors.cell;
    Widget number(int value) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '$value',
        style: TextStyle(
          color: ink,
          fontSize: unit * .29,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    return Semantics(
      label: [
        if (across != null) L.f('worldKakuroAcross', {'sum': '$across'}),
        if (down != null) L.f('worldKakuroDown', {'sum': '$down'}),
      ].join(', '),
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          border: Border.all(color: colors.boardLine, width: .65),
        ),
        child: CustomPaint(
          painter: across == null && down == null
              ? null
              : _Diagonal(Color.lerp(fill, ink, .55)!),
          child: Stack(
            children: [
              if (across != null)
                Positioned(
                  top: unit * .08,
                  right: unit * .06,
                  width: unit * .47,
                  height: unit * .38,
                  child: number(across),
                ),
              if (down != null)
                Positioned(
                  bottom: unit * .08,
                  left: unit * .06,
                  width: unit * .47,
                  height: unit * .38,
                  child: number(down),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Diagonal extends CustomPainter {
  const _Diagonal(this.line);

  final Color line;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawLine(
    Offset.zero,
    Offset(size.width, size.height),
    Paint()
      ..color = line
      ..strokeWidth = 1,
  );

  @override
  bool shouldRepaint(_Diagonal old) => old.line != line;
}
