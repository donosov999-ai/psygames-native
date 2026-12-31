// Судоку с одним условием: dart run tools/gen_world_sudoku.dart <режим> [секунд]
// Решённое поле → отметки по нему → цифры снимаются, пока ответ один. Каждая
// доска без своего условия имеет второй ответ: условие нужно для решения.
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/sudoku_rules.dart';

late Random rnd;

/// До [limit] ответов; null — не уложились в [work] узлов.
List<List<int>>? solve(
  SudokuJudge j,
  List<int> from, {
  int limit = 2,
  int work = 3000,
  bool shuffle = false,
}) {
  final found = <List<int>>[];
  var left = work;
  List<int> can(List<int> v, int c) {
    final out = <int>[];
    for (var d = 1; d <= 9; d++) {
      v[c] = d;
      if (j.fits(v, c)) out.add(d);
    }
    v[c] = 0;
    return out;
  }

  bool go(List<int> v) {
    int? pick;
    var choice = const <int>[];
    for (var again = true; again;) {
      again = false;
      pick = null;
      for (final c in j.inner) {
        if (v[c] != 0) continue;
        final d = can(v, c);
        if (d.isEmpty) return true;
        if (d.length == 1) {
          v[c] = d.single;
          again = true;
        } else if (pick == null || d.length < choice.length) {
          pick = c;
          choice = d;
        }
      }
    }
    if (pick == null) {
      if (j.ok(v)) found.add([...v]);
      return found.length < limit;
    }
    if (--left < 0) return false;
    if (shuffle) choice.shuffle(rnd);
    for (final d in choice) {
      if (!go([...v]..[pick] = d)) return false;
    }
    return true;
  }

  go([...from]);
  return left < 0 && found.length < limit ? null : found;
}

LoopBoard board(
  SudokuRule rule,
  List<LoopClue> clues, {
  Set<int> shaded = const {},
  List<int>? answer,
}) {
  final w = rule.header ? 10 : 9, from = rule.header ? 1 : 0;
  return LoopBoard(
    w: w,
    h: w,
    regions: [
      for (var y = 0; y < w; y++)
        for (var x = 0; x < w; x++)
          x < from || y < from
              ? '.'
              : String.fromCharCode(
                  65 + (y - from) ~/ 3 * 3 + (x - from) ~/ 3,
                ),
    ].join(),
    shaded: shaded,
    blocked: {
      if (from == 1)
        for (var i = 0; i < w; i++) ...[i, i * w],
    },
    clues: clues,
    words: [if (answer != null) answer.join()],
  );
}

/// Дорожка без самопересечений; диагонали разрешены.
List<int>? walk(
  int length,
  Set<int> used,
  bool Function(List<int> path) ok, {
  bool diagonal = true,
}) {
  final path = [rnd.nextInt(81)];
  if (used.contains(path.first)) return null;
  while (path.length < length) {
    final x = path.last % 9, y = path.last ~/ 9;
    final next = [
      for (var dx = -1; dx < 2; dx++)
        for (var dy = -1; dy < 2; dy++)
          if ((dx != 0 || dy != 0) && (diagonal || dx * dy == 0))
            if (x + dx >= 0 && x + dx < 9 && y + dy >= 0 && y + dy < 9)
              (y + dy) * 9 + x + dx,
    ].where((c) => !path.contains(c) && !used.contains(c)).where((c) {
      // Косой шаг не пересекает ни свою, ни чужую линию.
      final a = path.last ~/ 9 * 9 + c % 9, z = c ~/ 9 * 9 + path.last % 9;
      bool busy(int c) => path.contains(c) || used.contains(c);
      return a == c || z == c || !busy(a) || !busy(z);
    }).toList()
      ..shuffle(rnd);
    final fit = next.where((c) => ok([...path, c])).firstOrNull;
    if (fit == null) return null;
    path.add(fit);
  }
  return path;
}

