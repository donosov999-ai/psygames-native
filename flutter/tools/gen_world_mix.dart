// Доски гибридов: dart run tools/gen_world_mix.dart <режим> [сек] [зерно] [файл]
// Сначала случайный верный ответ, затем подсказки снимаются, пока полный
// перебор находит ровно один ответ.
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/world_loops/mix.dart';
import 'package:psygames_flutter/games/world_loops/model.dart';

late Random rnd;
T any<T>(List<T> x) => x[rnd.nextInt(x.length)];

final class Draft {
  Draft(
    this.w,
    this.h, {
    this.regions = '',
    this.blocked = const {},
    this.empty = const {},
    this.number = 0,
    this.bank = const [],
    this.base = const [],
  });
  final int w, h;
  int number, liar = 0;
  String regions;
  Set<int> blocked, empty;
  List<String> bank;
  List<LoopClue> base;

  LoopBoard board({List<LoopClue> clues = const [], List<int>? answer}) =>
      LoopBoard(
        w: w,
        h: h,
        regions: regions,
        blocked: blocked,
        shaded: empty,
        number: number,
        clues: [...base, ...clues]..sort((a, z) => a.at - z.at),
        words: [answer == null ? '0' : answer.join('.'), ...bank],
      );
}

String letters(List<int> owner) => owner
    .map(
      (x) =>
          x < 0 || x > 50 ? '.' : String.fromCharCode(x < 26 ? 65 + x : 71 + x),
    )
    .join();

/// Случайные связные области с размерами от [least] до [most].
String? partition(
  LoopGrid g,
  int least,
  int most, {
  Set<int> out = const {},
  List<int> Function(int)? near,
  Iterable<int>? seeds,
}) {
  final next = near ?? (c) => g.neighbours(c).toList();
  final owner = [for (var c = 0; c < g.size; c++) out.contains(c) ? 99 : -1];
  if (seeds != null) {
    var id = 0;
    for (final s in seeds) {
      owner[s] = id++;
    }
    while (owner.contains(-1)) {
      final grow = [
        for (var c = 0; c < g.size; c++)
          if (owner[c] == -1 &&
              next(c).any((x) => owner[x] >= 0 && owner[x] < 99))
            c,
      ];
      if (grow.isEmpty) return null;
      final c = any(grow);
      final by = [
        for (final x in next(c))
          if (owner[x] >= 0 && owner[x] < 99) owner[x],
      ];
      by.sort(
        (a, z) =>
            owner.where((x) => x == a).length -
            owner.where((x) => x == z).length,
      );
      owner[c] = rnd.nextInt(3) == 0 ? any(by) : by.first;
    }
    for (var i = 0; i < id; i++) {
      final k = owner.where((x) => x == i).length;
      if (k < least || k > most) return null;
    }
    return letters(owner);
  }
  var id = 0;
  while (owner.contains(-1)) {
    final free = [
      for (var c = 0; c < g.size; c++)
        if (owner[c] == -1) c,
    ]..shuffle(rnd);
    int room(int c) => next(c).where((x) => owner[x] == -1).length;
    free.sort((a, z) => room(a) - room(z));
    final r = [free.first];
    owner[free.first] = id;
    final want = least + rnd.nextInt(most - least + 1);
    while (r.length < want) {
      final grow = [
        for (final c in r)
          for (final x in next(c))
            if (owner[x] == -1) x,
      ];
      if (grow.isEmpty) break;
      final x = any(grow);
      owner[x] = id;
      r.add(x);
    }
    if (r.length < least) return null;
    id++;
  }
  return id > 50 ? null : letters(owner);
}

List<int>? permutation(int side, bool Function(int y, int x) may) {
  final out = <int>[];
  bool go(int y) {
    if (y == side) return true;
    for (final x in [for (var i = 0; i < side; i++) i]..shuffle(rnd)) {
      if (out.contains(x) || !may(y, x)) continue;
      out.add(x);
      if (go(y + 1)) return true;
      out.removeLast();
    }
    return false;
  }

  return go(0) ? out : null;
}

Set<int> frameOf(int w, int h) => {
  for (var x = 0; x < w; x++) ...[x, (h - 1) * w + x],
  for (var y = 0; y < h; y++) ...[y * w, y * w + w - 1],
};
Set<int> headOf(int w) => {
  for (var i = 0; i < w; i++) ...[i, i * w],
};

