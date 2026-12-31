// Банк досок с одним путём: dart run tools/gen_world_trails.dart <режим|all> [зерно]
// Перебираются все пути из начала; доска идёт в банк, если до конца доходит один.
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/world_loops/mode.dart';
import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/trails.dart';

class TooDeep implements Exception {}

class Gen {
  Gen(this.rule, int seed) : rng = Random(seed);
  final TrailRule rule;
  final Random rng;
  int _budget = 0;

  /// Все пути из начала; [visit] возвращает false, чтобы остановиться.
  void _walk(LoopBoard b, bool Function(List<int> path) visit, {bool shuffled = false}) {
    final path = [rule.first(b)];
    final signsAt = {for (final c in b.clues) if (c.kind == 'let') c.at: c.text};
    final end = b.clues.where((c) => c.kind == 'finish').firstOrNull?.at;
    final numbers = [for (final c in b.clues) if (c.kind == 'num') c];
    var open = true;
    void go(int met) {
      if (--_budget < 0) throw TooDeep();
      open = visit(path);
      if (!open || path.last == end) return;
      final next = rule.near(b.grid, path.last);
      if (shuffled) next.shuffle(rng);
      for (final n in next) {
        if (!open) return;
        if (!rule.fits(b, path, n)) continue;
        final sign = signsAt[n];
        if (sign != null && TrailRule.signs[met % 4] != sign) continue;
        path.add(n);
        final fine = rule.touching(b, path).isEmpty &&
            (rule != TrailRule.nagastra || rule.disarmed(b, path).isEmpty) &&
            numbers.every((c) => rule.near(b.grid, c.at).where(path.contains).length <= c.n);
        if (fine) go(met + (sign == null ? 0 : 1));
        path.removeLast();
      }
    }

    go(0);
  }

  int count(LoopBoard b) {
    _budget = 600000;
    var found = 0;
    _walk(b, (path) {
      if (rule.isSolved(b, WorldState(cells: path))) found++;
      return found < 2;
    });
    return found;
  }

  LoopBoard? attempt(int w, int h, double keep) {
    final g = LoopGrid(w, h);
    final from = rng.nextInt(g.size);
    // Регионы и оружие «Нагастры» раздаются до пути: путь ищется среди верных.
    var regions = '';
    final weapons = <LoopClue>[];
    if (rule == TrailRule.nagastra) {
      final owner = List.filled(g.size, -1);
      final count = 3 + rng.nextInt(2);
      for (var i = 0; i < count; i++) {
        owner[rng.nextInt(g.size)] = i;
      }
      while (owner.contains(-1)) {
        final c = rng.nextInt(g.size);
        if (owner[c] >= 0) continue;
        final near = [for (final n in g.neighbours(c)) if (owner[n] >= 0) owner[n]];
        if (near.isNotEmpty) owner[c] = near[rng.nextInt(near.length)];
      }
      regions = owner.map((i) => String.fromCharCode(65 + i)).join();
      for (var c = 0; c < g.size; c++) {
        if (c != from && rng.nextDouble() < .3) weapons.add(LoopClue(rng.nextBool() ? 'mine' : 'star', c));
      }
    }
    final empty = LoopBoard(w: w, h: h, regions: regions, clues: [LoopClue('start', from), ...weapons]);
    List<int>? best;
    var seen = 0;
    _budget = 40000;
    final long = g.size * (rule == TrailRule.triangleMaze ? .5 : rule == TrailRule.nagastra ? .33 : .38);
    _walk(empty, (path) {
      if (path.length >= long && rng.nextInt(++seen) == 0) best = [...path];
      return seen < 120;
    }, shuffled: true);
    final path = best;
    if (path == null) return null;
    final ends = [LoopClue('start', path.first), LoopClue('finish', path.last)];
    LoopBoard make(List<LoopClue> clues) => LoopBoard(
      w: w,
      h: h,
      regions: regions,
      clues: [...ends, ...clues]..sort((a, z) => a.at.compareTo(z.at)),
      blocked: {for (final c in clues) if (c.kind == 'num') c.at},
      words: [path.join('.')],
    );
    if (rule == TrailRule.nagastra) {
      final b = make(weapons.where((c) => c.at != path.last).toList());
      return count(b) == 1 ? b : null;
    }
    var clues = <LoopClue>[];
    if (rule == TrailRule.hexPath) {
      final spots = [for (var i = 1; i + 1 < path.length; i++) i]..shuffle(rng);
      final used = (spots.take(max(3, path.length ~/ 2)).toList())..sort();
      clues = [for (final (k, i) in used.indexed) LoopClue('let', path[i], text: TrailRule.signs[k % 4])];
      final b = make(clues);
      return count(b) == 1 ? b : null; // Знак нельзя убрать, не сбив порядок остальных.
    }
    clues = [
      for (var c = 0; c < g.size; c++)
        if (!path.contains(c)) LoopClue('num', c, n: rule.near(g, c).where(path.contains).length),
    ];
    var b = make(clues);
    if (count(b) != 1) return null;
    for (final clue in [...clues]..shuffle(rng)) {
      if (rng.nextDouble() < keep) continue;
      final less = make(clues.where((c) => c != clue).toList());
      if (count(less) == 1) {
        clues = clues.where((c) => c != clue).toList();
        b = less;
      }
    }
    return b;
  }
}

void main(List<String> args) {
  final seed = args.length > 1 ? int.parse(args[1]) : 20261230;
  final rules = args.first == 'all' ? TrailRule.values : [for (final n in args.first.split(',')) TrailRule.values.byName(n)];
  for (final rule in rules) {
    final clock = Stopwatch()..start();
    final sizes = switch (rule) {
      TrailRule.triangleMaze => const [(7, 3), (7, 3), (7, 3), (7, 4), (7, 4), (9, 4), (9, 4), (9, 5), (9, 5), (9, 5), (9, 5)],
      _ => const [(4, 4), (4, 4), (4, 4), (5, 4), (5, 5), (5, 5), (5, 5), (6, 5), (6, 5), (6, 6), (6, 6)],
    };
    final gen = Gen(rule, seed + rule.index);
    final rows = <String>[];
    for (final (level, (w, h)) in sizes.indexed) {
      LoopBoard? best;
      while (clock.elapsed.inSeconds < 10 * (level + 1)) {
        try {
          best = gen.attempt(w, h, max(0, .45 - level * .05));
        } on TooDeep {
          best = null;
        }
        if (best != null && !rows.contains(best.encode())) break;
        best = null;
      }
      if (best == null) {
        stderr.writeln('  ${rule.name}: уровень $level ($w×$h) не найден');
      } else {
        rows.add(best.encode());
      }
    }
    File('tools/world_loops/${rule.slug}.txt').writeAsStringSync('${rows.join('\n')}\n');
    stdout.writeln('${rule.ww} ${rule.name}: ${rows.length} досок, ${clock.elapsed.inSeconds} с');
  }
}