List<LoopClue>? decor(SudokuRule rule, List<int> v, Set<int> shaded) {
  final g = LoopGrid(rule.header ? 10 : 9, rule.header ? 10 : 9);
  final out = <LoopClue>[];
  final used = <int>{};
  String line(List<int> p) => p.join('.');
  bool holds(String kind, List<int> p) {
    final text = kind == 'tree' ? line(p) : line(p);
    return SudokuJudge(
      rule,
      board(rule, [LoopClue(kind, p.first, text: text)]),
    ).ok(v);
  }

  void lines(int many, int least, int most, String kind, {bool whole = false}) {
    for (var t = 0; t < 4000 && out.length < many; t++) {
      final p = walk(
        least + rnd.nextInt(most - least + 1),
        used,
        (p) => whole || p.length < 3 && rule != SudokuRule.apartLine
            ? true
            : holds(kind, p),
      );
      if (p == null || !holds(kind, p)) continue;
      used.addAll(p);
      out.add(LoopClue(kind, p.first, text: line(p)));
    }
  }

  switch (rule) {
    case SudokuRule.entropic:
      lines(5, 4, 8, 'path');
    case SudokuRule.noThree:
      lines(6, 5, 9, 'path');
    case SudokuRule.apartLine:
      lines(6, 5, 9, 'path');
    case SudokuRule.tunnel:
      lines(6, 3, 6, 'path', whole: true);
    case SudokuRule.missingArrow:
      lines(8, 3, 4, 'path', whole: true);
    case SudokuRule.missingThermo:
      for (var t = 0; t < 6000 && out.length < 7; t++) {
        final p = walk(
          3 + rnd.nextInt(4),
          used,
          (p) => v[p.last] > v[p[p.length - 2]],
        );
        if (p == null) continue;
        // Часть термометров ветвится.
        var text = line(p);
        final own = {...used, ...p};
        if (p.length > 3 && rnd.nextBool()) {
          final at = p[1 + rnd.nextInt(p.length - 2)];
          final near = [
            for (final c in g.neighbours(at))
              if (!own.contains(c) && v[c] > v[at]) c,
          ];
          if (near.isNotEmpty) {
            final c = near[rnd.nextInt(near.length)];
            text = '$text/$at.$c';
            own.add(c);
          }
        }
        used.addAll(own);
        out.add(LoopClue('tree', p.first, text: text));
      }
    case SudokuRule.slot:
      final cells = <List<int>>[];
      for (var y = 0; y < 9; y++) {
        for (var x = 0; x <= 9 - 4; x++) {
          cells
            ..add([for (var k = 0; k < 4; k++) y * 9 + x + k])
            ..add([for (var k = 0; k < 4; k++) (x + k) * 9 + y]);
        }
      }
      cells.shuffle(rnd);
      bool turned(List<int> a, List<int> z) {
        final p = [for (final c in a) v[c]], q = [for (final c in z) v[c]];
        return [
          for (var k = 0; k < 4; k++) k,
        ].any((k) => [for (var i = 0; i < 4; i++) i].every((i) => p[i] == q[(i + k) % 4]));
      }
      var best = <List<int>>[];
      for (final a in cells) {
        final group = [a];
        for (final z in cells) {
          if (group.every((p) => !p.any(z.contains)) && turned(a, z)) {
            group.add(z);
          }
        }
        if (group.length > best.length) best = group;
      }
      if (best.length < 2) return null;
      for (final p in best.take(4)) {
        out.add(LoopClue('same', p.first, text: line(p)));
      }
    case SudokuRule.trishula:
      break; // Трезубцы ставятся до решения поля, см. [forks].
    case SudokuRule.consecutive ||
        SudokuRule.transparent ||
        SudokuRule.termination ||
        SudokuRule.squares:
      final edges = [
        for (var e = 0; e < g.edgeCount; e++)
          if (g.ends(e) case (final a, final z) when pairFits(rule, v[a], v[z]))
            e,
      ]..shuffle(rnd);
      for (final e in rule.allMarked ? edges : edges.take(20)) {
        out.add(LoopClue('dot', e));
      }
    case SudokuRule.enemies || SudokuRule.friends:
      final free = [for (var c = 0; c < 81; c++) c]..shuffle(rnd);
      final d = 1 + rnd.nextInt(9);
      final seen = <int>{};
      for (final c in free) {
        final take = rule == SudokuRule.friends ? v[c] == d : seen.add(v[c]);
        if (take && out.length < 9) out.add(LoopClue('ring', c));
      }
      if (rule == SudokuRule.friends) out.length = 5;
    case SudokuRule.sameNeighbours:
      final free = [for (var c = 0; c < 81; c++) c]..shuffle(rnd);
      for (final c in free) {
        final near = [for (final x in g.neighbours(c)) v[x]];
        if (near.toSet().length < near.length && out.length < 24) {
          out.add(LoopClue('ring', c));
        }
      }
      if (out.length < 12) return null;
    case SudokuRule.search6:
      for (var c = 0; c < 81; c++) {
        for (final (way, dx, dy) in const [
          ('u', 0, -1), ('r', 1, 0), ('d', 0, 1), ('l', -1, 0), //
        ]) {
          final x = c % 9 + dx * v[c], y = c ~/ 9 + dy * v[c];
          if (x < 0 || y < 0 || x > 8 || y > 8) continue;
          if (v[y * 9 + x] == 6) out.add(LoopClue('arr', c, text: way));
        }
      }
      out.shuffle(rnd);
      final seen = <int>{};
      out.retainWhere((c) => seen.add(c.at));
      if (out.length < 5) return null;
    case SudokuRule.weighted:
      for (var c = 0; c < 81; c++) {
        if (rnd.nextInt(3) == 0) shaded.add(c);
      }
      for (var t = 0; t < 900 && out.length < 22; t++) {
        final p = walk(2 + rnd.nextInt(3), used, (p) {
          return p.map((c) => v[c]).toSet().length == p.length;
        }, diagonal: false);
        if (p == null) continue;
        used.addAll(p);
        p.sort();
        final sum = p.fold(0, (s, c) => s + v[c] * (shaded.contains(c) ? 2 : 1));
        out.add(LoopClue('cage', p.first, n: sum, text: line(p)));
      }
      shaded.removeWhere((c) => !used.contains(c));
    case SudokuRule.sandwich:
      for (var k = 1; k < 10; k++) {
        for (final (at, cells) in [
          (k, [for (var y = 1; y < 10; y++) y * 10 + k]),
          (k * 10, [for (var x = 1; x < 10; x++) k * 10 + x]),
        ]) {
          final mid = [
            for (var i = 1; i < 8; i++)
              if (v[cells[i - 1]].isEven && v[cells[i + 1]].isEven) v[cells[i]],
          ]..sort();
          out.add(LoopClue('list', at, text: mid.isEmpty ? '-' : mid.join('.')));
        }
      }
    case SudokuRule.mirror || SudokuRule.escape || SudokuRule.diagonalApart:
      break;
    default:
      return more(rule, v, shaded, lines);
  }
  return out;
}