/// Поле до ответа.
Draft? draft(MixRule rule, int s) {
  switch (rule) {
    case MixRule.windows || MixRule.dottedWindows:
      final head = rule == MixRule.dottedWindows ? 1 : 0, w = s + head;
      final owner = List.filled(w * w, -1);
      var id = 0;
      final want = s < 5
          ? 2
          : s == 5
          ? 3 + rnd.nextInt(2)
          : 4 + rnd.nextInt(4);
      for (var t = 0; t < 60 && id < want; t++) {
        final x = head + rnd.nextInt(s - 1), y = head + rnd.nextInt(s - 1);
        final four = [
          y * w + x,
          y * w + x + 1,
          (y + 1) * w + x,
          (y + 1) * w + x + 1,
        ];
        if (four.any((c) => owner[c] >= 0)) continue;
        for (final c in four) {
          owner[c] = id;
        }
        id++;
      }
      final out = head == 1 ? headOf(w) : <int>{};
      return Draft(w, w, regions: letters(owner), blocked: out, empty: out);
    case MixRule.dottedTapa ||
        MixRule.dottedChain ||
        MixRule.dottedDominion ||
        MixRule.swords ||
        MixRule.traitorFleet ||
        MixRule.pairsInRow ||
        MixRule.figures:
      final out = headOf(s + 1);
      return Draft(s + 1, s + 1, blocked: out, empty: out);
    case MixRule.candy:
      final out = headOf(s + 1);
      final hole = {
        for (var c = 0; c < (s + 1) * (s + 1); c++)
          if (!out.contains(c) && rnd.nextDouble() < .1) c,
      };
      return Draft(s + 1, s + 1, blocked: {...out, ...hole}, empty: out);
    case MixRule.kakuroStars:
      final w = s + 1, out = headOf(w);
      final hole = <int>{};
      for (var c = 0; c < w * w; c++) {
        if (!out.contains(c) && rnd.nextDouble() < .16) hole.add(c);
      }
      return Draft(w, w, blocked: {...out, ...hole});
    case MixRule.tapaPair:
      final gap = {for (var x = 0; x < s; x++) s * s + x};
      return Draft(s, 2 * s + 1, blocked: gap, empty: gap);
    case MixRule.codedPair:
      final gap = {for (var x = 0; x < s; x++) s * s + x};
      return Draft(s, 2 * s + 1, blocked: gap, empty: gap);
    case MixRule.aqreStars || MixRule.litsStars || MixRule.easyStars:
      final head = rule == MixRule.easyStars ? 1 : 0, w = s + 2 * head;
      final p = permutation(s, (y, x) => true);
      if (p == null) return null;
      for (var y = 1; y < s; y++) {
        if ((p[y] - p[y - 1]).abs() < 2) return null;
      }
      final out = head == 1 ? frameOf(w, w) : <int>{};
      final r = partition(
        LoopGrid(w, w),
        rule == MixRule.aqreStars
            ? 3
            : rule == MixRule.litsStars
            ? 5
            : 4,
        9,
        out: out,
        seeds: [for (var y = 0; y < s; y++) (y + head) * w + p[y] + head],
      );
      return r == null
          ? null
          : Draft(w, w, regions: r, blocked: out, empty: out);
    case MixRule.cloneWars:
      final r = partition(LoopGrid(s, s), 3, 7);
      return r == null ? null : Draft(s, s, regions: r);
    case MixRule.threeRules:
      final r = partition(LoopGrid(s, s), 3, 5);
      return r == null ? null : Draft(s, s, regions: r);
    case MixRule.traitorShade:
      final r = partition(LoopGrid(s, s), 3, 7);
      return r == null ? null : Draft(s, s, regions: r);
    case MixRule.doubleRipple || MixRule.rippleSuguru:
      final r = partition(LoopGrid(s, s), 1, s < 5 ? 4 : 5);
      return r == null ? null : Draft(s, s, regions: r);
    case MixRule.skyHitori ||
        MixRule.easy123 ||
        MixRule.hiddenTowers ||
        MixRule.traitorNumbers:
      final out = frameOf(s + 2, s + 2);
      return Draft(s + 2, s + 2, blocked: out, empty: out);
    case MixRule.hiddenMagnets:
      final w = s + 2, out = frameOf(w, w);
      final r = partition(LoopGrid(w, w), 2, 2, out: out);
      return r == null
          ? null
          : Draft(w, w, regions: r, blocked: out, empty: out);
    case MixRule.quadTents ||
        MixRule.quadAbc ||
        MixRule.quadTowers ||
        MixRule.sumTowers:
      final w = 2 * s + 1;
      final gap = {
        for (var i = 0; i < w; i++) ...[i * w + s, s * w + i],
      };
      return Draft(w, w, blocked: gap, empty: gap);
    case MixRule.niagara:
      return Draft(2 * s + 1, s);
    case MixRule.easyPool:
      final w = s, holes = <int>{};
      for (var t = 0; t < s + 1; t++) {
        holes.add(rnd.nextInt(w * w));
      }
      return Draft(w, w, blocked: holes);
    case MixRule.bars:
      final holes = <int>{};
      while (holes.length < s * s * .3) {
        holes.add(rnd.nextInt(s * s));
      }
      return Draft(s, s, blocked: holes);
    case MixRule.hexaHungary || MixRule.hexKropki:
      final r = rule == MixRule.hexKropki
              ? (s < 5 ? 1 : 2)
              : (s < 5
                    ? 1
                    : s < 7
                    ? 2
                    : 3),
          w = 2 * r + 1;
      final g = LoopGrid(w, w), out = <int>{};
      for (var y = 0; y < w; y++) {
        final len = w - (y - r).abs(),
            from =
                ((w - len) + (y.isOdd == r.isOdd ? 0 : (y.isOdd ? -1 : 1))) ~/
                2;
        for (var x = 0; x < w; x++) {
          if (x < from || x >= from + len) out.add(y * w + x);
        }
      }
      if (rule == MixRule.hexKropki) {
        return Draft(
          w,
          w,
          blocked: out,
          empty: out,
          number: r == 1 ? 4 : 5 + rnd.nextInt(3),
        );
      }
      final parts = partition(
        g,
        4,
        7,
        out: out,
        near: (c) => [
          for (final way in mixHexWays)
            if (hexStep(g, c, way) case final x when x >= 0) x,
        ],
      );
      return parts == null
          ? null
          : Draft(w, w, regions: parts, blocked: out, empty: out, number: 3);
    case MixRule.hexaIslands:
      final w = s, g = LoopGrid(w, w), owner = List.filled(w * w, -1);
      List<int> near(int c) => [
        for (final way in mixHexWays)
          if (hexStep(g, c, way) case final x when x >= 0) x,
      ];
      final count = s < 6 ? 2 : 3;
      for (var i = 0; i < count; i++) {
        final free = [
          for (var c = 0; c < w * w; c++)
            if (owner[c] < 0 && near(c).every((x) => owner[x] < 0)) c,
        ];
        if (free.isEmpty) return null;
        final r = [any(free)];
        owner[r.first] = i;
        final want = 6 + rnd.nextInt(4);
        while (r.length < want) {
          final grow = [
            for (final c in r)
              for (final x in near(c))
                if (owner[x] < 0 &&
                    near(x).every((z) => owner[z] < 0 || owner[z] == i))
                  x,
          ];
          if (grow.isEmpty) break;
          final x = any(grow);
          owner[x] = i;
          r.add(x);
        }
        if (r.length < 5) return null;
      }
      final out = {
        for (var c = 0; c < w * w; c++)
          if (owner[c] < 0) c,
      };
      return Draft(w, w, blocked: out, empty: out);
    case MixRule.snail:
      return Draft(s, s, number: s < 6 ? 3 : 3 + rnd.nextInt(2));
    default:
      return Draft(s, s);
  }
}

List<int>? solve(MixRule rule, Draft d, {int steps = 80}) {
  final got = MixSolver(
    MixJudge(rule, d.board()),
    steps: steps,
    pick: rnd.nextInt,
  ).run(1);
  return got == null || got.isEmpty ? null : got.first;
}

