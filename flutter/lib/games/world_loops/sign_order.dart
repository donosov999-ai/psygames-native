import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import 'field.dart' show loopSign;
import 'model.dart';
import 'paths.dart';
import 'trails.dart';

/// До какого знака ряда уже доведена линия.
/// [done] — пройденные места, [tip] — последнее, [wrong] — знак, на котором
/// линия разошлась с рядом.
typedef SignProgress = ({Set<int> done, int? tip, int? wrong});

const noSigns = (done: <int>{}, tip: null, wrong: null);

/// Петлю начинают с любого места и ведут в любую сторону, поэтому встреченные
/// знаки ищутся как кусок замкнутого ряда. Из подходящих мест берётся первое.
SignProgress signProgress(LoopBoard b, int edges, int? tip) {
  final row = b.words.join();
  final paths = linePaths(b.grid, edges);
  if (paths == null || paths.isEmpty) return noSigns;
  final own =
      paths.where((p) => p.first == tip || p.last == tip).firstOrNull ??
      paths.reduce((a, z) => z.length > a.length ? z : a);
  final walk = own.first == tip && own.last != tip ? own.reversed : own;
  final sign = {
    for (final c in b.clues)
      if (c.kind == 'chr') c.at: c.text,
  };
  final met = [for (final c in walk) ?sign[c]];
  if (met.isEmpty) return noSigns;
  final n = row.length;
  var best = <int>[];
  for (final way in const [1, -1]) {
    for (var from = 0; from < n; from++) {
      final hit = <int>[];
      for (var i = 0; i < met.length && i < n; i++) {
        final at = (from + way * i) % n;
        if (row[at] != met[i]) break;
        hit.add(at);
      }
      if (hit.length > best.length) best = hit;
    }
  }
  final torn = best.length < met.length && best.length < n;
  final way = best.length > 1 ? best[1] - best[0] : 1;
  return (
    done: best.toSet(),
    tip: best.lastOrNull,
    wrong: torn && best.isNotEmpty ? (best.last + way) % n : null,
  );
}

/// На сотах путь один и начинается в известной клетке, а ряд идёт по кругу.
const cycleSigns = '${TrailRule.signs}${TrailRule.signs}';
SignProgress cycleProgress(LoopBoard b, List<int> path) {
  final sign = {
    for (final c in b.clues)
      if (c.kind == 'let') c.at: c.text,
  };
  final met = [for (final c in path) ?sign[c]];
  const n = cycleSigns.length;
  for (final (i, s) in met.indexed) {
    if (s == cycleSigns[i % n]) continue;
    return (
      done: {for (var k = i - i % n; k < i; k++) k % n},
      tip: i % n == 0 ? null : i % n - 1,
      wrong: i % n,
    );
  }
  if (met.isEmpty) return noSigns;
  final tip = (met.length - 1) % n;
  return (done: {for (var k = 0; k <= tip; k++) k}, tip: tip, wrong: null);
}

/// Образец, по которому человек сверяется всю партию: ряд знаков под полем.
/// Знак не мельче [mark] (стандарт игры, правило 23), пройденные выделены.
class SignOrder extends StatelessWidget {
  const SignOrder(this.signs, {super.key, this.progress = noSigns});
  final String signs;
  final SignProgress progress;

  static const mark = 32.0;
  static const _pitch = 34.0, _row = 40.0, _edge = 6.0;

  static int _per(int count, double width) {
    final fit = math.max(1, ((width - 2 * _edge) / _pitch).floor());
    return (count / (count / fit).ceil()).ceil();
  }

  static double height(int count, double width) =>
      (count / _per(count, width)).ceil() * _row + 2 * _edge + 2; // и рамка

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final colors = GamePlaySurface.boardOf(context);
      final per = _per(signs.length, box.maxWidth);
      return Container(
        height: height(signs.length, box.maxWidth),
        padding: const EdgeInsets.all(_edge),
        decoration: BoxDecoration(
          color: colors.cell,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.boardLine),
        ),
        child: Column(
          children: [
            for (var from = 0; from < signs.length; from += per)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (
                    var i = from;
                    i < math.min(from + per, signs.length);
                    i++
                  )
                    _tile(
                      i,
                      colors,
                      math.min(44, (box.maxWidth - 2 * _edge - 2) / per),
                    ),
                ],
              ),
          ],
        ),
      );
    },
  );

  Widget _tile(int i, GameColors colors, double width) {
    final done = progress.done.contains(i), bad = progress.wrong == i;
    final fill = bad ? colors.wrong : colors.link;
    return Container(
      key: ValueKey('world-sign-$i'),
      width: width,
      height: _row,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: done || bad ? fill.withValues(alpha: .28) : null,
        borderRadius: BorderRadius.circular(8),
        border: progress.tip == i || bad
            ? Border.all(
                color: fill,
                width: 2.5,
                strokeAlign: BorderSide.strokeAlignInside,
              )
            : null,
      ),
      child: OverflowBox(
        maxWidth: mark,
        maxHeight: mark,
        child: Icon(loopSign(signs[i]), size: mark, color: colors.onCell),
      ),
    );
  }
}