/// Отметки второй партии: всё снимается с уже решённого поля.
List<LoopClue>? more(
  SudokuRule rule,
  List<int> v,
  Set<int> shaded,
  void Function(int many, int least, int most, String kind, {bool whole}) lines,
) {
  final j = SudokuJudge(rule, board(rule, const []), plain: true);
  final w = j.w, from = j.from;
  final g = LoopGrid(w, w), out = <LoopClue>[];
  int x(int c) => c % w - from;
  int y(int c) => c ~/ w - from;
  List<T> mixed<T>(Iterable<T> all) => [...all]..shuffle(rnd);
  final corners = [for (final c in j.inner) if (x(c) < 8 && y(c) < 8) c];
  final edges = [
    for (var e = 0; e < g.edgeCount; e++)
      if (g.ends(e) case (final a, final z)
          when j.inner.contains(a) && j.inner.contains(z))
        e,
  ];
  final heads = [for (var k = 1; k < 10; k++) ...[k, k * w]];
  void head(int many, LoopClue? Function(int at, List<int> line) make) {
    for (final at in mixed(heads)) {
      final cells = j.own(at);
      final clue = make(at, [for (final c in cells) v[c]]);
      if (clue != null && out.length < many) out.add(clue);
    }
  }

  /// Связные пятна клеток без общих мест.
  List<List<int>> spots(int many, int least, int most, bool Function(List<int>) ok) {
    final used = <int>{}, all = <List<int>>[];
    for (var t = 0; t < 5000 && all.length < many; t++) {
      final spot = [rnd.nextInt(81)];
      if (used.contains(spot.first)) continue;
      final size = least + rnd.nextInt(most - least + 1);
      while (spot.length < size) {
        final next = [
          for (final c in spot)
            for (final z in g.neighbours(c))
              if (!spot.contains(z) && !used.contains(z) && ok([...spot, z])) z,
        ];
        if (next.isEmpty) break;
        spot.add(next[rnd.nextInt(next.length)]);
      }
      if (spot.length < least || !ok(spot)) continue;
      used.addAll(spot);
      all.add(spot..sort());
    }
    return all;
  }

  void zones(List<List<int>> all, [String kind = 'zone']) {
    for (final p in all) {
      out.add(LoopClue(kind, p.first, text: p.join('.')));
    }
  }

  List<int> at4(int c) => [for (final z in j.four(c)) v[z]];
  if (rule.isHundred) {
    // В строке закрашены клетки, чьи числа дают ровно 100.
    for (final row in mixed([for (var k = 0; k < 9; k++) k]).take(7)) {
      final fits = <int>[];
      for (var m = 1; m < 512; m++) {
        var sum = 0, n = 0;
        for (var k = 0; k <= 9; k++) {
          if (k < 9 && m >> k & 1 == 1) {
            n = n * 10 + v[(row + from) * w + k + from];
          } else {
            sum += n;
            n = 0;
          }
        }
        if (sum == 100) fits.add(m);
      }
      if (fits.isEmpty) continue;
      final m = fits[rnd.nextInt(fits.length)];
      for (var k = 0; k < 9; k++) {
        if (m >> k & 1 == 1) shaded.add((row + from) * w + k + from);
      }
    }
  }
  switch (rule) {
    case SudokuRule.outside:
      head(16, (at, l) => LoopClue('head', at, n: l[rnd.nextInt(3)]));
    case SudokuRule.outside234 || SudokuRule.hundredOutside:
      head(14, (at, l) => LoopClue('head', at, n: l[1 + rnd.nextInt(3)]));
    case SudokuRule.antiOutside:
      head(18, (at, l) => LoopClue('head', at, n: l[3 + rnd.nextInt(6)]));
    case SudokuRule.firstParity:
      head(16, (at, l) {
        final odd = rnd.nextBool();
        return LoopClue('head', at, n: l.firstWhere((d) => d.isOdd == odd));
      });
    case SudokuRule.beforeNine:
      head(16, (at, l) {
        return LoopClue('head', at, n: l.take(l.indexOf(9)).fold(0, (s, d) => s + d));
      });
    case SudokuRule.maximin || SudokuRule.minimax:
      head(18, (at, l) {
        final t = l.sublist(0, 3)..sort();
        return LoopClue(
          'head',
          at,
          n: rule == SudokuRule.maximin ? t[2] - t[0] : t[2] + t[0],
        );
      });
    case SudokuRule.nextNine || SudokuRule.nextX:
      final d = rule == SudokuRule.nextNine ? 9 : 1 + rnd.nextInt(9);
      head(16, (at, l) {
        final k = l.indexOf(d);
        final near = [if (k > 0) l[k - 1], if (k < 8) l[k + 1]]..sort();
        return LoopClue('head', at, text: near.join('.'));
      });
    case SudokuRule.distances || SudokuRule.unordered:
      head(16, (at, l) {
        final a = rnd.nextInt(8), z = a + 1 + rnd.nextInt(8 - a);
        final pair = [l[a], l[z]];
        if (rule == SudokuRule.unordered) pair.sort();
        return LoopClue('head', at, n: z - a, text: pair.join('.'));
      });
    case SudokuRule.primeRun:
      head(16, (at, l) {
        bool prime(int d) => const {2, 3, 5, 7}.contains(d);
        final run = l.skipWhile((d) => !prime(d)).takeWhile(prime);
        return LoopClue('head', at, n: run.fold(0, (s, d) => s + d));
      });
    case SudokuRule.indexOne:
      head(18, (at, l) {
        return LoopClue('head', at, n: l.indexOf(l.indexOf(1) + 1) + 1);
      });
    case SudokuRule.magicSword:
      final power = 5 + rnd.nextInt(4);
      head(16, (at, l) {
        return LoopClue('head', at, n: l.takeWhile((d) => d < power).length);
      });
    case SudokuRule.rossini:
      head(18, (at, l) {
        final [a, m, z, ...] = l;
        return a < m && m < z
            ? LoopClue('head', at, text: '+')
            : a > m && m > z
            ? LoopClue('head', at, text: '-')
            : null;
      });
      if (out.length < 4) return null;
    case SudokuRule.hundredEdge:
      head(14, (at, l) => LoopClue('head', at, n: (l.first - l.last).abs()));
    case SudokuRule.hundredTowers:
      head(14, (at, l) {
        var top = 0, n = 0;
        for (final d in l) {
          if (d > top) {
            top = d;
            n++;
          }
        }
        return LoopClue('head', at, n: n);
      });
    case SudokuRule.antiWindoku:
      for (final (a, z) in const [(1, 1), (5, 1), (1, 5), (5, 5)]) {
        for (var k = 0; k < 9; k++) {
          shaded.add((z + k ~/ 3) * 9 + a + k % 3);
        }
      }
    case SudokuRule.multiDiagonal:
      for (final way in mixed(const ['b', 'c', 'b', 'c'])) {
        for (final c in mixed(j.inner)) {
          if (y(c) != 0 && x(c) != (way == 'b' ? 0 : 8)) continue;
          final d = [c, ...j.ray(c, way)];
          final text = d.join('.');
          if (d.length < 5 || out.any((o) => o.text == text)) continue;
          if ({for (final z in d) v[z]}.length < d.length) continue;
          out.add(LoopClue('diag', c, text: text));
          break;
        }
      }
      if (out.length < 3) return null;
    case SudokuRule.parityDomino:
      final used = <int>{};
      for (final e in mixed(edges)) {
        final (a, z) = g.ends(e);
        if ((v[a] + v[z]).isEven || used.contains(a) || used.contains(z)) continue;
        used.addAll([a, z]);
        if (out.length < 22) out.add(LoopClue('dot', e));
      }
    case SudokuRule.inequality ||
        SudokuRule.relation ||
        SudokuRule.hundredInequality:
      final many = rule == SudokuRule.inequality ? 34 : 18;
      for (final e in mixed(edges).take(many)) {
        final (a, z) = g.ends(e);
        out.add(LoopClue('less', e, text: v[a] < v[z] ? '<' : '>'));
      }
      if (rule == SudokuRule.relation) {
        for (final c in mixed(j.inner).take(18)) {
          out.add(LoopClue(v[c].isOdd ? 'odd' : 'evn', c));
        }
      }
    case SudokuRule.repeated:
      for (final c in j.inner) {
        final near = [for (final z in g.neighbours(c)) v[z]];
        if (near.toSet().length < near.length) out.add(LoopClue('ring', c));
      }
    case SudokuRule.battenburg || SudokuRule.equalSums:
      for (final c in corners) {
        final [a, p, q, d] = at4(c);
        final fits = rule == SudokuRule.equalSums
            ? a + d == p + q
            : a.isOdd == d.isOdd && p.isOdd == q.isOdd && a.isOdd != p.isOdd;
        if (fits) out.add(LoopClue('vert', c, text: 'x'));
      }
      if (out.length < 4) return null;
    case SudokuRule.differences:
      for (final e in mixed(edges).take(26)) {
        final (a, z) = g.ends(e);
        out.add(LoopClue('wall', e, n: (v[a] - v[z]).abs()));
      }
    case SudokuRule.divisor:
      for (final e in mixed(edges)) {
        final (a, z) = g.ends(e);
        final sum = v[a] + v[z];
        final fits = [for (var n = 4; n < 18; n++) if (sum % n == 0) n];
        if (fits.isNotEmpty && out.length < 28) {
          out.add(LoopClue('wall', e, n: fits[rnd.nextInt(fits.length)]));
        }
      }
    case SudokuRule.exclusion:
      for (final c in mixed(corners).take(22)) {
        final own = at4(c);
        final free = mixed([for (var d = 1; d < 10; d++) if (!own.contains(d)) d]);
        final some = free.take(2 + rnd.nextInt(2)).toList()..sort();
        out.add(LoopClue('vert', c, text: some.join()));
      }
    case SudokuRule.plusMinus:
      for (final c in mixed(corners)) {
        final [a, p, q, d] = at4(c);
        if (out.length > 17) break;
        if (a + d == p + q) {
          out.add(LoopClue('vert', c, text: '+'));
        } else if ((a - d).abs() == (p - q).abs()) {
          out.add(LoopClue('vert', c, text: '-'));
        }
      }
      if (out.length < 8) return null;
    case SudokuRule.dotSum:
      for (final c in mixed(corners)) {
        final f = at4(c), sum = f.fold(0, (s, d) => s + d);
        if (f.any((d) => 2 * d == sum)) out.add(LoopClue('vert', c, text: 'o'));
      }
      if (out.length < 5) return null;
    case SudokuRule.products:
      final used = <int>{};
      for (final c in mixed(corners)) {
        final [a, z, ten, one] = at4(c);
        if (a * z != ten * 10 + one || j.four(c).any(used.contains)) continue;
        used.addAll(j.four(c));
        out.add(LoopClue('sq', c));
      }
      if (out.length < 2) return null;
    case SudokuRule.diagonalBars:
      for (final c in corners) {
        final [a, p, q, d] = at4(c);
        if ((a - d).abs() == 1) out.add(LoopClue('bar', c, text: 'x'));
        if ((p - q).abs() == 1) out.add(LoopClue('bar', c, text: 'y'));
      }
    case SudokuRule.sameParity:
      zones(spots(11, 3, 5, (p) => p.map((c) => v[c].isOdd).toSet().length == 1));
    case SudokuRule.antiXv:
      for (final c in mixed(j.inner)) {
        final ok = g.neighbours(c).every((z) => v[z] + v[c] != 5 && v[z] + v[c] != 10);
        if (ok && shaded.length < 30) shaded.add(c);
      }
    case SudokuRule.fortress:
      for (final c in mixed(j.inner)) {
        if (shaded.length > 24) break;
        final next = {...shaded, c};
        final ok = [c, ...g.neighbours(c)].where(next.contains).every(
          (a) => g.neighbours(a).every((z) => next.contains(z) || v[a] > v[z]),
        );
        if (ok) shaded.add(c);
      }
      if (shaded.length < 14) return null;
    case SudokuRule.sameSum || SudokuRule.sameProduct:
      final times = rule == SudokuRule.sameProduct;
      int worth(List<int> p) =>
          p.fold(times ? 1 : 0, (s, c) => times ? s * v[c] : s + v[c]);
      final want = times
          ? const [24, 36, 48, 72, 120, 144][rnd.nextInt(6)]
          : 11 + rnd.nextInt(8);
      final all = <List<int>>[], used = <int>{};
      for (var t = 0; t < 6000 && all.length < 8; t++) {
        final spot = [rnd.nextInt(81)];
        while (worth(spot) < want && spot.length < 5) {
          final next = [
            for (final c in spot)
              for (final z in g.neighbours(c)) if (!spot.contains(z)) z,
          ];
          spot.add(next[rnd.nextInt(next.length)]);
        }
        // Соседние пятна сливались бы в одно.
        final near = {...spot, for (final c in spot) ...g.neighbours(c)};
        if (worth(spot) != want || spot.length < 2 || near.any(used.contains)) continue;
        used.addAll(spot);
        all.add(spot..sort());
      }
      if (all.length < 5) return null;
      zones(all);
    case SudokuRule.sequences || SudokuRule.hundredSequence:
      final used = <int>{};
      for (final c in mixed(j.inner)) {
        for (final z in mixed(_king(c))) {
          final p = [c, z];
          final d = v[z] - v[c];
          if (d == 0) continue;
          for (;;) {
            final next = _king(p.last).where(
              (n) => !p.contains(n) && v[n] == v[p.last] + d,
            );
            if (next.isEmpty) break;
            p.add(next.first);
          }
          if (p.length < 3 || p.any(used.contains) || _crosses(p, used)) continue;
          used.addAll(p);
          out.add(LoopClue('path', c, text: p.join('.')));
          break;
        }
        if (out.length > 8) break;
      }
      if (out.length < 4) return null;
    case SudokuRule.upperRight:
      for (final c in j.inner) {
        if (x(c) == 8 || y(c) == 0) continue;
        final z = c - 8;
        if (v[c] < v[z]) out.add(LoopClue('sum', c, n: v[c] + v[z]));
      }
    case SudokuRule.selfJoint:
      for (final c in j.inner) {
        if (v[c] == y(c) % 3 * 3 + x(c) % 3 + 1) shaded.add(c);
      }
    case SudokuRule.alive:
      zones(
        spots(14, 2, 5, (p) {
          final d = [for (final c in p) v[c]];
          return d.toSet().length == d.length;
        }).where((p) {
          final sum = p.fold(0, (s, c) => s + v[c]);
          return const [5, 15, 25, 35, 45].contains(sum);
        }).toList(),
        'cage',
      );
      if (out.length < 3) return null;
    case SudokuRule.disparity:
      for (final c in mixed(j.inner).take(30)) {
        final ways = [
          for (final way in const ['u', 'r', 'd', 'l'])
            if (j.ray(c, way).firstOrNull case final z?
                when (v[z] - v[c]).isOdd)
              way,
        ];
        if (ways.isNotEmpty) out.add(LoopClue('arr', c, text: ways.join()));
      }
    case SudokuRule.leader:
      for (final c in mixed(j.inner)) {
        final ways = SudokuConditions.leaders(
          {for (final way in const ['u', 'r', 'd', 'l']) way: j.ray(c, way)},
          v,
          v[c],
        );
        if (v[c] < 9 && ways != null && ways.isNotEmpty && out.length < 26) {
          out.add(LoopClue('arr', c, text: ways));
        }
      }
    case SudokuRule.insideTowers ||
        SudokuRule.pointing ||
        SudokuRule.pointNext ||
        SudokuRule.sumDetector:
      final many = rule == SudokuRule.pointNext ? 26 : 18;
      for (final c in mixed(j.inner)) {
        if (out.length >= many) break;
        for (final way in mixed(
          rule == SudokuRule.pointing || rule == SudokuRule.sumDetector
              ? sudokuWays.keys
              : sudokuWays.keys.take(4),
        )) {
          final d = [for (final z in j.ray(c, way)) v[z]], n = v[c];
          var top = 0, seen = 0, sum = 0, hit = false;
          for (final a in d) {
            if (a > top) {
              top = a;
              seen++;
            }
            sum += a;
            if (sum == n) hit = true;
          }
          final ok = switch (rule) {
            SudokuRule.insideTowers => seen == n,
            SudokuRule.pointing => n <= d.length && d[n - 1] == n,
            SudokuRule.pointNext => d.contains(n + 1),
            _ => hit,
          };
          if (!ok) continue;
          out.add(LoopClue('arr', c, text: way));
          break;
        }
      }
      if (out.length < 6) return null;
    case SudokuRule.coded:
      const names = 'ABCDEFGHI';
      final code = mixed([for (var d = 1; d < 10; d++) d]).take(6).toList();
      for (final c in mixed(j.inner)) {
        final k = code.indexOf(v[c]);
        if (k >= 0 && out.length < 22) out.add(LoopClue('let', c, text: names[k]));
      }
    default:
      break;
  }
  return out;
}