/// Ответ и подсказки, без которых поле не имеет смысла.
List<int>? answer(MixRule rule, Draft d, int s) {
  final g = LoopGrid(d.w, d.h), w = d.w;
  final inner = [
    for (var c = 0; c < g.size; c++)
      if (!d.blocked.contains(c)) c,
  ];
  List<int> near(int c) => [
    for (final x in g.neighbours(c))
      if (!d.blocked.contains(x)) x,
  ];
  List<int> ring(int c) => [
    for (var dy = -1; dy < 2; dy++)
      for (var dx = -1; dx < 2; dx++)
        if ((dx != 0 || dy != 0) &&
            c % w + dx >= 0 &&
            c % w + dx < w &&
            c ~/ w + dy >= 0 &&
            c ~/ w + dy < d.h)
          if (!d.blocked.contains(c + dy * w + dx)) c + dy * w + dx,
  ];
  List<(int, int)> at(Iterable<int> r) => [for (final c in r) (c % w, c ~/ w)];
  List<int> blank() => [
    for (var c = 0; c < g.size; c++) d.blocked.contains(c) ? 0 : 2,
  ];
  List<int>? grow(
    List<int> v,
    int from,
    int size, {
    required bool Function(int) may,
  }) {
    if (!may(from)) return null;
    final r = [from];
    while (r.length < size) {
      final next = [
        for (final c in r)
          for (final x in near(c))
            if (!r.contains(x) && may(x)) x,
      ];
      if (next.isEmpty) return null;
      r.add(any(next));
    }
    return r;
  }

  switch (rule) {
    case MixRule.dottedChain:
      final v = blank(), forms = <String>{}, base = <LoopClue>[];
      bool may(int c) => v[c] == 2 && near(c).every((x) => v[x] == 2);
      for (var t = 0; t < 60; t++) {
        final spots = base.isEmpty
            ? inner
            : [
                for (final c in inner)
                  if (may(c) && ring(c).any((x) => v[x] == 1)) c,
              ];
        if (spots.isEmpty) break;
        final r = grow(v, any(spots), 1 + rnd.nextInt(5), may: may);
        if (r == null || !forms.add(mixShape(at(r)))) continue;
        for (final c in r) {
          v[c] = 1;
        }
        base.add(LoopClue('num', any(r), n: r.length));
      }
      if (base.length < 3) return null;
      d.base = base;
      return v;
    case MixRule.dottedDominion:
      final v = blank();
      for (var t = 0; t < 40 * s; t++) {
        final a = any(inner), z = any(near(a));
        bool free(int c, int o) =>
            v[c] == 2 && near(c).every((x) => x == o || v[x] == 2);
        if (free(a, z) && free(z, a)) v[a] = v[z] = 1;
      }
      return v;
    case MixRule.litsGuard:
      final v = blank(), shape = <int, String>{};
      for (var t = 0; t < 80; t++) {
        final dark = [
          for (final c in inner)
            if (v[c] == 1) c,
        ];
        final spots = dark.isEmpty
            ? inner
            : [
                for (final c in inner)
                  if (v[c] == 2 && near(c).any((x) => v[x] == 1)) c,
              ];
        if (spots.isEmpty) break;
        final r = grow(v, any(spots), 4, may: (c) => v[c] == 2);
        if (r == null) continue;
        final form = mixShape(at(r));
        if (form == mixShape(const [(0, 0), (1, 0), (0, 1), (1, 1)])) continue;
        if (r.any((c) => near(c).any((x) => shape[x] == form))) continue;
        for (final c in r) {
          v[c] = 1;
        }
        bool square = false;
        for (final c in inner) {
          final q = [c, c + 1, c + w, c + w + 1];
          if (c % w + 1 < w && c ~/ w + 1 < w && q.every((x) => v[x] == 1)) {
            square = true;
          }
        }
        if (square) {
          for (final c in r) {
            v[c] = 2;
          }
          continue;
        }
        for (final c in r) {
          shape[c] = form;
        }
      }
      return shape.length < s * s * .4 ? null : v;
    case MixRule.swords:
      final v = blank(), base = <LoopClue>[], used = <int>{};
      const back = {'u': 'd', 'd': 'u', 'l': 'r', 'r': 'l'};
      for (
        var t = 0;
        t < 80 && base.length < (s < 5 ? 2 : 3 + rnd.nextInt(2));
        t++
      ) {
        final c = any(inner), way = any(const ['u', 'r', 'd', 'l']);
        if (used.contains(c) || v[c] == 1) continue;
        int go(String way) {
          final (dx, dy) = mixWays[way]!;
          final x = c % w + dx, y = c ~/ w + dy;
          return x < 1 || y < 1 || x >= w || y >= w ? -1 : y * w + x;
        }

        final a = go(way), z = go(back[way]!);
        if (a < 0 || z < 0) continue;
        bool may(int x) =>
            x != c &&
            !used.contains(x) &&
            v[x] == 2 &&
            near(x).every((k) => v[k] == 2);
        final k = 1 + rnd.nextInt(3);
        final one = grow(v, a, 2 * k, may: may);
        if (one == null) continue;
        for (final x in one) {
          v[x] = 1;
        }
        final two = grow(v, z, k, may: may);
        if (two == null) {
          for (final x in one) {
            v[x] = 2;
          }
          continue;
        }
        for (final x in two) {
          v[x] = 1;
        }
        used.add(c);
        base.add(LoopClue('swo', c, text: way));
      }
      if (base.length < 2) return null;
      d.base = base;
      return v;
    case MixRule.hexaIslands:
      final v = blank();
      List<int> by(int c) => [
        for (final way in mixHexWays)
          if (hexStep(g, c, way) case final x
              when x >= 0 && !d.blocked.contains(x))
            x,
      ];
      final bank = <String>[];
      final want = s < 6 ? 2 : 3 + rnd.nextInt(2);
      for (var t = 0; t < 100 && bank.length < want; t++) {
        bool may(int c) => v[c] == 2 && by(c).every((x) => v[x] == 2);
        final r = [any(inner)];
        if (!may(r.first)) continue;
        final size = 2 + rnd.nextInt(3);
        while (r.length < size) {
          final next = [
            for (final c in r)
              for (final x in by(c))
                if (!r.contains(x) && may(x)) x,
          ];
          if (next.isEmpty) break;
          r.add(any(next));
        }
        final form = hexShape(r, w);
        if (r.length < 2 || bank.contains(form)) continue;
        for (final c in r) {
          v[c] = 1;
        }
        bank.add(form);
      }
      if (bank.length < 2) return null;
      d.bank = bank..sort();
      return v;
    case MixRule.quadTents:
      final v = blank(), trees = <int>{};
      // Сначала палатки с равными числами на стыках, затем деревья.
      final half = {
        for (var i = 0; i < 2 * s + 1; i++)
          if (i != s) ...{
            [for (var x = 0; x < s; x++) i * w + x]: [
              for (var x = s + 1; x < w; x++) i * w + x,
            ],
            [for (var y = 0; y < s; y++) y * w + i]: [
              for (var y = s + 1; y < w; y++) y * w + i,
            ],
          },
      };
      int count(List<int> r) => r.where((c) => v[c] == 1).length;
      var fair = false;
      for (var k = 0; k < 4000 && !fair; k++) {
        for (final c in inner) {
          v[c] = 2;
        }
        for (final c in [...inner]..shuffle(rnd)) {
          if (rnd.nextInt(6) > 0 && !ring(c).any((x) => v[x] == 1)) v[c] = 1;
        }
        fair = half.entries.every((e) => count(e.key) == count(e.value));
      }
      if (!fair) return null;
      for (final c in [
        for (final c in inner)
          if (v[c] == 1) c,
      ]..shuffle(rnd)) {
        final by = [
          for (final x in near(c))
            if (!trees.contains(x) && v[x] == 2) x,
        ];
        if (by.isEmpty) return null;
        trees.add(any(by));
      }
      d.base = [for (final t in trees) LoopClue('tre', t)];
      return trees.length < s * 2 ? null : v;
    case MixRule.snakesLand:
      final v = List.filled(g.size, 1), base = <LoopClue>[];
      for (var t = 0; t < 200; t++) {
        final heavy = [
          for (final c in inner)
            if (c % w + 1 < w &&
                c ~/ w + 1 < d.h &&
                [c, c + 1, c + w, c + w + 1].every((x) => v[x] == 1))
              any([c, c + 1, c + w, c + w + 1]),
        ];
        if (heavy.isEmpty && base.length > 1) break;
        final from = heavy.isEmpty ? any(inner) : any(heavy);
        bool may(int c, List<int> r) =>
            v[c] == 1 && !r.contains(c) && near(c).every((x) => v[x] == 1);
        if (!may(from, const [])) continue;
        final r = [from], size = 1 + rnd.nextInt(6);
        while (r.length < size) {
          final next = [
            for (final x in near(r.last))
              if (may(x, r) &&
                  ring(x).every(
                    (z) =>
                        !r.contains(z) ||
                        z == r.last ||
                        r.length > 1 && z == r[r.length - 2],
                  ))
                x,
          ];
          if (next.isEmpty) break;
          r.add(any(next));
        }
        for (final c in r) {
          v[c] = 2;
        }
        base.add(LoopClue('num', r.first, n: r.length));
      }
      d.base = base;
      return v;
    case MixRule.traitorFleet:
      final liar = 1 + rnd.nextInt(4), v = blank(), fleet = <int>[];
      final want = s < 5
          ? [3, 2, 1]
          : s < 6
          ? [3, 2, 2, 1]
          : [4, 3, 2, 2, 1];
      final list = [...want, if (liar == 4) any(want)];
      for (final k in list) {
        var done = false;
        for (var t = 0; t < 60 && !done; t++) {
          final c = any(inner), step = rnd.nextBool() ? 1 : w;
          final r = [for (var i = 0; i < k; i++) c + i * step];
          if (r.any((x) => x >= g.size || d.blocked.contains(x) || v[x] == 1) ||
              step == 1 && r.last ~/ w != c ~/ w) {
            continue;
          }
          if (r.any((x) => near(x).any((z) => v[z] == 1))) continue;
          if (liar != 3 && r.any((x) => ring(x).any((z) => v[z] == 1))) {
            continue;
          }
          for (final x in r) {
            v[x] = 1;
          }
          done = true;
        }
        if (!done) return null;
        fleet.add(k);
      }
      if (liar == 3 &&
          !inner.any(
            (c) =>
                v[c] == 1 &&
                ring(c).any((x) => v[x] == 1 && !near(c).contains(x)),
          )) {
        return null;
      }
      d.liar = liar;
      d.bank = [...want.map((x) => '$x')];
      return v;
    case MixRule.pairsInRow:
      final v = List.filled(g.size, 0), rest = 2 * s + 1;
      final rows = <(int, int)>[];
      bool go(int y) {
        if (y == s) return true;
        final all = [
          for (var a = 1; a <= s; a++)
            for (var z = a + 2; z <= s; z++) (a, z),
        ]..shuffle(rnd);
        for (final p in all) {
          if ([
            p.$1,
            p.$2,
          ].any((x) => rows.where((r) => r.$1 == x || r.$2 == x).length > 1)) {
            continue;
          }
          if (rows.isNotEmpty &&
              [p.$1, p.$2].any(
                (x) =>
                    (rows.last.$1 - x).abs() < 2 ||
                    (rows.last.$2 - x).abs() < 2,
              )) {
            continue;
          }
          rows.add(p);
          if (go(y + 1)) return true;
          rows.removeLast();
        }
        return false;
      }
      if (!go(0)) return null;
      final numbers = [for (var k = 1; k <= 2 * s; k++) k]..shuffle(rnd);
      for (final c in inner) {
        v[c] = rest;
      }
      for (final (y, (a, z)) in rows.indexed) {
        v[(y + 1) * w + a] = numbers.removeLast();
        v[(y + 1) * w + z] = numbers.removeLast();
      }
      return v;
    case MixRule.bars:
      return [
        for (var c = 0; c < g.size; c++)
          d.blocked.contains(c) ? 0 : 1 + rnd.nextInt(2),
      ];
    case MixRule.skyHitori || MixRule.hiddenHitori:
      // Числа без повторов, закраска случайна, затем тёмным клеткам — повторы.
      final from = rule == MixRule.skyHitori ? 1 : 0;
      final p = permutation(s, (y, x) => true)!,
          q = permutation(s, (y, x) => true)!;
      final num = {
        for (final c in inner) c: (p[c ~/ w - from] + q[c % w - from]) % s + 1,
      };
      d.base = [for (final c in inner) LoopClue('pri', c, n: num[c]!)];
      final v = blank();
      for (final c in [...inner]..shuffle(rnd)) {
        if (near(c).any((x) => v[x] == 1) || rnd.nextInt(5) == 0) continue;
        v[c] = 1;
        final light = [
          for (final x in inner)
            if (v[x] == 2) x,
        ];
        final seen = {light.first}, queue = [light.first];
        while (queue.isNotEmpty) {
          for (final x in near(queue.removeLast())) {
            if (v[x] == 2 && seen.add(x)) queue.add(x);
          }
        }
        if (seen.length < light.length) v[c] = 2;
      }
      List<int> line(int c) => [
        for (final x in inner)
          if (x != c && (x % w == c % w || x ~/ w == c ~/ w)) x,
      ];
      if (from == 0) {
        final hid = permutation(s, (y, x) => v[y * w + x] == 2);
        if (hid == null) return null;
        for (final (y, x) in hid.indexed) {
          final c = y * w + x;
          num[c] =
              num[any([
                for (final z in line(c))
                  if (v[z] == 2) z,
              ])]!;
        }
        if ({for (final (y, x) in hid.indexed) num[y * w + x]}.length < s) {
          return null;
        }
        // Невидимая клетка не должна помогать сама себе: остальные без повторов.
      }
      final hidden = {for (final c in inner) c: num[c]!};
      for (final c in inner) {
        if (v[c] == 1) {
          num[c] =
              hidden[any([
                for (final x in line(c))
                  if (v[x] == 2) x,
              ])]!;
      }
        }
      d.base = [for (final c in inner) LoopClue('pri', c, n: num[c]!)];
      return v;
    default:
      return solve(
        rule,
        d,
        steps: rule == MixRule.threeRules || rule == MixRule.cloneWars
            ? 250
            : 120,
      );
  }
}

