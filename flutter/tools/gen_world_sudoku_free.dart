// Судоку на свободной сетке: dart run tools/gen_world_sudoku_free.dart <режим> [секунд] [зерно] [файл]
// Разметка поля → решение → знаки по нему → цифры снимаются, пока ответ один.
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/sudoku_rules.dart';

late Random rnd;

List<List<int>>? solve(
  SudokuJudge j,
  List<int> from, {
  int limit = 2,
  int work = 2000,
  bool shuffle = false,
}) {
  final found = <List<int>>[];
  var left = work;
  final can0 = [
    for (var c = 0; c < from.length; c++)
      [
        for (var d = 1; d < 20; d++)
          if (j.allowed[c] >> d & 1 == 1) d,
      ],
  ];
  bool go(List<int> v) {
    int? pick;
    var choice = const <int>[];
    for (var again = true; again;) {
      again = false;
      pick = null;
      for (final c in j.inner) {
        if (v[c] != 0) continue;
        final d = <int>[];
        for (final x in can0[c]) {
          v[c] = x;
          if (j.fits(v, c)) d.add(x);
        }
        v[c] = 0;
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

const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
(int, int) box(int n) => switch (n) {
  4 => (2, 2),
  6 => (3, 2),
  8 => (4, 2),
  _ => (3, 3),
};

/// Заготовка поля до решения.
class Plan {
  Plan(this.w, this.h, this.n)
    : regions = List.filled(w * h, '.'),
      blocked = {for (var c = 0; c < w * h; c++) c};
  final int w, h, n;
  final List<String> regions;
  final Set<int> blocked;
  final Set<int> shaded = {};
  final clues = <LoopClue>[];
  final frames = <(int, int)>[];
  int used = 0;

  LoopGrid get g => LoopGrid(w, h);
  String next() => letters[used++];

  /// Поле n×n с прямыми блоками или неровными областями.
  bool frame(int at, int n, {bool crooked = false, bool mark = true}) {
    frames.add((at, n));
    if (mark) clues.add(LoopClue('grid', at, n: n));
    final cells = [
      for (var y = 0; y < n; y++)
        for (var x = 0; x < n; x++) at + y * w + x,
    ];
    blocked.removeAll(cells);
    if (n == 3) return true; // Верхушка пирамиды: только строки и столбцы.
    if (!crooked && n != 5 && n != 7) {
      final (bw, bh) = box(n);
      final base = used;
      for (final (k, c) in cells.indexed) {
        final x = k % n, y = k ~/ n;
        if (regions[c] == '.') {
          regions[c] = letters[base + y ~/ bh * (n ~/ bw) + x ~/ bw];
        }
      }
      used += n;
      return true;
    }
    return carve(cells, List.filled(n, n));
  }

  bool carve(List<int> cells, List<int> sizes) {
    final parts = cut(g, cells.toSet(), sizes);
    if (parts == null) return false;
    for (final p in parts) {
      final name = next();
      for (final c in p) {
        regions[c] = name;
      }
    }
    return true;
  }

  LoopBoard board(List<LoopClue> more, [List<int>? answer]) => LoopBoard(
    w: w,
    h: h,
    regions: regions.join(),
    shaded: shaded,
    blocked: blocked,
    clues: [...clues, ...more],
    number: n,
    words: [
      if (answer != null) [for (final d in answer) d.toRadixString(36)].join(),
    ],
  );
}

/// Случайное деление на связные куски заданных размеров.
List<List<int>>? cut(LoopGrid g, Set<int> cells, List<int> sizes) {
  for (var tries = 0; tries < 4000; tries++) {
    final left = {...cells}, out = <List<int>>[];
    final want = [...sizes]..shuffle(rnd);
    var ok = true;
    for (final size in want) {
      int free(int c) => g.neighbours(c).where(left.contains).length;
      final start = left.toList()..shuffle(rnd);
      start.sort((a, z) => free(a) - free(z));
      final part = [start.first];
      left.remove(start.first);
      while (part.length < size) {
        final edge = {
          for (final c in part) ...g.neighbours(c).where(left.contains),
        }.toList()..shuffle(rnd);
        if (edge.isEmpty) break;
        edge.sort((a, z) => free(a) - free(z));
        final c = rnd.nextInt(3) == 0 ? edge.last : edge.first;
        left.remove(c);
        part.add(c);
      }
      if (part.length < size) {
        ok = false;
        break;
      }
      out.add(part);
    }
    if (ok && left.isEmpty) return out;
  }
  return null;
}

/// Какого размера доска на ступени [i].
int sizeOf(SudokuRule rule, int i) => switch (rule) {
  SudokuRule.index258 || SudokuRule.pyramids || SudokuRule.patchwork => 9,
  SudokuRule.fractions => i < 4 ? 4 : 9,
  SudokuRule.toroidal => const [5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 9][i],
  SudokuRule.surplus || SudokuRule.deficit =>
    const [5, 6, 6, 6, 7, 7, 7, 8, 8, 9, 9][i],
  SudokuRule.tenBoxes => i < 3 ? 4 : 9,
  SudokuRule.greySums => const [4, 5, 6, 6, 7, 7, 7, 8, 8, 9, 9][i],
  SudokuRule.eight ||
  SudokuRule.eightSquares ||
  SudokuRule.eightResults ||
  SudokuRule.eightQuotients ||
  SudokuRule.eightProducts ||
  SudokuRule.eightCages => i < 1 ? 4 : i < 4 ? 6 : 8,
  SudokuRule.pips => 6,
  // Два поля одно под другим: больше пяти рядов — клетка мельче пальца.
  SudokuRule.mastermind ||
  SudokuRule.diceLink ||
  SudokuRule.chain ||
  SudokuRule.ring => i < 3 ? 4 : 5,
  SudokuRule.layers || SudokuRule.flower || SudokuRule.overlaid => 5,
  SudokuRule.spotOne ||
  SudokuRule.samuraiMix ||
  SudokuRule.donor ||
  SudokuRule.disjoint => 4,
  SudokuRule.pieceDots ||
  SudokuRule.pieceNext ||
  SudokuRule.pieceSquares ||
  SudokuRule.pieceCages ||
  SudokuRule.pieceResults ||
  SudokuRule.pieceLess => 9,
  _ => i < 4 ? 6 : 9,
};

Plan? layout(SudokuRule rule, int i) {
  final n = sizeOf(rule, i);
  Plan square(int n, [int frame = 0]) => Plan(n + frame, n + frame, n);
  switch (rule) {
    case SudokuRule.pieceDots ||
        SudokuRule.pieceNext ||
        SudokuRule.pieceSquares ||
        SudokuRule.pieceCages ||
        SudokuRule.pieceResults ||
        SudokuRule.pieceLess:
      final p = Plan(3, 3, 9)..blocked.clear();
      p.regions.fillRange(0, 9, 'A');
      p.frames.add((0, 3));
      return p;
    case SudokuRule.pointingEvens || SudokuRule.halfOutside:
      return Plan(n + 1, n + 1, n)..frame(n + 2, n);
    case SudokuRule.names:
      return Plan(n + 2, n + 2, n)..frame(2 * (n + 2) + 2, n);
    case SudokuRule.shapes:
      // Внизу полоса, где лежат фигуры.
      return Plan(n, n + (n == 6 ? 4 : 3), n)..frame(0, n);
    case SudokuRule.zeroDots || SudokuRule.zeroArrow:
      final p = Plan(n, n, rule == SudokuRule.zeroDots ? n : n - 1);
      return p..frame(0, n, mark: false);
    case SudokuRule.toroidal:
      final base = square(n);
      if (!base.frame(0, n, crooked: true, mark: false)) return null;
      final dx = rnd.nextInt(n), dy = rnd.nextInt(n);
      final p = square(n)..blocked.clear();
      for (var c = 0; c < n * n; c++) {
        p.regions[(c ~/ n + dy) % n * n + (c % n + dx) % n] = base.regions[c];
      }
      return p..frames.add((0, n));
    case SudokuRule.shifted:
      final p = square(n)..blocked.clear();
      final (bw, bh) = box(n);
      final turn = rnd.nextBool() && n == 9;
      final shift = [for (var y = 0; y < n; y += bh) rnd.nextInt(bw)];
      if (shift.every((s) => s == 0)) return null;
      for (var y = 0; y < n; y++) {
        for (var x = 0; x < n; x++) {
          final s = letters[y ~/ bh * (n ~/ bw) + (x + shift[y ~/ bh]) % n ~/ bw];
          p.regions[turn ? x * n + y : y * n + x] = s;
        }
      }
      return p..frames.add((0, n));
    case SudokuRule.surplus:
      final p = square(n)..blocked.clear();
      p.frames.add((0, n));
      // Областей меньше, чем рядов: каждая больше обычной.
      final k = n - 1 - (n > 6 && rnd.nextBool() ? 1 : 0);
      final sizes = List.filled(k, n);
      for (var x = n * n - k * n; x > 0; x--) {
        sizes[rnd.nextInt(k)]++;
      }
      return p.carve([for (var c = 0; c < n * n; c++) c], sizes) ? p : null;
    case SudokuRule.deficit:
      final p = square(n)..blocked.clear();
      p.frames.add((0, n));
      final k = n + 1 + rnd.nextInt(2);
      final sizes = List.filled(k, n);
      for (var x = k * n - n * n; x > 0;) {
        final at = rnd.nextInt(k);
        if (sizes[at] > n - 3) {
          sizes[at]--;
          x--;
        }
      }
      return p.carve([for (var c = 0; c < n * n; c++) c], sizes) ? p : null;
    case SudokuRule.expanded:
      final (bw, bh) = box(n);
      final bands = n ~/ bh;
      final shift = [for (var k = 0; k < bands; k++) rnd.nextInt(3)];
      final least = shift.reduce(min);
      final wide = shift.reduce(max) - least;
      if (wide == 0) return null;
      final p = Plan(n + wide, n, n);
      p.frames.add((0, n));
      for (var y = 0; y < n; y++) {
        for (var x = 0; x < n; x++) {
          final c = y * p.w + x + shift[y ~/ bh] - least;
          p.blocked.remove(c);
          p.regions[c] = letters[y ~/ bh * (n ~/ bw) + x ~/ bw];
        }
      }
      return p;
    case SudokuRule.tenBoxes:
      // Плитка Пифагора: квадраты a×a и единичные, свёрнутые в тор.
      final a = n == 4 ? 2 : 3, side = a * a + 1;
      final p = Plan(side, side, n)..frames.add((0, side));
      final dx = rnd.nextInt(side), dy = rnd.nextInt(side);
      final flip = rnd.nextBool();
      for (var k = 0; k < side; k++) {
        for (var y = 0; y < a; y++) {
          for (var x = 0; x < a; x++) {
            var cx = (a * k + x + dx) % side, cy = (k + y + dy) % side;
            if (flip) (cx, cy) = (cy, cx);
            p.blocked.remove(cy * side + cx);
            p.regions[cy * side + cx] = letters[k];
          }
        }
      }
      return p;
    case SudokuRule.greySums:
      final side = n + 1, p = Plan(side, side, n);
      final at = [for (var y = 0; y < side; y++) y]..shuffle(rnd);
      p.frames.add((0, side));
      p.blocked.removeWhere((c) => at[c ~/ side] != c % side);
      final own = [
        for (var c = 0; c < side * side; c++)
          if (!p.blocked.contains(c)) c,
      ];
      return p.carve(own, List.filled(side, n)) ? p : null;
    case SudokuRule.wideTiles:
      final p = square(n)..frame(0, n, mark: false);
      final taken = <int>{};
      final (bw, bh) = box(n);
      for (var t = 0; t < 60 && taken.length < (n == 6 ? 4 : 12); t++) {
        final c = rnd.nextInt(n * n), down = rnd.nextBool();
        final z = down ? c + n : c + 1;
        if (down ? c ~/ n % bh == bh - 1 : c % n % bw == bw - 1) continue;
        if (taken.contains(c) || taken.contains(z)) continue;
        // Две плитки в одном блоке лишают его двух цифр: хватит одной.
        if (taken.any((x) => p.regions[x] == p.regions[c])) continue;
        taken.addAll([c, z]);
        p.clues.add(LoopClue('twin', c, n: z));
      }
      return p;
    case SudokuRule.flower:
      final p = Plan(n, n + n, n);
      if (!p.frame(0, n)) return null;
      if (!p.frame(n * (n + 1), n - 1)) return null;
      final xs = [for (var x = 0; x < n - 1; x++) x]..shuffle(rnd);
      for (final x in xs.take(2)) {
        p.clues.add(
          LoopClue('stem', n * (n - 1) + x, n: n * (n + 1) + x),
        );
      }
      return p;
    case SudokuRule.mastermind || SudokuRule.diceLink || SudokuRule.chain:
      final p = Plan(n, 2 * n + 1, n);
      if (rule == SudokuRule.diceLink) {
        for (var x = 0; x < n; x++) {
          p.clues.add(LoopClue('mid', n * n + x, n: 3));
        }
      }
      return p.frame(0, n) && p.frame(n * (n + 1), n) ? p : null;
    case SudokuRule.ring:
      final p = Plan(n, 2 * n + 1, n);
      return p.frame(0, n) && p.frame(n * (n + 1), n) ? p : null;
    case SudokuRule.spotOne || SudokuRule.donor:
      final p = Plan(9, 9, 4);
      for (final at in [0, 5, 45, 50]) {
        p.frame(at, 4);
      }
      return p;
    case SudokuRule.disjoint:
      final p = Plan(9, 9, 4);
      for (final at in [0, 5, 45, 50]) {
        p.frame(at, 4);
      }
      return p;
    case SudokuRule.samuraiMix:
      final p = Plan(8, 8, 4);
      for (final at in [0, 4, 32, 36, 18]) {
        p.frame(at, 4);
      }
      return p;
    case SudokuRule.layers:
      final p = Plan(10, 9, 5);
      if (!p.frame(0, 5) || !p.frame(6, 4) || !p.frame(66, 3)) return null;
      for (var y = 0; y < 4; y++) {
        for (var x = 0; x < 4; x++) {
          final a = y * 10 + x;
          p.clues.add(
            LoopClue('over', 6 + a, text: [a, a + 1, a + 10, a + 11].join('.')),
          );
          if (x > 2 || y > 2) continue;
          p.clues.add(
            LoopClue(
              'over',
              66 + a,
              text: [6 + a, 7 + a, 16 + a, 17 + a].join('.'),
            ),
          );
        }
      }
      return p;
    case SudokuRule.overlaid:
      final p = Plan(n, 2 * n + 1, n);
      if (!p.frame(0, n, crooked: true)) return null;
      if (!p.frame(n * (n + 1), n, crooked: true)) return null;
      for (var c = 0; c < n * n; c++) {
        final x = c % n, y = c ~/ n;
        if (x == 0 || y == 0 || x == n - 1 || y == n - 1) {
          p.clues.add(LoopClue('twin', c, n: c + n * (n + 1)));
        }
      }
      return p;
    default:
      return square(n)..frame(0, n, mark: false);
  }
}

/// Разрезы для неровных половин: клетка у стены отдаётся и соседней области.
bool split(Plan p, List<int> v) {
  final g = p.g, n = p.n;
  final names = [...p.regions];
  final taken = <int>{};
  final cells = [
    for (var c = 0; c < g.size; c++)
      if (!p.blocked.contains(c)) c,
  ]..shuffle(rnd);
  for (final c in cells) {
    if (taken.length >= (n == 6 ? 6 : 14)) break;
    if (g.neighbours(c).any(taken.contains)) continue;
    String side(int s) {
      final z = g.step(c, s);
      return z < 0 || p.blocked.contains(z) ? '.' : names[z];
    }

    final mine = names[c];
    for (final cutWay in ['x', 'z']..shuffle(rnd)) {
      final upper = {side(loopUp), side(cutWay == 'x' ? loopRight : loopLeft)};
      final lower = {side(loopDown), side(cutWay == 'x' ? loopLeft : loopRight)};
      final flip = rnd.nextBool();
      final (own, other) = flip ? (lower, upper) : (upper, lower);
      if (!own.contains(mine)) continue;
      final next = other.where((s) => s != '.' && s != mine).toList();
      if (next.isEmpty) continue;
      final z = next[rnd.nextInt(next.length)];
      p.clues.add(
        LoopClue('half', c, text: cutWay + (flip ? '$z$mine' : '$mine$z')),
      );
      if (flip) v[c] += 10;
      taken.add(c);
      break;
    }
  }
  return taken.length >= 3;
}

List<int>? walk(LoopGrid g, bool Function(int) free, int start, int len) {
  final p = [start];
  while (p.length < len) {
    final next = [
      for (final z in g.neighbours(p.last))
        if (free(z) && !p.contains(z)) z,
    ];
    if (next.isEmpty) return null;
    p.add(next[rnd.nextInt(next.length)]);
  }
  return p;
}

const ways = ['u', 'r', 'd', 'l'];
const slants = ['u', 'r', 'd', 'l', 'a', 'b', 'c', 'e'];

/// Знаки по решённому полю; null — на этом поле их не набралось.
List<LoopClue>? decor(SudokuRule rule, Plan p, List<int> v) {
  final g = p.g, n = p.n, w = p.w;
  final open = [
    for (var c = 0; c < g.size; c++)
      if (!p.blocked.contains(c)) c,
  ];
  final bare = SudokuJudge(rule, p.board(const []), plain: true);
  final out = <LoopClue>[];
  final edges = [
    for (var e = 0; e < g.edgeCount; e++)
      if (open.contains(g.ends(e).$1) && open.contains(g.ends(e).$2)) e,
  ]..shuffle(rnd);
  final order = [...open]..shuffle(rnd);
  final used = <int>{};
  bool free(int c) => !p.blocked.contains(c) && !used.contains(c);
  final big = open.length > 40;

  void less(Iterable<int> from) => out.addAll([
    for (final e in from)
      LoopClue('less', e, text: v[g.ends(e).$1] < v[g.ends(e).$2] ? '<' : '>'),
  ]);
  bool dot(int e, int colour) {
    final (a, z) = g.ends(e);
    final x = v[a] % 10, y = v[z] % 10;
    return colour == 0
        ? (x - y).abs() == 1
        : x != 0 && y != 0 && (x == 2 * y || y == 2 * x);
  }

  void cages(int count, int most, {bool product = false}) {
    for (final c in order) {
      if (count == 0) break;
      if (!free(c)) continue;
      final cage = [c];
      final want = 2 + rnd.nextInt(most - 1);
      while (cage.length < want) {
        final next = [
          for (final x in cage)
            for (final z in g.neighbours(x))
              if (free(z) &&
                  !cage.contains(z) &&
                  cage.every((q) => v[q] != v[z]))
                z,
        ];
        if (next.isEmpty) break;
        cage.add(next[rnd.nextInt(next.length)]);
      }
      if (cage.length < 2) continue;
      used.addAll(cage);
      cage.sort();
      out.add(
        LoopClue(
          'cage',
          cage.first,
          n: product
              ? cage.fold(1, (s, x) => s * v[x])
              : cage.fold(0, (s, x) => s + v[x]),
          text: cage.join('.'),
        ),
      );
      count--;
    }
  }

  switch (rule) {
    case SudokuRule.toroidal ||
        SudokuRule.shifted ||
        SudokuRule.surplus ||
        SudokuRule.deficit ||
        SudokuRule.wideTiles ||
        SudokuRule.expanded ||
        SudokuRule.tenBoxes ||
        SudokuRule.eight ||
        SudokuRule.halfCells ||
        SudokuRule.overlaid ||
        SudokuRule.layers ||
        SudokuRule.index258 ||
        SudokuRule.donor ||
        SudokuRule.ring:
      return out;
    case SudokuRule.flower:
      return out;
    case SudokuRule.parityLines:
      for (final c in order) {
        if (out.length >= (big ? 8 : 5)) break;
        final way = [loopUp, loopRight, loopDown, loopLeft][rnd.nextInt(4)];
        final line = [c];
        for (var z = c; line.length < 5;) {
          z = g.step(z, way);
          if (z < 0 || !free(z) || v[z].isOdd != v[c].isOdd) break;
          line.add(z);
        }
        if (!free(c) || line.length < 3) continue;
        used.addAll(line);
        out.add(LoopClue('stick', c, text: line.join('.')));
      }
      return out.length < 3 ? null : out;
    case SudokuRule.letterSpots:
      for (final c in order.take(open.length ~/ 3)) {
        final s = letterWords[v[c] - 1];
        out.add(LoopClue('let', c, text: s[rnd.nextInt(s.length)]));
      }
      return out;
    case SudokuRule.extraZone:
      for (final c in order) {
        if (out.length >= (big ? 2 : 1)) break;
        if (!free(c)) continue;
        final zone = [c];
        for (var t = 0; t < 200 && zone.length < n; t++) {
          final x = zone[rnd.nextInt(zone.length)];
          final near = [...g.neighbours(x)]..shuffle(rnd);
          final z = near.first;
          if (free(z) && !zone.contains(z) && zone.every((q) => v[q] != v[z])) {
            zone.add(z);
          }
        }
        if (zone.length < n) continue;
        // Готовая область ничего не добавляет.
        if (zone.map((c) => p.regions[c]).toSet().length < 3) continue;
        used.addAll(zone);
        out.add(LoopClue('zone', zone.first, text: (zone..sort()).join('.')));
      }
      return out.isEmpty ? null : out;
    case SudokuRule.searchNine || SudokuRule.threeUp || SudokuRule.pieceNext:
      for (final c in order) {
        if (out.length >= (n == 9 && open.length == 9 ? 6 : open.length ~/ 3)) {
          break;
        }
        for (final way in [...ways]..shuffle(rnd)) {
          final ray = bare.freeRay(c, way);
          final fits = switch (rule) {
            SudokuRule.searchNine =>
              v[c] <= ray.length && v[ray[v[c] - 1]] == n,
            SudokuRule.threeUp =>
              ray.length > 1 && v[c] < v[ray[0]] && v[ray[0]] < v[ray[1]],
            _ => ray.any((x) => v[x] == v[c] + 1),
          };
          if (!fits) continue;
          out.add(LoopClue('arr', c, text: way));
          break;
        }
      }
      return out.length < 3 ? null : out;
    case SudokuRule.pointingEvens:
      final heads = <(int, String)>[];
      for (var k = 1; k < w; k++) {
        heads
          ..add((k, ['d', 'b', 'c'][rnd.nextInt(3)]))
          ..add((k * w, ['r', 'b', 'a'][rnd.nextInt(3)]));
      }
      heads.shuffle(rnd);
      final secret = <int, String>{};
      for (final (at, way) in heads) {
        final line = bare.freeRay(at, way);
        if (line.length < 3) continue;
        final even = line.where((x) => v[x].isEven).length;
        if (secret.containsKey(even) ||
            secret.length < 3 && rnd.nextInt(3) == 0) {
          final s = secret[even] ??= 'ABC'[secret.length];
          out.add(LoopClue('ray', at, text: '$way$s'));
        } else {
          out.add(LoopClue('ray', at, n: even, text: way));
        }
      }
      return secret.isEmpty ? null : out;
    case SudokuRule.pyramids:
      for (final z in pyramidZones) {
        out.add(LoopClue('zone', z.first, text: z.join('.')));
      }
      return out;
    case SudokuRule.clocks:
      for (final c in order) {
        if (out.length >= (big ? 7 : 4)) break;
        final line = [for (var k = 0; k < 4; k++) c + k];
        if (c % w > w - 4 || !line.every(free)) continue;
        if (v[c] > 2 || v[c] == 2 && v[c + 1] > 3 || v[c + 2] > 5) continue;
        used.addAll(line);
        out.add(LoopClue('clock', c, text: line.join('.')));
      }
      return out.length < 2 ? null : out;
    case SudokuRule.fractions:
      final all = fractionsOf(n);
      for (final e in edges) {
        final (a, z) = g.ends(e);
        final x = all[v[a] - 1], y = all[v[z] - 1];
        if (x.$1 == y.$1) out.add(LoopClue('frac', e, text: 'N'));
        if (x.$2 == y.$2) out.add(LoopClue('frac', e, text: 'D'));
      }
      return out;
    case SudokuRule.names:
      final abc = n == 6 ? 'AELNOR' : 'AEILMNORS';
      const all = [
        'LENA', 'NORA', 'LEO', 'LEA', 'LORNA', 'ELNA', 'ARLO', 'NEO', //
        'MARIO', 'SIMON', 'EMIL', 'MILA', 'LEON', 'ELSA', 'ROSE', 'ROMA', //
        'MONA', 'LISA', 'IRMA', 'MIRA', 'OLE', 'ERNA', 'LARS', 'NILS',
      ];
      for (var k = 0; k < n; k++) {
        for (final at in [w + k + 2, (k + 2) * w + 1]) {
          final line = bare.freeRay(at, at < 2 * w ? 'd' : 'r');
          final here = line.map((x) => abc[v[x] - 1]).join();
          final fit = [
            for (final s in all)
              if (s.split('').every(abc.contains) &&
                  [for (final c in s.split('')) here.indexOf(c)].indexed.every(
                    (e) =>
                        e.$1 == 0 ||
                        e.$2 > here.indexOf(s[e.$1 - 1]),
                  ))
                s,
          ]..shuffle(rnd);
          fit.sort((a, z) => z.length - a.length);
          if (fit.isEmpty) continue;
          out.add(
            LoopClue(
              'word',
              at,
              text: fit.first
                  .split('')
                  .map((c) => abc.indexOf(c) + 1)
                  .join(),
            ),
          );
        }
      }
      return out.length < 4 ? null : out;
    case SudokuRule.zeroDots || SudokuRule.pieceDots:
      for (final e in edges) {
        if (dot(e, 0)) {
          final either = dot(e, 1) && rnd.nextBool();
          out.add(LoopClue('dot', e, n: either ? 1 : 0));
        } else if (dot(e, 1)) {
          out.add(LoopClue('dot', e, n: 1));
        }
      }
      return out;
    case SudokuRule.eightSquares || SudokuRule.pieceSquares:
      for (final e in edges) {
        final (a, z) = g.ends(e);
        if (squareNumbers.contains(v[a] * 10 + v[z])) {
          out.add(LoopClue('squa', e));
        }
      }
      return out.isEmpty ? null : out;
    case SudokuRule.zeroArrow:
      for (var t = 0; t < 4000 && out.length < (big ? 7 : 4); t++) {
        final c = order[rnd.nextInt(order.length)];
        if (!free(c)) continue;
        final q = walk(g, free, c, 3 + rnd.nextInt(2));
        if (q == null) continue;
        if (q.skip(1).fold(0, (s, x) => s + v[x] % 10) != v[c] % 10) continue;
        used.addAll(q);
        out.add(LoopClue('path', c, text: q.join('.')));
      }
      return out.length < 3 ? null : out;
    case SudokuRule.shapes:
      var at = (n + 1) * w, left = 0;
      for (var t = 0; t < 200; t++) {
        final wide = 2, high = 2;
        if (left + wide > w) break;
        final c = rnd.nextInt(n - 1) * w + rnd.nextInt(n - 1);
        if (used.contains(c)) continue;
        final cells = [c, c + 1, c + w, c + w + 1];
        final hole = rnd.nextInt(5);
        final own = [
          for (final (k, x) in cells.indexed) k == hole ? 0 : v[x],
        ];
        used.addAll(cells);
        // Лежит повёрнутой: на поле её место неизвестно.
        var turned = own;
        for (var k = rnd.nextInt(4); k > 0; k--) {
          turned = [turned[2], turned[0], turned[3], turned[1]];
        }
        out.add(
          LoopClue('shape', at + left, text: '$wide.${turned.join()}'),
        );
        assert(high == 2);
        left += wide + (w == 6 ? 0 : 0);
      }
      return out.length < 3 ? null : out;
    case SudokuRule.greySums:
      for (final c in p.blocked) {
        for (final (way, side) in [('r', loopRight), ('d', loopDown)]) {
          var sum = 0;
          for (
            var x = c;
            (x = g.step(x, side)) >= 0 && !p.blocked.contains(x);
          ) {
            sum += v[x];
          }
          if (sum > 0) out.add(LoopClue('gsum', c, n: sum, text: way));
        }
      }
      return out;
    case SudokuRule.eightResults || SudokuRule.eightQuotients:
      for (final e in edges) {
        final (a, z) = g.ends(e);
        final hi = max(v[a], v[z]), lo = min(v[a], v[z]);
        final can = rule == SudokuRule.eightQuotients
            ? [if (hi % lo == 0) hi ~/ lo]
            : [hi + lo, hi - lo, hi * lo, if (hi % lo == 0) hi ~/ lo];
        if (can.isEmpty || out.length >= edges.length ~/ 3) continue;
        out.add(LoopClue('op', e, n: can[rnd.nextInt(can.length)]));
      }
      return out;
    case SudokuRule.eightProducts:
      cages(open.length ~/ 6, 3, product: true);
      return out;
    case SudokuRule.eightCages:
      cages(open.length ~/ 5, 4);
      return out;
    case SudokuRule.pips:
      for (final c in order.take(18)) {
        final face = pipFaces[v[c]];
        final spots = [
          for (var k = 0; k < 9; k++)
            if (face >> k & 1 == 1) k,
        ]..shuffle(rnd);
        final some = spots.take(1 + rnd.nextInt(2)).fold(0, (m, k) => m | 1 << k);
        if (some != face) out.add(LoopClue('pip', c, n: some));
      }
      return out;
    case SudokuRule.halfOutside:
      for (var k = 1; k <= n; k++) {
        for (final (at, way) in [(k, 'd'), (k * w, 'r')]) {
          if (rnd.nextInt(5) == 0) continue;
          final line = bare.freeRay(at, way).take(n == 9 ? 3 : 2).toList();
          final x = line[rnd.nextInt(line.length)];
          out.add(LoopClue('head', at, n: sudokuFace(v[x]), text: way));
        }
      }
      return out;
    case SudokuRule.halfThermo || SudokuRule.halfCages:
      final thermo = rule == SudokuRule.halfThermo;
      for (final c in order) {
        if (out.length >= (big ? 15 : 6)) break;
        if (!free(c)) continue;
        for (final cutWay in ['x', 'z']..shuffle(rnd)) {
          final upper = [loopUp, cutWay == 'x' ? loopRight : loopLeft];
          final lower = [loopDown, cutWay == 'x' ? loopLeft : loopRight];
          final flip = rnd.nextBool();
          final taken = {c};
          final legs = <String>[];
          for (final (k, sides) in [upper, lower].indexed) {
            final here = (k == 1) == flip;
            for (final s in sides..shuffle(rnd)) {
              final z = g.step(c, s);
              if (z < 0 || !free(z) || taken.contains(z)) continue;
              final q = walk(
                g,
                (x) => free(x) && !taken.contains(x),
                z,
                2 + rnd.nextInt(2),
              );
              if (q == null) continue;
              final name = '$c${'ab'[k]}';
              if (thermo) {
                final all = [if (here) c, ...q];
                bool up(Iterable<int> l) {
                  final d = l.map((x) => v[x]).toList();
                  return [
                    for (var i = 1; i < d.length; i++) d[i] > d[i - 1],
                  ].every((x) => x);
                }

                if (up(all)) {
                  legs.add([name, ...q].join('.'));
                } else if (up(all.reversed)) {
                  legs.add([...q.reversed, name].join('.'));
                } else {
                  continue;
                }
              } else {
                final all = [if (here) c, ...q];
                if (all.map((x) => v[x]).toSet().length < all.length) continue;
                legs.add([name, ...q].join('.'));
              }
              taken.addAll(q);
              break;
            }
          }
          if (legs.length < 2) continue;
          used.addAll(taken);
          out.add(LoopClue('half', c, text: cutWay));
          if (flip) v[c] += 10;
          for (final leg in legs) {
            final cells = FreeSudoku.halves(leg);
            var sum = 0;
            for (final (x, half) in cells) {
              if (half < 0 || (v[x] > 10 ? 1 : 0) == half) sum += sudokuFace(v[x]);
            }
            out.add(
              LoopClue(
                thermo ? 'therm' : 'cage',
                cells.firstWhere((x) => x.$2 < 0).$1,
                n: thermo ? -1 : sum,
                text: leg,
              ),
            );
          }
          break;
        }
      }
      if (out.length < (big ? 9 : 3)) return null;
      return out;
    case SudokuRule.mastermind || SudokuRule.diceLink:
      for (var x = 0; x < n && rule == SudokuRule.mastermind; x++) {
        final c = n * w + x;
        final up = [for (var k = 1; k < 4; k++) v[c - k * w]];
        final down = [for (var k = 1; k < 4; k++) v[c + k * w]];
        out.add(LoopClue('mid', c, n: up.where(down.contains).length));
      }
      if (rule == SudokuRule.diceLink) {
        less(edges.where((e) => g.ends(e).$1 < n * w).take(n + 2));
        for (final e in edges.where((e) => g.ends(e).$1 > n * w)) {
          if (dot(e, 0) && out.length < 2 * n + 2) out.add(LoopClue('dot', e, n: 0));
        }
      }
      return out;
    case SudokuRule.spotOne:
      return spots.map((z) => LoopClue('zone', z.first, text: z.join('.'))).toList();
    case SudokuRule.disjoint:
      for (final (k, (at, m)) in p.frames.indexed) {
        bool mine(int c) =>
            c % w - at % w >= 0 &&
            c % w - at % w < m &&
            c ~/ w - at ~/ w >= 0 &&
            c ~/ w - at ~/ w < m;
        dressFrame(k, mine, edges, order, g, v, out, dot, m);
      }
      return out;
    case SudokuRule.samuraiMix:
      for (final (k, (at, m)) in p.frames.indexed) {
        bool mine(int c) =>
            c % w - at % w >= 0 &&
            c % w - at % w < m &&
            c ~/ w - at ~/ w >= 0 &&
            c ~/ w - at ~/ w < m;
        dressFrame(k, mine, edges, order, g, v, out, dot, m);
      }
      return out;
    case SudokuRule.chain:
      final below = order.where((c) => c > n * w).toList();
      final above = order.where((c) => c < n * w).toList();
      for (final c in below) {
        if (out.length >= n) break;
        if (!free(c)) continue;
        final near = [
          for (final z in g.neighbours(c))
            if (z > n * w && free(z)) z,
        ];
        for (final z in near) {
          final from = above.where(
            (a) => !used.contains(a) && v[a] == v[c] + v[z],
          ).toList();
          if (from.isEmpty) continue;
          used.addAll([c, z, from.first]);
          final pair = [c, z]..sort();
          out.add(
            LoopClue('ref', from.first, n: out.length, text: pair.join('.')),
          );
          break;
        }
      }
      return out.length < n - 1 ? null : out;
    case SudokuRule.patchwork:
      final names = [...'ABCDEF'.split('')];
      final boxes = [for (var k = 0; k < 9; k++) k]..shuffle(rnd);
      for (final (k, name) in names.indexed) {
        final own = [
          for (var c = 0; c < 9; c++)
            boxes[k] ~/ 3 * 27 + boxes[k] % 3 * 3 + c ~/ 3 * 9 + c % 3,
        ];
        final inside = edges
            .where((e) => own.contains(g.ends(e).$1) && own.contains(g.ends(e).$2))
            .toList();
        if (!'ADCF'.contains(name)) {
          out.add(LoopClue('kind', own.first, text: name));
        }
        switch (name) {
          case 'A':
            less(inside.take(9));
          case 'B':
            for (final e in inside) {
              if (dot(e, 0) || dot(e, 1)) {
                out.add(LoopClue('dot', e, n: dot(e, 0) ? 0 : 1));
              }
            }
          case 'C':
            final cage = pieceCages(own, g, v);
            out.addAll(cage);
          case 'D':
            out.addAll(pieceOps(inside, g, v) ?? const []);
          case 'E':
            for (final e in inside) {
              final (a, z) = g.ends(e);
              if (squareNumbers.contains(v[a] * 10 + v[z])) {
                out.add(LoopClue('squa', e));
              }
            }
          case 'F':
            out.add(LoopClue('kind', own.first, text: 'F'));
            for (final c in own) {
              for (final way in ways) {
                final ray = bare.freeRay(c, way).where(own.contains);
                if (ray.any((x) => v[x] == v[c] + 1)) {
                  out.add(LoopClue('arr', c, text: way));
                }
              }
            }
        }
      }
      return out;
    case SudokuRule.pieceCages:
      return pieceCages(open, g, v);
    case SudokuRule.pieceResults:
      return pieceOps(edges, g, v);
    case SudokuRule.pieceLess:
      less(edges.take(11));
      return out;
    default:
      throw StateError(rule.slug);
  }
}

/// Каждому полю свои знаки, чтобы соседние поля решались по-разному.
void dressFrame(
  int k,
  bool Function(int) mine,
  List<int> edges,
  List<int> order,
  LoopGrid g,
  List<int> v,
  List<LoopClue> out,
  bool Function(int, int) dot,
  int n,
) {
  final own = edges.where((e) => mine(g.ends(e).$1) && mine(g.ends(e).$2));
  switch (k) {
    case 0:
      out.addAll([
        for (final e in own.take(n))
          LoopClue(
            'less',
            e,
            text: v[g.ends(e).$1] < v[g.ends(e).$2] ? '<' : '>',
          ),
      ]);
    case 1:
      out.addAll([
        for (final e in own.where((e) => dot(e, 0)).take(n))
          LoopClue('dot', e, n: 0),
      ]);
    case 2:
      out.addAll([
        for (final c in order.where(mine).take(n + 1))
          LoopClue(v[c].isOdd ? 'odd' : 'evn', c),
      ]);
    case 3:
      out.addAll([
        for (final e in own.where((e) => dot(e, 1)).take(n))
          LoopClue('dot', e, n: 1),
      ]);
    default:
      for (var t = 0; t < 200; t++) {
        final all = order.where(mine).toList();
        final q = walk(g, mine, all[rnd.nextInt(all.length)], 3);
        if (q == null || v[q[0]] >= v[q[1]] || v[q[1]] >= v[q[2]]) continue;
        out.add(LoopClue('therm', q.first, text: q.join('.')));
        break;
      }
  }
}

List<LoopClue> pieceCages(List<int> own, LoopGrid g, List<int> v) {
  final left = {...own}, out = <LoopClue>[];
  while (left.isNotEmpty) {
    final cage = [(left.toList()..shuffle(rnd)).first];
    left.remove(cage.first);
    final want = 2 + rnd.nextInt(2);
    while (cage.length < want) {
      final next = {
        for (final x in cage) ...g.neighbours(x).where(left.contains),
      }.toList();
      if (next.isEmpty) break;
      final z = next[rnd.nextInt(next.length)];
      left.remove(z);
      cage.add(z);
    }
    if (cage.length < 2) continue;
    cage.sort();
    out.add(
      LoopClue(
        'cage',
        cage.first,
        n: cage.fold(0, (s, x) => s + v[x]),
        text: cage.join('.'),
      ),
    );
  }
  return out;
}

/// Четыре числа: сумма, разность, произведение и частное, каждое по разу.
List<LoopClue>? pieceOps(List<int> edges, LoopGrid g, List<int> v) {
  final out = <LoopClue>[], left = [...edges]..shuffle(rnd);
  for (final op in const ['/', '*', '+', '-']) {
    final at = left.indexWhere((e) {
      final (a, z) = g.ends(e);
      return op != '/' || max(v[a], v[z]) % min(v[a], v[z]) == 0;
    });
    if (at < 0) return null;
    final (a, z) = g.ends(left[at]);
    final hi = max(v[a], v[z]), lo = min(v[a], v[z]);
    out.add(
      LoopClue(
        'op',
        left.removeAt(at),
        n: switch (op) {
          '/' => hi ~/ lo,
          '*' => hi * lo,
          '+' => hi + lo,
          _ => hi - lo,
        },
      ),
    );
  }
  return out;
}

/// Четыре пирамиды по девять клеток, основаниями к сторонам поля.
final pyramidZones = () {
  final up = [
    for (final (y, from, to) in const [(0, 1, 5), (1, 2, 4), (2, 3, 3)])
      for (var x = from; x <= to; x++) (x, y),
  ];
  var now = up;
  return [
    for (var k = 0; k < 4; k++)
      () {
        final zone = [for (final (x, y) in now) y * 9 + x]..sort();
        now = [for (final (x, y) in now) (8 - y, x)];
        return zone;
      }(),
  ];
}();

/// Отмеченные блоки режима «Один общий»: по три в каждом поле.
final spots = <List<int>>[];

/// Все 288 полей 4×4, у каждого четыре блока строками.
final _fours = () {
  final p = Plan(4, 4, 4)..frame(0, 4);
  final j = SudokuJudge(SudokuRule.spotOne, p.board(const []), plain: true);
  return [
    for (final v in solve(j, List.filled(16, 0), limit: 999, work: 99999)!)
      (
        v,
        [
          for (final c in const [0, 2, 8, 10])
            [v[c], v[c + 1], v[c + 4], v[c + 5]].join(),
        ],
      ),
  ];
}();

/// Решение, где у любых двух полей ровно один общий блок и все общие разные.
List<int>? spotted(Plan p) {
  spots.clear();
  // Два поля 4×4 делят ноль, два или четыре блока, поэтому один блок в каждом
  // поле остаётся без отметки.
  final all = [
    for (final (v, boxes) in _fours)
      if (boxes.toSet().length == 4)
        for (var gone = 0; gone < 4; gone++)
          (v, boxes, {...boxes}..remove(boxes[gone])),
  ]..shuffle(rnd);
  List<(List<int>, List<String>, Set<String>)>? go(
    List<(List<int>, List<String>, Set<String>)> got,
    Set<String> common,
    int from,
  ) {
    if (got.length == 4) return got;
    for (var k = from; k < all.length; k++) {
      final one = all[k];
      final here = [for (final g in got) one.$3.intersection(g.$3)];
      if (here.any((s) => s.length != 1)) continue;
      final names = {for (final s in here) s.first};
      if (names.length < here.length || names.any(common.contains)) continue;
      final next = go([...got, one], {...common, ...names}, k + 1);
      if (next != null) return next;
    }
    return null;
  }

  final got = go([all.first], {}, 1);
  if (got == null) return null;
  final v = List.filled(81, 0);
  for (final (f, (cells, boxes, marked)) in got.indexed) {
    final at = p.frames[f].$1;
    for (var c = 0; c < 16; c++) {
      v[at + c ~/ 4 * 9 + c % 4] = cells[c];
    }
    for (final (k, name) in boxes.indexed) {
      if (!marked.contains(name)) continue;
      final x = at + k ~/ 2 * 18 + k % 2 * 2;
      spots.add([x, x + 1, x + 9, x + 10]);
    }
  }
  return v;
}

void main(List<String> args) {
  final rule = SudokuRule.values.firstWhere((r) => r.slug == args.first);
  final limit = Duration(seconds: args.length > 1 ? int.parse(args[1]) : 50);
  rnd = Random(args.length > 2 ? int.parse(args[2]) : 5000 + rule.index);
  final skip = args.length > 4 ? int.parse(args[4]) : 0;
  const part = [.62, .55, .5, .45, .42, .38, .34, .3, .26, .22, .0];
  final geometry = rule.shapeOnly;
  final piece = rule.index >= SudokuRule.pieceDots.index;
  final why = <String, int>{};
  void no(String s) => why[s] = (why[s] ?? 0) + 1;
  final out = <String>[], seen = <String>{};
  final clock = Stopwatch()..start();
  while (out.length + skip < part.length && clock.elapsed < limit) {
    final level = out.length + skip;
    final p = layout(rule, level);
    if (p == null) {
      no('разметка');
      continue;
    }
    final early = rule == SudokuRule.pyramids
        ? decor(rule, p, const [])!
        : const <LoopClue>[];
    final loose = !const {
      SudokuRule.index258, SudokuRule.pyramids, SudokuRule.layers, //
      SudokuRule.donor, SudokuRule.ring, SudokuRule.flower, //
      SudokuRule.disjoint, SudokuRule.diceLink,
    }.contains(rule);
    final bare = SudokuJudge(rule, p.board(early), plain: loose);
    final List<int> v;
    if (rule == SudokuRule.spotOne) {
      final got = spotted(p);
      if (got == null) continue;
      v = got;
    } else {
      final got = solve(
        bare,
        List.filled(p.w * p.h, 0),
        limit: 1,
        work: int.parse(Platform.environment['WORK'] ?? '600'),
        shuffle: true,
      );
      if (got == null || got.isEmpty) {
        no('решения нет');
        continue;
      }
      v = got.first;
    }
    if ((rule == SudokuRule.halfCells || rule == SudokuRule.halfOutside) &&
        !split(p, v)) {
      no('разрезов мало');
      continue;
    }
    final marks = rule == SudokuRule.pyramids ? early : decor(rule, p, v);
    if (marks == null) {
      no('мало знаков');
      continue;
    }
    LoopBoard make(Iterable<int> givens) => p.board([
      for (final c in givens) LoopClue('giv', c, n: v[c]),
      ...marks,
    ], v);
    final judge = SudokuJudge(rule, make(const []));
    if (!judge.ok(v)) throw StateError('${rule.slug}: ${make(const []).encode()}');
    final plain = SudokuJudge(rule, make(const []), plain: true);
    List<int> only(Set<int> givens) => [
      for (var c = 0; c < v.length; c++) givens.contains(c) ? v[c] : 0,
    ];
    final givens = judge.inner.toSet();
    for (final c in [...givens]..shuffle(rnd)) {
      final drop = {c, ...judge.twins[c]}.where(givens.contains).toList();
      givens.removeAll(drop);
      if (solve(judge, only(givens), work: 60)?.length != 1) givens.addAll(drop);
    }
    final cells = judge.inner.length;
    final want = piece
        ? rule == SudokuRule.pieceCages
        ? const [5, 5, 5, 4, 4, 4, 4, 3, 3, 3, 3][level]
        : const [5, 5, 4, 4, 4, 3, 3, 2, 2, 1, 1][level]
        : (part[level] * cells).round();
    for (final c in [...judge.inner]..shuffle(rnd)) {
      if (givens.length >= want || givens.contains(c)) continue;
      final add = {c, ...judge.twins[c]};
      givens.addAll(add);
      if (!geometry && solve(plain, only(givens), work: 200)?.length == 1) {
        givens.removeAll(add);
      }
    }
    if (!piece && givens.length < want - cells ~/ 12) {
      no('данных мало');
      continue;
    }
    if (piece && givens.length > want + (level > 6 ? 1 : 0)) {
      no('данных много');
      continue;
    }
    if (cells - givens.length < 4) continue;
    if (!geometry && solve(plain, only(givens), work: 1500)?.length == 1) {
      no('условие лишнее');
      continue;
    }
    if (!seen.add(v.join())) continue;
    out.add(make(givens.toList()..sort()).encode());
    stderr.writeln('${out.length}: клеток $cells, данных ${givens.length}, знаков ${marks.length}');
  }
  File(args.length > 3 ? args[3] : 'tools/world_loops/${rule.slug}.txt')
      .writeAsStringSync('${out.join('\n')}\n');
  print('${rule.slug}: ${out.length} за ${clock.elapsed.inSeconds} с $why');
}