List<int> _king(int c) => [
  for (var a = -1; a < 2; a++)
    for (var z = -1; z < 2; z++)
      if ((a != 0 || z != 0) &&
          c % 9 + a >= 0 && c % 9 + a < 9 && c ~/ 9 + z >= 0 && c ~/ 9 + z < 9)
        c + z * 9 + a,
];

/// Косой шаг не проходит между двумя клетками чужой линии.
bool _crosses(List<int> p, Set<int> used) {
  for (var k = 1; k < p.length; k++) {
    final a = p[k - 1] ~/ 9 * 9 + p[k] % 9, z = p[k] ~/ 9 * 9 + p[k - 1] % 9;
    if (a != p[k] && z != p[k]) {
      if (used.contains(a) && used.contains(z)) return true;
      if (p.contains(a) && p.contains(z)) return true;
    }
  }
  return false;
}

/// Четыре трезубца: прямая ручка и три острия веером перед ней.
List<LoopClue> forks() {
  final out = <LoopClue>[], used = <int>{};
  for (var t = 0; t < 400 && out.length < 3; t++) {
    final n = 3 + rnd.nextInt(2);
    final (dx, dy) = const [(1, 0), (0, 1), (-1, 0), (0, -1)][rnd.nextInt(4)];
    final x = rnd.nextInt(9), y = rnd.nextInt(9);
    int? at(int k, int side) {
      final a = x + dx * k + dy * side, z = y + dy * k + dx * side;
      return a < 0 || z < 0 || a > 8 || z > 8 ? null : z * 9 + a;
    }

    final hand = [for (var k = 0; k < n; k++) at(k, 0)];
    final tips = [at(n, -1), at(n, 0), at(n, 1)];
    final all = [...hand, ...tips];
    if (all.contains(null) || all.any(used.contains)) continue;
    used.addAll(all.cast<int>());
    final text = '${hand.join('.')}/${tips.join('.')}';
    out.add(LoopClue('fork', hand.first!, text: text));
  }
  return out;
}