/// Верные подсказки, которые можно снимать по одной; порядок — от лучших.
List<LoopClue>? clues(MixRule rule, Draft d, List<int> v, int s) {
  final b = d.board(answer: v), j = MixJudge(rule, b);
  final g = b.grid, w = d.w;
  final inner = j.cells;
  final light = [
    for (final c in inner)
      if (v[c] == 2 && j.clueAt[c] < 0) c,
  ]..shuffle(rnd);
  List<int> ring(int c) => [
    for (final x in j.around[c])
      if (x >= 0) x,
  ];
  int dark(Iterable<int> r) => r.where((c) => v[c] == 1).length;
  List<int> runsAt(int c, List<int> weights, {Set<int> off = const {}}) {
    final r = [
      for (final x in j.around[c]) x < 0 || off.contains(x) ? 0 : weights[v[x]],
    ];
    final gap = r.indexOf(0), out = <int>[];
    var run = 0;
    for (var i = 0; i <= 8; i++) {
      final k = r[((gap < 0 ? 0 : gap) + i) % 8];
      if (k == 0 || i == 8 && gap < 0) {
        if (run > 0) out.add(run);
        run = 0;
      } else if (i < 8) {
        run += k;
      }
    }
    return out.isEmpty ? [0] : (out..sort());
  }

  List<LoopClue> tapa({
    List<int> weights = const [0, 1, 0, 1],
    Set<int> off = const {},
  }) => [
    for (final c in light)
      LoopClue('tapa', c, text: runsAt(c, weights, off: off).join('.')),
  ];
  List<LoopClue> given([Iterable<int>? of]) => [
    for (final c in [...(of ?? inner)]..shuffle(rnd))
      if (j.fixed[c] == 0) LoopClue('giv', c, n: v[c]),
  ];
  // Точки: каждая N-я тёмная.
  final step = 2 + rnd.nextInt(s < 5 ? 2 : 4);
  final spots = <int>{};
  var k = 0;
  for (final c in inner) {
    if (v[c] == 1 && ++k % step == 0) spots.add(c);
  }
  List<LoopClue> dots() => [
    for (var i = 1; i < w; i++) ...[
      LoopClue('out', i, n: spots.where((c) => c % w == i).length),
      LoopClue('out', i * w, n: spots.where((c) => c ~/ w == i).length),
    ],
  ];
  List<LoopClue> edge(int Function(List<int> line, int at) of) => [
    for (final c in d.empty)
      if (c != 0 && c != w - 1 && c != g.size - 1 && c != g.size - w)
        if ((c ~/ w == 0
                ? 'd'
                : c ~/ w == d.h - 1
                ? 'u'
                : c % w == 0
                ? 'r'
                : 'l')
            case final way)
          if (of(j.ray(c, way), c) case final n when n >= 0)
            LoopClue('out', c, n: n),
  ];
  int seen(
    List<int> line, {
    int skip = -1,
    bool sum = false,
    bool Function(int)? off,
  }) {
    var top = 0, got = 0;
    for (final c in line) {
      if (c == skip || off != null && off(v[c])) continue;
      if (v[c] > top) {
        top = v[c];
        got += sum ? top : 1;
      }
    }
    return got;
  }

  List<LoopClue> kropki({
    Set<int> off = const {},
    List<String> ways = const ['r', 'd'],
  }) => [
    for (final c in inner)
      for (final way in ways)
        if (j.step(c, way) case final x
            when x >= 0 && j.inside[x] && !off.contains(c) && !off.contains(x))
          if ((v[c] - v[x]).abs() == 1 || v[c] == 2 * v[x] || v[x] == 2 * v[c])
            LoopClue(
              'dot',
              c,
              text:
                  '$way${(v[c] - v[x]).abs() == 1 && (v[c] + v[x] != 3 || rnd.nextBool()) ? 'w' : 'b'}',
            ),
  ];
  Iterable<(int, List<int>, List<int>)> seams() sync* {
    for (final c in d.blocked) {
      final x = c % w, y = c ~/ w;
      if (x == w ~/ 2 && y != w ~/ 2) yield (c, j.ray(c, 'l'), j.ray(c, 'r'));
      if (y == w ~/ 2 && x != w ~/ 2) yield (c, j.ray(c, 'u'), j.ray(c, 'd'));
    }
  }

  Map<int, String> code(Iterable<int> numbers) {
    final all = {...numbers}.toList()..shuffle(rnd);
    return {
      for (final (i, x) in all.indexed) x: i < 10 ? 'ABCDEFGHJK'[i] : '-',
    };
  }

  int canal(int c, int want) => [
    for (final way in const ['u', 'r', 'd', 'l'])
      j.ray(c, way).takeWhile((x) => v[x] == want).length,
  ].fold(0, (a, z) => a + z);

  switch (rule) {
    case MixRule.windows:
      return given();
    case MixRule.dottedWindows:
      return [...dots(), ...given()];
    case MixRule.dottedTapa:
      return [...dots(), ...tapa()];
    case MixRule.dottedChain:
      return dots();
    case MixRule.dottedDominion:
      final all = j.parts(v, (x) => x == 2);
      if (all.length < 2 || all.length > 8) return null;
      return [
        ...dots(),
        for (final (i, p) in all.indexed)
          for (final c in p)
            if (rnd.nextInt(3) > 0) LoopClue('let', c, text: 'ABCDEFGH'[i]),
      ];
    case MixRule.dottedWall:
      return [
        for (final c in light)
          LoopClue(
            'two',
            c,
            n: dark(ring(c)),
            text: '${ring(c).where(spots.contains).length}',
          ),
      ];
    case MixRule.hiddenTapa:
      final hid = permutation(s, (y, x) => v[y * w + x] == 1);
      return hid == null
          ? null
          : tapa(off: {for (final (y, x) in hid.indexed) y * w + x});
    case MixRule.blackHoles:
      return [
        for (final c in light)
          LoopClue('tapa', c, text: runsAt(c, const [0, 1, 0, 3]).join('.')),
      ];
    case MixRule.tapaChess:
      final men = <int, List<LoopClue>>{};
      for (final c in light) {
        for (final kind in const ['R', 'B', 'K', 'Q']) {
          final hit = [
            for (final way in switch (kind) {
              'R' => const ['u', 'r', 'd', 'l'],
              'B' => const ['a', 'b', 'c', 'e'],
              _ => const ['u', 'r', 'd', 'l', 'a', 'b', 'c', 'e'],
            })
              ...kind == 'K' ? j.ray(c, way).take(1) : j.ray(c, way),
          ];
          (men[dark(hit)] ??= []).add(LoopClue('man', c, text: kind));
        }
      }
      final best = men.entries
          .where(
            (e) =>
                e.key > 1 &&
                e.key < 9 &&
                {for (final m in e.value) m.at}.length > 3,
          )
          .toList();
      if (best.isEmpty) return null;
      final pool = any(best).value..shuffle(rnd),
          at = <int>{},
          base = <LoopClue>[];
      for (final m in pool) {
        if (base.length < (s < 5 ? 2 : 3) && at.add(m.at)) base.add(m);
      }
      d.base = base;
      return tapa().where((c) => !at.contains(c.at)).toList();
    case MixRule.tapaGuard:
      final rows = <(int, List<(int, String)>)>[];
      for (final c in light) {
        final nums = runsAt(c, const [0, 1, 0, 1]);
        if (nums.first == 0) continue;
        final len = {
          for (final way in const ['u', 'r', 'd', 'l'])
            way: dark(j.ray(c, way)),
        };
        if (nums.length == 1) {
          if (len.containsValue(nums.first)) rows.add((c, [(nums.first, '')]));
          continue;
        }
        final ways = [...len.keys]..shuffle(rnd);
        final got = <(int, String)>[];
        for (final n in nums) {
          final way = ways.where((x) => len[x] == n).firstOrNull;
          if (way == null) break;
          ways.remove(way);
          got.add((n, way));
        }
        if (got.length == nums.length) rows.add((c, got));
      }
      final map = code([
        for (final r in rows)
          for (final x in r.$2) x.$1,
      ]);
      return map.length > 6
          ? null
          : [
              for (final (c, r) in rows)
                LoopClue(
                  'let',
                  c,
                  text: r.map((x) => '${map[x.$1]}${x.$2}').join('.'),
                ),
            ];
    case MixRule.clonedCanal:
      final cage = <(int, int)>[];
      for (var t = 0; t < 400 && cage.isEmpty; t++) {
        final cw = 2 + rnd.nextInt(2), ch = 5 - cw;
        final a = rnd.nextInt(w - cw + 1) + rnd.nextInt(w - ch + 1) * w,
            z = rnd.nextInt(w - cw + 1) + rnd.nextInt(w - ch + 1) * w;
        final cells = [
          for (var y = 0; y < ch; y++)
            for (var x = 0; x < cw; x++) y * w + x,
        ];
        final one = {for (final c in cells) a + c},
            two = {for (final c in cells) z + c};
        if (one.intersection(two).isNotEmpty ||
            cells.any((c) => v[a + c] != v[z + c])) {
          continue;
        }
        for (final c in cells) {
          cage.add((a + c, z + c));
        }
      }
      if (cage.isEmpty) return null;
      d.base = [for (final (a, z) in cage) LoopClue('cln', a, text: '$a-$z')];
      final map = code([
        for (final c in light)
          if (canal(c, 1) case final n when n > 0 && n < 9) n,
      ]);
      return map.length > 7
          ? null
          : [
              for (final c in light)
                if (map[canal(c, 1)] case final l?) LoopClue('see', c, text: l),
            ];
    case MixRule.codedPair:
      final top = {
        for (final c in light)
          if (c < w * w) c: canal(c, 2) + 1,
      };
      final low = {
        for (final c in light)
          if (c > w * w) c: runsAt(c, const [0, 1, 0, 1]),
      }..removeWhere((c, r) => r.first == 0);
      final shared = top.values.toSet().intersection({
        for (final r in low.values) ...r,
      });
      if (shared.isEmpty) return null;
      final map = code([
        ...top.values.where((x) => x < 10),
        for (final r in low.values) ...r,
      ]);
      return map.length > 8
          ? null
          : [
              for (final e in top.entries)
                if (map[e.value] case final l?) LoopClue('see', e.key, text: l),
              for (final e in low.entries)
                LoopClue(
                  'let',
                  e.key,
                  text: e.value.map((x) => map[x]).join('.'),
                ),
            ];
    case MixRule.tapaPair:
      return [
        for (final c in d.blocked)
          LoopClue(
            'gap',
            c,
            n: [
              for (var y = 0; y < s; y++)
                if (v[y * w + c % w] == 1 && v[(y + s + 1) * w + c % w] == 1) y,
            ].length,
          ),
        ...tapa(),
      ];
    case MixRule.aqreStars:
      return [
        for (final r in j.regions) LoopClue('cnt', r.reduce(min), n: dark(r)),
        ...given(),
      ];
    case MixRule.litsStars:
      return given();
    case MixRule.litsGuard:
      const names = {
        'L': [(0, 0), (0, 1), (0, 2), (1, 2)],
        'I': [(0, 0), (0, 1), (0, 2), (0, 3)],
        'T': [(0, 0), (1, 0), (2, 0), (1, 1)],
        'S': [(0, 0), (1, 0), (1, 1), (2, 1)],
      };
      // Разбиение восстановлено судьёй.
      if (!j.solves(v)) return null;
      final secret = tetro(j, v, names);
      return secret == null
          ? null
          : [
              for (final c in light)
                LoopClue(
                  'gua',
                  c,
                  text: switch (([
                    for (final way in const ['u', 'r', 'd', 'l'])
                      if (j.ray(c, way).where((x) => v[x] == 1).firstOrNull
                          case final x?)
                        secret[x]!,
                  ]..sort()).join()) {
                    '' => '-',
                    final t => t,
                  },
                ),
            ];
    case MixRule.cloneWars:
      return [
        for (final r in j.regions)
          LoopClue(
            'grp',
            r.reduce(min),
            text:
                (j
                        .parts(v, (x) => x == 1, among: r)
                        .map((p) => p.length)
                        .toList()
                      ..sort())
                    .join('.'),
          ),
        ...given(),
      ];
    case MixRule.doubleYin:
      final from = any(inner);
      d.base = [LoopClue('giv', from, n: v[from])];
      return [
        for (final c in [...inner]..shuffle(rnd))
          if (c != from) LoopClue('ball', c, n: v[c] > 2 ? v[c] - 2 : v[c]),
      ];
    case MixRule.threeRules:
      return [
        for (final r in j.regions) LoopClue('cnt', r.reduce(min), n: dark(r)),
        ...given(),
      ];
    case MixRule.skyHitori:
      int num(int c) => b.clues[j.clueAt[c]].n;
      return edge((line, at) {
        var top = 0, got = 0;
        for (final c in line) {
          if (v[c] == 2 && num(c) > top) {
            top = num(c);
            got++;
          }
        }
        return got;
      });
    case MixRule.hiddenHitori:
      return given();
    case MixRule.swords:
      return [
        for (var i = 1; i < w; i++) ...[
          LoopClue('out', i, n: dark(j.ray(i, 'd'))),
          LoopClue('out', i * w, n: dark(j.ray(i * w, 'r'))),
        ],
        ...given(),
      ];
    case MixRule.tawamurenga:
      return [for (final c in light) LoopClue('num', c, n: dark(j.near[c]))];
    case MixRule.hexaHungary:
      return [
        for (final c in light)
          if (rnd.nextBool())
            LoopClue('num', c, n: dark(j.near[c]))
          else if (nearest(j, v, c) case final t when t.isNotEmpty)
            LoopClue('way', c, text: t),
      ];
    case MixRule.hexaIslands:
      return [
        for (final c in d.blocked)
          if (most(j, v, c) case final t when t.isNotEmpty)
            LoopClue('way', c, text: t),
        ...given(),
      ];
    case MixRule.binaryStars:
      final stars = [
        for (final c in inner)
          if (v[c] == 1) c,
      ];
      return [
        for (final m in {
          for (final a in stars)
            for (final z in stars)
              if (z > a) (a ~/ w + z ~/ w) * (2 * w - 1) + a % w + z % w,
        })
          LoopClue('mid', m),
        ...given(stars),
      ];
    case MixRule.quadTents:
      return [
        for (final (c, one, _) in seams()) LoopClue('gap', c, n: dark(one)),
        ...given(),
      ];
    case MixRule.hiddenMagnets:
      final hid = permutation(s, (y, x) => v[(y + 1) * w + x + 1] != 3);
      if (hid == null) return null;
      final off = {for (final (y, x) in hid.indexed) (y + 1) * w + x + 1};
      return edge((line, at) {
        final sign = at < w || at % w == 0 ? 1 : 2;
        return line.where((c) => v[c] == sign && !off.contains(c)).length;
      });
    case MixRule.oneWall:
      final from = any(inner);
      d.base = [LoopClue('giv', from, n: v[from])];
      return [
        for (final c in [...inner]..shuffle(rnd))
          if (c != from)
            LoopClue(
              'num',
              c,
              n: [
                for (final way in const ['u', 'r', 'd', 'l']) ...j.ray(c, way),
              ].where((x) => v[x] != v[c]).length,
            ),
      ];
    case MixRule.bars:
      d.base = [
        for (final c in d.blocked)
          LoopClue(
            'num',
            c,
            n: [
              for (final (i, way) in const ['u', 'r', 'd', 'l'].indexed)
                j
                    .ray(c, way)
                    .takeWhile((x) => v[x] == (i.isOdd ? 1 : 2))
                    .length,
            ].fold(0, (a, z) => a + z),
          ),
      ];
      return const [];
    case MixRule.snakesLand:
      return const [];
    case MixRule.traitorShade:
      final line4 = inner.any(
        (c) => ['r', 'd'].any(
          (way) =>
              j.ray(c, way).take(3).where((x) => v[x] == 1).length == 3 &&
              v[c] == 1,
        ),
      );
      final liar = line4 ? 4 : 1 + rnd.nextInt(3);
      final rings = [
        for (final c in light)
          if ((dark(ring(c)), canal(c, 1)) case (final a, final z)
              when liar == 1 || liar == 3 || a == z)
            LoopClue('ring', c, n: liar == 1 ? z : a),
      ];
      if (rings.length < 2) return null;
      final wrong = rnd.nextInt(j.regions.length);
      return [
        ...rings,
        for (final (i, r) in j.regions.indexed)
          LoopClue(
            'cnt',
            r.reduce(min),
            n:
                dark(r) +
                (liar == 2 && (i == wrong || rnd.nextInt(3) == 0)
                    ? (dark(r) > 1 && rnd.nextBool() ? -1 : 1)
                    : 0),
          ),
      ];
    case MixRule.traitorFleet:
      final liar = d.liar;
      final counts = [
        for (final c in light)
          LoopClue(
            'num',
            c,
            n: max(
              0,
              dark(ring(c)) +
                  (liar == 1 && rnd.nextInt(2) == 0
                      ? (rnd.nextBool() ? 1 : -1)
                      : 0),
            ),
          ),
      ];
      return [
        for (var i = 1; i < w; i++)
          for (final (at, way) in [(i, 'd'), (i * w, 'r')])
            LoopClue(
              'out',
              at,
              n: max(
                0,
                dark(j.ray(at, way)) +
                    (liar == 2 && rnd.nextInt(3) == 0
                        ? (rnd.nextBool() ? 1 : -1)
                        : 0),
              ),
            ),
        ...counts.take(s * 2),
      ];
    case MixRule.traitorNumbers:
      final liar = any(const [2, 3, 4, 1]);
      final odd = j.runs().any(
        (r) =>
            [for (var i = 0; i + 3 <= r.length; i++) r.sublist(i, i + 3)]
                .any((t) => {for (final c in t) v[c] % 2}.length == 1),
      );
      if (odd != (liar == 1)) return null;
      return [
        ...edge((line, at) {
          final n = seen(line), two = [v[line[0]], v[line[1]]];
          if (liar == 2) return any(two);
          if (liar == 3) return n;
          return two.contains(n) ? n : -1;
        }),
        for (final c in inner)
          for (final way in const ['r', 'd'])
            if (j.step(c, way) case final x when j.inside[x])
              if (rnd.nextInt(3) == 0)
                v[c] < v[x]
                    ? LoopClue('less', c, text: way)
                    : LoopClue('less', x, text: way == 'r' ? 'l' : 'u')
              else if (rnd.nextInt(2) == 0 &&
                  (liar == 4 || (v[c] + v[x]).isOdd))
                LoopClue('cage', c, text: way),
        ...given(),
      ];
    case MixRule.easy123 || MixRule.easyStars:
      return [
        ...edge((line, at) => v[line.firstWhere((c) => v[c] < 4)]),
        ...given(),
      ];
    case MixRule.easyPool:
      d.base = [
        for (final c in d.blocked)
          LoopClue(
            'pool',
            c,
            text: ([
              for (final way in const ['u', 'r', 'd', 'l'])
                if (j
                        .ray(c, way, through: true)
                        .where((x) => v[x] < 4)
                        .firstOrNull
                    case final x?)
                  v[x],
            ]..sort()).join('.'),
          ),
      ];
      return d.base.any((c) => c.text.isEmpty) ? null : given();
    case MixRule.quadAbc:
      return [
        for (final (c, one, _) in seams())
          LoopClue('gap', c, n: v[one.firstWhere((x) => v[x] < 4)]),
        ...given(),
      ];
    case MixRule.quadTowers || MixRule.sumTowers:
      final sum = rule == MixRule.sumTowers;
      return [
        for (final (c, one, two) in seams())
          if (seen(one, sum: sum) == seen(two, sum: sum))
            LoopClue('gap', c, n: seen(one, sum: sum)),
        ...given(),
      ];
    case MixRule.hiddenTowers || MixRule.hiddenKropki:
      final from = rule == MixRule.hiddenTowers ? 1 : 0, side = w - 2 * from;
      final used = <int>[];
      List<int>? hid;
      for (var t = 0; t < 30 && hid == null; t++) {
        used.clear();
        final p = permutation(side, (y, x) => true)!;
        if ({for (final (y, x) in p.indexed) v[(y + from) * w + x + from]}
                .length ==
            side) {
          hid = p;
        }
      }
      if (hid == null) return null;
      final off = {for (final (y, x) in hid.indexed) (y + from) * w + x + from};
      if (from == 1) {
        return [
          ...edge(
            (line, at) => seen(line, skip: line.firstWhere(off.contains)),
          ),
          ...given(),
        ];
      }
      d.base = kropki(off: off);
      d.number = 1;
      return given();
    case MixRule.niagara:
      final side = d.h;
      d.base = [
        for (var y = 0; y < side; y++)
          LoopClue(
            'fall',
            y * w + side,
            n: seen([
              for (var i = 1; i <= side; i++)
                y * w + side + (v[y * w + side] == 1 ? -i : i),
            ], off: (x) => x == side),
          ),
      ];
      return given(inner.where((c) => c % w != side));
    case MixRule.ringKropki:
      d.base = kropki();
      d.number = 1;
      return given();
    case MixRule.hexKropki:
      return [
        ...kropki(ways: const ['r', 'b', 'c']),
        ...given(),
      ];
    case MixRule.figures:
      return [
        for (var i = 1; i < w; i++)
          for (final (at, way) in [(i, 'd'), (i * w, 'r')])
            if (j.ray(at, way) case final line)
              LoopClue(
                'fig',
                at,
                text: () {
                  final a = line.indexWhere((c) => v[c] == s - 1),
                      z = line.lastIndexWhere((c) => v[c] == s - 1);
                  var set = 0;
                  for (final c in line.sublist(a + 1, z)) {
                    set |= 1 << v[c] - 1;
                  }
                  if (set == 0) return '-';
                  return any(mixOutlines(set).toList())
                      .replaceAll(' ', '_')
                      .replaceAll(':', 'x');
                }(),
              ),
        ...given(),
      ];
    case MixRule.doubleRipple || MixRule.rippleSuguru:
      return given();
    case MixRule.kakuroStars:
      final base = <LoopClue>[];
      for (final c in d.blocked) {
        int sum(String way) {
          final x = j.step(c, way);
          if (x < 0 || !j.inside[x]) return 0;
          return j.ray(c, way).fold(0, (s, x) => s + (v[x] == 10 ? 0 : v[x]));
        }

        final r = sum('r'), down = sum('d');
        if (r + down > 0) base.add(LoopClue('sum', c, n: r, text: '$down'));
      }
      d.base = base;
      return given();
    case MixRule.orbits:
      final out = <LoopClue>[];
      for (final c in [...inner]..shuffle(rnd)) {
        final by = ring(c)..shuffle(rnd);
        for (var k = 2; k <= min(4, by.length); k++) {
          final set = by.take(k).toList();
          if (set.fold(0, (s, x) => s + v[x] - 1) == v[c] - 1) {
            out.add(LoopClue('orb', c, text: (set..sort()).join('-')));
            break;
          }
        }
      }
      return out.length < 2 ? null : [...out, ...given()];
    case MixRule.pairsInRow:
      final rest = 2 * s + 1;
      return [
        for (var i = 1; i < w; i++)
          for (final (at, way) in [(i, 'd'), (i * w, 'r')])
            LoopClue(
              'out',
              at,
              n: j
                  .ray(at, way)
                  .fold(0, (a, c) => a + (v[c] == rest ? 0 : v[c])),
            ),
        ...given(inner.where((c) => v[c] != rest)),
      ];
    case MixRule.candy:
      return [
        for (var i = 1; i < w; i++)
          for (final (at, way) in [(i, 'd'), (i * w, 'r')])
            LoopClue(
              'out',
              at,
              n: {for (final c in j.ray(at, way, through: true)) v[c]}.length,
            ),
        ...given(),
      ];
    case MixRule.snail:
      return given();
    default:
      // Последние четыре режима делает gen_world_last.dart.
      throw UnsupportedError(rule.slug);
  }
}

/// Стороны, где ближайшая тёмная клетка ближе всего.
String nearest(MixJudge j, List<int> v, int c) {
  final at = {
    for (final way in mixHexWays)
      if (j.ray(c, way, through: true).indexWhere((x) => v[x] == 1) case final k
          when k >= 0)
        way: k,
  };
  if (at.isEmpty) return '';
  final best = at.values.reduce(min);
  return [
    for (final e in at.entries)
      if (e.value == best) e.key,
  ].join();
}

String most(MixJudge j, List<int> v, int c) {
  final at = {
    for (final way in mixHexWays)
      if (j.step(c, way) case final x when x >= 0 && j.inside[x])
        way: j.ray(c, way).where((x) => v[x] == 1).length,
  };
  if (at.isEmpty || at.values.reduce(max) == 0) return '';
  final best = at.values.reduce(max);
  return [
    for (final e in at.entries)
      if (e.value == best) e.key,
  ].join();
}

/// Буква тетрамино каждой тёмной клетки.
Map<int, String>? tetro(
  MixJudge j,
  List<int> v,
  Map<String, List<(int, int)>> names,
) {
  final forms = {for (final e in names.entries) mixShape(e.value): e.key};
  final dark = [
    for (final c in j.cells)
      if (v[c] == 1) c,
  ];
  final out = <int, String>{};
  bool go() {
    final c = dark.where((c) => !out.containsKey(c)).firstOrNull;
    if (c == null) return true;
    var sets = <Set<int>>[
      {c},
    ];
    for (var k = 0; k < 3; k++) {
      final seen = <String>{};
      sets = [
        for (final s in sets)
          for (final a in s)
            for (final x in j.near[a])
              if (v[x] == 1 && !s.contains(x) && !out.containsKey(x))
                if (seen.add((([...s, x])..sort()).join())) {...s, x},
      ];
    }
    for (final s in sets) {
      final name = forms[mixShape([for (final c in s) (c % j.w, c ~/ j.w)])];
      if (name == null || s.any((a) => j.near[a].any((x) => out[x] == name))) {
        continue;
      }
      for (final a in s) {
        out[a] = name;
      }
      if (go()) return true;
      for (final a in s) {
        out.remove(a);
      }
    }
    return false;
  }

  return go() ? out : null;
}