void main(List<String> args) {
  final rule = SudokuRule.values.firstWhere((r) => r.slug == args.first);
  final limit = Duration(seconds: args.length > 1 ? int.parse(args[1]) : 50);
  // У каждого режима свои поля: общее зерно дало бы одинаковые решения.
  rnd = Random(args.length > 2 ? int.parse(args[2]) : 1000 + rule.index);
  // Первая доска — для разбора, дальше данных всё меньше.
  const wanted = [50, 46, 42, 38, 35, 32, 30, 28, 26, 24, 0];
  var why = <String, int>{};
  final out = <String>[];
  final clock = Stopwatch()..start();
  var tries = 0;
  // Редкие доски собирают частями: с какой ступени начать.
  final skip = args.length > 4 ? int.parse(args[4]) : 0;
  while (out.length + skip < wanted.length && clock.elapsed < limit) {
    tries++;
    final shaded = <int>{};
    if (rule == SudokuRule.mirror) {
      final right = rnd.nextBool() ? 6 : 0;
      for (var c = 0; c < 9; c++) {
        final at = c ~/ 3 * 9 + right + c % 3;
        shaded.addAll([at, 80 - at]);
      }
    }
    final early = rule == SudokuRule.trishula ? forks() : const <LoopClue>[];
    final bare = SudokuJudge(rule, board(rule, early, shaded: shaded),
        plain: rule.allMarked);
    final seed = List.filled(bare.w * bare.w, 0);
    // Один случайный блок и быстрый перебор с перемешиванием.
    final full = solve(bare, seed, limit: 1, shuffle: true, work: early.isEmpty && rule.index < SudokuRule.outside.index ? 400 : 3000);
    if (full == null || full.isEmpty) continue;
    final v = full.first;
    final marks = early.isNotEmpty ? early : decor(rule, v, shaded);
    if (marks == null) {
      why['мало отметок'] = (why['мало отметок'] ?? 0) + 1;
      continue;
    }
    LoopBoard make(Set<int> givens) => board(
      rule,
      [for (final c in givens) LoopClue('giv', c, n: v[c]), ...marks],
      shaded: shaded,
      answer: v,
    );
    final judge = SudokuJudge(rule, make(const {}));
    final plain = SudokuJudge(rule, make(const {}), plain: true);
    if (!judge.ok(v)) throw StateError('${rule.slug}: отметки не сошлись');
    List<int> only(Set<int> givens) => [
      for (var c = 0; c < v.length; c++) givens.contains(c) ? v[c] : 0,
    ];
    final givens = judge.inner.toSet();
    // У редких отметок сперва пустеют их клетки, иначе условие не пригодится.
    final marked = {
      if (rule == SudokuRule.trishula)
        for (final m in marks)
          for (final p in m.text.split('/')) ...SudokuJudge.path(p),
    };
    final order = [...givens]..shuffle(rnd);
    for (final c in [
      ...order.where(marked.contains),
      ...order.where((c) => !marked.contains(c)),
    ]) {
      givens.remove(c);
      if (solve(judge, only(givens), work: 60)?.length != 1) givens.add(c);
    }
    // Добавки не должны лишать условие смысла.
    final want = wanted[out.length + skip];
    for (final c in [...judge.inner]..shuffle(rnd)) {
      if (givens.length >= want || givens.contains(c)) continue;
      givens.add(c);
      if (solve(plain, only(givens), work: 300)?.length == 1) givens.remove(c);
    }
    if (givens.length < want - 4 || givens.length > max(want + 2, 27)) continue;
    if (solve(plain, only(givens), work: 2000)?.length == 1) {
      why['условие лишнее'] = (why['условие лишнее'] ?? 0) + 1;
      continue;
    }
    out.add(make({...(givens.toList()..sort())}).encode());
    stderr.writeln('${out.length}: данных ${givens.length}, отметок ${marks.length}');
  }
  File(args.length > 3 ? args[3] : 'tools/world_loops/${rule.slug}.txt')
      .writeAsStringSync('${out.join('\n')}\n');
  print('${rule.slug}: ${out.length} за ${clock.elapsed.inSeconds} с, попыток $tries $why');
}