String why = '';
LoopBoard? attempt(MixRule rule, int s, int spare) {
  final d = draft(rule, s);
  if (d == null) return null;
  final v = answer(rule, d, s);
  if (v == null) return null;
  if (rule.fill == MixFill.shade && !rule.pieces) {
    final part = v.where((x) => x == 1).length / v.where((x) => x > 0).length;
    if (part < .15 || part > .75) return null;
  }
  final all = clues(rule, d, v, s);
  if (all == null) return null;
  final idle = rule.idle(d.board(answer: v));
  final shown = [for (final x in v) x == idle ? 0 : x];
  LoopBoard make(List<LoopClue> own) => d.board(clues: own, answer: shown);
  final full = MixJudge(rule, make(all));
  if (!full.solves(v)) {
    why =
        'ответ не принят ${full.laws.indexed.where((l) => l.$2.scope.every((x) => x < full.n) && !l.$2.holds(v)).map((l) => '${l.$1}:${l.$2.scope.take(9)}').take(4)}';
    return null;
  }
  final steps = switch (rule) {
    MixRule.doubleYin => 1500,
    MixRule.pairsInRow => 300,
    _ => s > 5 ? 160 : 260,
  };
  bool one(List<LoopClue> own) {
    final got = MixSolver(MixJudge(rule, make(own)), steps: steps).run(2);
    return got != null && got.length == 1 && got.first.join('.') == v.join('.');
  }

  // Данные клетки снимаются первыми: они скучнее настоящих подсказок.
  final plain = all.where((c) => c.kind == 'giv').toList();
  final real = all.where((c) => c.kind != 'giv').toList()..shuffle(rnd);
  var kept = [...real, ...plain];
  if (!one(kept)) {
    why = 'не один ответ';
    return null;
  }
  if (plain.length > 6) {
    // Сначала пробуется малая доля данных.
    for (final k in [0, 2, plain.length ~/ 4, plain.length ~/ 2]) {
      if (one([...real, ...plain.take(k)])) {
        kept = [...real, ...plain.take(k)];
        break;
      }
    }
  }
  for (final c in [
    ...kept.where((c) => c.kind == 'giv'),
    ...kept.where((c) => c.kind != 'giv'),
  ].toList()) {
    final less = [...kept]..remove(c);
    if (one(less)) kept = less;
  }
  if (rule == MixRule.dottedChain) {
    for (var i = 0; i < d.base.length; i++) {
      final was = d.base[i];
      d.base = [...d.base]..[i] = LoopClue('num', was.at);
      if (!one(kept)) d.base = [...d.base]..[i] = was;
    }
  }
  final off = all.where((c) => !kept.contains(c) && c.kind != 'giv').toList();
  kept.addAll(off.take(spare));
  return make(kept);
}

void main(List<String> args) {
  final rule = MixRule.values.firstWhere((r) => r.slug == args.first);
  final limit = Duration(seconds: args.length > 1 ? int.parse(args[1]) : 50);
  final sizes = switch (rule) {
    MixRule.tapaPair => [4, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5],
    MixRule.codedPair => [4, 4, 4, 4, 5, 5, 5, 5, 5, 5, 5],
    MixRule.hiddenMagnets => [4, 4, 4, 4, 6, 6, 6, 6, 6, 6, 6],
    MixRule.quadTents ||
    MixRule.quadAbc ||
    MixRule.quadTowers ||
    MixRule.sumTowers => [3, 3, 3, 4, 4, 4, 4, 4, 4, 4, 4],
    MixRule.niagara => [3, 3, 4, 4, 4, 4, 4, 4, 4, 4, 4],
    MixRule.pairsInRow => [8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8],
    MixRule.hexaIslands => [5, 5, 6, 6, 6, 7, 7, 7, 7, 7, 7],
    MixRule.hexaHungary => [4, 5, 5, 5, 5, 7, 7, 7, 7, 7, 7],
    MixRule.hexKropki => [4, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5],
    MixRule.aqreStars || MixRule.easyStars => [4, 5, 5, 5, 5, 5, 6, 6, 6, 6, 6],
    MixRule.litsStars => [5, 5, 5, 6, 6, 6, 6, 6, 6, 6, 6],
    MixRule.binaryStars => [5, 5, 6, 6, 6, 7, 7, 7, 8, 8, 8],
    MixRule.hiddenTapa ||
    MixRule.hiddenHitori ||
    MixRule.hiddenTowers ||
    MixRule.hiddenKropki => [4, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5],
    MixRule.doubleYin => [4, 4, 4, 4, 5, 5, 5, 5, 5, 5, 5],
    MixRule.threeRules ||
    MixRule.snakesLand => [4, 4, 5, 5, 5, 5, 5, 6, 6, 6, 6],
    MixRule.figures => [4, 4, 4, 5, 5, 5, 5, 5, 6, 6, 6],
    MixRule.traitorNumbers => [4, 4, 4, 4, 4, 5, 5, 5, 5, 5, 5],
    MixRule.kakuroStars => [4, 4, 5, 5, 5, 5, 5, 6, 6, 6, 6],
    MixRule.snail => [4, 5, 5, 5, 5, 6, 6, 6, 6, 6, 6],
    _ => [4, 4, 5, 5, 5, 5, 6, 6, 6, 6, 6],
  };
  rnd = Random(312 + (args.length > 2 ? int.parse(args[2]) : 0));
  final out = <String>{};
  final clock = Stopwatch()..start();
  for (final (i, size) in sizes.indexed) {
    LoopBoard? best;
    var tries = 0, got = 0;
    final until = limit * ((i + 1) / sizes.length);
    int weight(LoopBoard b) =>
        b.clues.where((c) => c.kind == 'giv').length * 3 + b.clues.length;
    while (clock.elapsed < until && got < 12) {
      tries++;
      final b = attempt(
        rule,
        size,
        i < 2
            ? 3
            : i < 4
            ? 1
            : 0,
      );
      if (b == null || out.contains(b.encode()) || rule.steps(b).length < 4) {
        continue;
      }
      if (!rule.isSolved(b, rule.answer(b)) ||
          rule.isSolved(b, rule.start(b))) {
        stderr.writeln(
          'СБОЙ ${rule.isSolved(b, rule.answer(b))} ${b.encode()}',
        );
        continue;
      }
      got++;
      if (best == null || weight(b) < weight(best)) best = b;
    }
    if (best != null) out.add(best.encode());
    stderr.writeln('$rule $size: попыток $tries, вышло $got $why');
  }
  File(args.length > 3 ? args[3] : 'tools/world_loops/${rule.slug}.txt')
      .writeAsStringSync('${out.join('\n')}\n');
  print('${rule.slug}: ${out.length}');
}
