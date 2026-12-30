// Доски логики на клетках: dart run tools/gen_world_logic.dart <режим> [сколько]
// Поле и подсказки строятся от случайного верного ответа, лишние подсказки
// снимаются, пока полный перебор находит ровно один ответ.
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/world_loops/logic.dart';
import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/regions.dart';

late Random rnd;

/// Перебор с проверкой каждого значения: до [limit] ответов.
/// [steps] — сколько разветвлений разрешено; null в ответе — не уложились.
class Solver {
  Solver(this.rule, this.b, {this.draft = false, this.steps = 4000})
    : judge = LogicJudge(rule, b);
  final LogicRule rule;
  final LoopBoard b;
  final bool draft;
  final LogicJudge judge;
  int steps;

  List<int> values(int c) => switch (rule.fill) {
    LogicFill.digits => [
      for (
        var k = 1;
        k <= rule.most(b, c) + (rule.blocks || rule == LogicRule.sukoro ? 1 : 0);
        k++
      )
        k,
    ],
    _ => const [1, 2],
  };

  bool _set(List<int> v, int c, int x) {
    for (final z in rule.together(b, c)) {
      v[z] = x;
    }
    return judge.ok(v, draft: draft);
  }

  void _clear(List<int> v, int c) {
    for (final z in rule.together(b, c)) {
      v[z] = 0;
    }
  }

  List<List<int>>? run(int limit, {bool shuffle = false, double dark = .5}) {
    final found = <List<int>>[];
    final v = judge.seed();
    if (!judge.ok(v, draft: draft)) return found;
    var open = steps;
    bool go(List<int> v) {
      // Клетка, где возможно одно значение, решается без догадки.
      int? pick;
      late List<int> choice;
      for (var again = true; again;) {
        again = false;
        pick = null;
        for (var c = 0; c < v.length; c++) {
          if (v[c] != 0 || !judge.inside[c]) continue;
          final can = <int>[];
          for (final x in values(c)) {
            if (_set(v, c, x)) can.add(x);
          }
          _clear(v, c);
          if (can.isEmpty) return true;
          if (can.length == 1) {
            _set(v, c, can.single);
            again = true;
          } else if (pick == null ||
              can.length < choice.length ||
              shuffle && can.length == choice.length && rnd.nextInt(4) == 0) {
            pick = c;
            choice = can;
          }
        }
      }
      if (pick == null) {
        found.add([...v]);
        return found.length < limit;
      }
      if (--open < 0) return false;
      if (shuffle) {
        choice.shuffle(rnd);
        if (rule.fill != LogicFill.digits) {
          choice.sort((a, z) => a - z);
          if (rnd.nextDouble() > dark) choice = choice.reversed.toList();
        }
      }
      for (final x in choice) {
        final next = [...v];
        if (_set(next, pick, x) && !go(next)) return false;
      }
      return true;
    }

    go(v);
    return open < 0 ? null : found;
  }
}

String letters(List<int> owner) =>
    owner.map((x) => String.fromCharCode(65 + x)).join();

/// Случайные связные области с размерами от [least] до [most].
String? partition(LoopGrid g, int least, int most) {
  final owner = List.filled(g.size, -1);
  var id = 0;
  while (owner.contains(-1)) {
    final free = [for (var c = 0; c < g.size; c++) if (owner[c] < 0) c];
    int room(int c) => g.neighbours(c).where((x) => owner[x] < 0).length;
    free.shuffle(rnd);
    free.sort((a, z) => room(a) - room(z));
    final r = [free.first];
    owner[free.first] = id;
    final want = least + rnd.nextInt(most - least + 1);
    while (r.length < want) {
      final grow = [
        for (final c in r)
          for (final x in g.neighbours(c))
            if (owner[x] < 0) x,
      ];
      if (grow.isEmpty) break;
      final x = grow[rnd.nextInt(grow.length)];
      owner[x] = id;
      r.add(x);
    }
    if (r.length < least) return null;
    id++;
  }
  return id > 26 ? null : letters(owner);
}

const ways = ['u', 'r', 'd', 'l'];

/// Все подсказки, верные для ответа.
List<LoopClue> clues(LogicRule rule, LoopBoard b, List<int> v) {
  final g = b.grid;
  final j = LogicJudge(rule, b)..v = v;
  final all = <LoopClue>[];
  List<List<int>> dark() => regionsOf(g, (c) => v[c] == 1);
  switch (rule) {
    case LogicRule.yinYang || LogicRule.noFour:
    case LogicRule.ripple || LogicRule.suguru:
      for (var c = 0; c < g.size; c++) {
        all.add(LoopClue('giv', c, n: v[c]));
      }
    case LogicRule.neighbours:
      for (final r in j.regions) {
        all.add(LoopClue('giv', r[r.length ~/ 2], n: v[r.first]));
      }
    case LogicRule.sukoro:
      for (var c = 0; c < g.size; c++) {
        if (v[c] != 5) all.add(LoopClue('giv', c, n: v[c]));
      }
    case LogicRule.nemo:
      for (var c = 0; c < g.size; c++) {
        if (v[c] == rule.black(b)) continue;
        for (final (i, (dx, dy)) in const [
          (0, -1), (1, 0), (0, 1), (-1, 0), //
        ].indexed) {
          for (var k = 1; ; k++) {
            final x = c % g.w + dx * k, y = c ~/ g.w + dy * k;
            if (x < 0 || y < 0 || x >= g.w || y >= g.h) break;
            if (v[y * g.w + x] != rule.black(b)) continue;
            if (k == v[c]) all.add(LoopClue('arr', c, text: ways[i]));
            break;
          }
        }
      }
      // У клетки одна стрелка.
      all.shuffle(rnd);
      final seen = <int>{};
      all.retainWhere((c) => seen.add(c.at));
    case LogicRule.tapa:
      for (var c = 0; c < g.size; c++) {
        if (v[c] == 1) continue;
        final ring = [for (final x in j.around[c]) x < 0 ? 2 : v[x]];
        final runs = ringRuns(ring)..sort();
        all.add(LoopClue('tapa', c, text: runs.isEmpty ? '0' : runs.join('.')));
      }
    case LogicRule.heyawake || LogicRule.islandNations || LogicRule.litsSize:
      for (final r in j.regions) {
        all.add(LoopClue('cnt', r.first, n: r.where((c) => v[c] == 1).length));
      }
    case LogicRule.kurotto:
      for (var c = 0; c < g.size; c++) {
        if (v[c] == 1) continue;
        final near = g.neighbours(c);
        final sum = dark()
            .where((p) => near.any(p.contains))
            .fold(0, (s, p) => s + p.length);
        all.add(LoopClue('round', c, n: sum));
      }
    case LogicRule.physarum:
      for (final p in dark()) {
        for (final c in p) {
          final ring = j.around[c].where((x) => x >= 0 && v[x] == 1).length;
          all.add(LoopClue('num', c, n: p.length + ring));
        }
      }
    case LogicRule.cave:
      for (var c = 0; c < g.size; c++) {
        if (v[c] == 1) continue;
        var seen = 1;
        for (final side in const [loopUp, loopRight, loopDown, loopLeft]) {
          for (final x in g.ray(c, side)) {
            if (v[x] == 1) break;
            seen++;
          }
        }
        all.add(LoopClue('num', c, n: seen));
      }
    case LogicRule.coral || LogicRule.streams:
      for (final (i, line) in [...j.columns, ...j.rows].indexed) {
        final at = i < j.columns.length ? i + 1 : (i - j.columns.length + 1) * g.w;
        final runs = lineRuns([for (final c in line) v[c]]);
        if (rule == LogicRule.coral) runs.sort();
        all.add(LoopClue('lin', at, text: runs.isEmpty ? '0' : runs.join('.')));
      }
    case LogicRule.doppelblock:
      for (final (i, line) in [...j.columns, ...j.rows].indexed) {
        final at = i < j.columns.length ? i + 1 : (i - j.columns.length + 1) * g.w;
        final row = [for (final c in line) v[c]], d = rule.black(b);
        final sum = row
            .sublist(row.indexOf(d) + 1, row.lastIndexOf(d))
            .fold(0, (s, x) => s + x);
        all.add(LoopClue('lin', at, text: '$sum'));
      }
    case LogicRule.creek:
      for (var y = 0; y <= g.h; y++) {
        for (var x = 0; x <= g.w; x++) {
          var n = 0;
          for (final (dx, dy) in const [(-1, -1), (0, -1), (-1, 0), (0, 0)]) {
            final a = x + dx, z = y + dy;
            if (a < 0 || z < 0 || a >= g.w || z >= g.h) continue;
            if (v[z * g.w + a] == 1) n++;
          }
          all.add(LoopClue('cor', y * (g.w + 1) + x, n: n));
        }
      }
    case LogicRule.futari || LogicRule.stars:
    case LogicRule.islands || LogicRule.oasis || LogicRule.lakes:
      break;
  }
  return all;
}

List<List<int>> regionsOf(LoopGrid g, bool Function(int) take) {
  final seen = <int>{};
  final out = <List<int>>[];
  for (var c = 0; c < g.size; c++) {
    if (!take(c) || !seen.add(c)) continue;
    final r = [c];
    for (var i = 0; i < r.length; i++) {
      for (final x in g.neighbours(r[i])) {
        if (take(x) && seen.add(x)) r.add(x);
      }
    }
    out.add(r);
  }
  return out;
}

LoopBoard board(
  int w,
  int h, {
  String regions = '',
  Set<int> blocked = const {},
  List<LoopClue> clues = const [],
  List<int>? answer,
}) => LoopBoard(
  w: w,
  h: h,
  regions: regions,
  blocked: blocked,
  clues: clues,
  words: [if (answer != null) answer.join('.')],
);

/// Одна попытка: null — не вышло, пробуем другое зерно.
LoopBoard? attempt(LogicRule rule, int size, int spare) {
  final head = rule.header ? 1 : 0;
  final w = size + head;
  final g = LoopGrid(w, w);
  final blocked = {
    if (head == 1)
      for (var i = 0; i < w; i++) ...[i, i * w],
  };
  String regions = '';
  final area = switch (rule) {
    LogicRule.heyawake => (2, 6),
    LogicRule.islandNations => (3, 6),
    LogicRule.litsSize => (4, 6),
    LogicRule.ripple => (1, 5),
    LogicRule.suguru => (2, 5),
    LogicRule.neighbours => (1, 4),
    _ => null,
  };
  if (area != null) {
    final made = partition(g, area.$1, area.$2);
    if (made == null) return null;
    regions = made;
  }
  if (rule == LogicRule.stars) {
    final made = starRegions(g);
    if (made == null) return null;
    return board(w, w, regions: made.$1, answer: made.$2);
  }
  List<int> v;
  if (rule == LogicRule.lakes) {
    final made = partition(g, 2, 5);
    if (made == null) return null;
    v = List.filled(g.size, 2);
    for (var c = 0; c < g.size; c++) {
      for (final x in g.neighbours(c)) {
        if (v[x] == 2 && made[x] != made[c] && v[c] == 2) {
          v[rnd.nextBool() ? c : x] = 1;
        }
      }
    }
  } else if (rule == LogicRule.kurotto) {
    final p = .35 + rnd.nextDouble() * .15;
    v = [for (var c = 0; c < g.size; c++) rnd.nextDouble() < p ? 1 : 2];
  } else {
    final plain = board(w, w, regions: regions, blocked: blocked);
    final got = Solver(rule, plain, draft: true, steps: 60).run(
      1,
      shuffle: true,
      dark: switch (rule) {
        LogicRule.physarum || LogicRule.creek => .4,
        LogicRule.islands => .75,
        LogicRule.cave => .55,
        _ => .6,
      },
    );
    // Черновику хватает одного ответа, даже если шаги кончились на нём.
    if (got == null || got.isEmpty) return null;
    v = got.first;
  }
  if (rule == LogicRule.sukoro && v.where((x) => x != 5).length < size * size * .55)
    return null;
  LoopBoard make(List<LoopClue> own) => board(
    w,
    w,
    regions: regions,
    blocked: blocked,
    clues: own,
    answer: [
      for (var c = 0; c < g.size; c++)
        blocked.contains(c)
            ? 0
            : rule.fill == LogicFill.shade
            ? (v[c] == 1 ? 1 : 0)
            : rule == LogicRule.sukoro && v[c] == 5
            ? 0
            : v[c],
    ],
  );
  bool one(List<LoopClue> own) =>
      Solver(rule, make(own), steps: size > 6 ? 500 : 300).run(2)?.length == 1;

  if (rule.fill == LogicFill.shade) {
    final dark = v.where((x) => x == 1).length / (size * size);
    if (dark < .18 || dark > .72) {
      if (rule != LogicRule.stars) return null;
    }
  }
  var own = <LoopClue>[];
  switch (rule) {
    case LogicRule.stars:
      return null; // Собрана раньше, вместе с областями.
    case LogicRule.futari:
      own = futariNumbers(g, v, size);
      return own.isNotEmpty && one(own) ? make(own) : null;
    case LogicRule.lakes:
      for (final p in regionsOf(g, (c) => v[c] == 2)) {
        own.add(LoopClue('num', p[rnd.nextInt(p.length)], n: p.length));
      }
      return one(own) ? make(own) : null;
    case LogicRule.islands:
      // Числа режут остров на участки; каждое видит только свои.
      final dark = [for (var c = 0; c < g.size; c++) if (v[c] == 1) c]
        ..shuffle(rnd);
      final at = dark.take(size + rnd.nextInt(size)).toSet();
      own = [
        for (final c in at) LoopClue('num', c, n: 1),
      ];
      final j = LogicJudge(rule, board(w, w, clues: own))..v = v;
      own = [
        for (final c in at)
          LoopClue(
            'num',
            c,
            n: floodCount(g, c, (x) => v[x] == 1 && j.clueAt[x] < 0),
          ),
      ];
      return one(own) ? make(own) : null;
    case LogicRule.oasis:
      final light = [for (var c = 0; c < g.size; c++) if (v[c] == 2) c]
        ..shuffle(rnd);
      final at = light.take(size + rnd.nextInt(3)).toSet();
      own = [
        for (final c in at)
          LoopClue('round', c, n: circles(g, c, v, at)),
      ];
      if (!one(own)) return null;
    default:
      own = clues(rule, make(const []), v);
      if (rule == LogicRule.nemo) {
        // Стрелок мало — часть чисел остаётся данными.
        final arrows = own.map((c) => c.at).toSet();
        own += [
          for (var c = 0; c < g.size; c++)
            if (!arrows.contains(c) && v[c] != rule.black(make(const [])))
              LoopClue('giv', c, n: v[c]),
        ];
      }
      if (!one(own)) return null;
  }
  own.shuffle(rnd);
  if (rule == LogicRule.nemo)
    own.sort((a, z) => a.kind.compareTo(z.kind) * -1); // Сначала данные числа.
  final kept = [...own];
  for (final c in own) {
    if (rule == LogicRule.oasis) {
      // Круг остаётся кругом, снимается только число.
      final i = kept.indexOf(c);
      kept[i] = LoopClue('round', c.at);
      if (!one(kept)) kept[i] = c;
      continue;
    }
    kept.remove(c);
    if (!one(kept)) kept.add(c);
  }
  final off = own.where((c) => !kept.contains(c)).toList();
  if (rule != LogicRule.oasis) kept.addAll(off.take(spare));
  if (rule == LogicRule.streams) {
    // Часть длин прячется под «?», если ответ остаётся один.
    for (var i = 0; i < kept.length; i++) {
      final part = kept[i].text.split('.');
      if (part.first == '0' || rnd.nextBool()) continue;
      part[rnd.nextInt(part.length)] = '?';
      final was = kept[i];
      kept[i] = LoopClue('lin', was.at, text: part.join('.'));
      if (!one(kept)) kept[i] = was;
    }
  }
  kept.sort((a, z) => a.at - z.at);
  return make(kept);
}

int floodCount(LoopGrid g, int at, bool Function(int) take) {
  final seen = {at};
  final q = [at];
  while (q.isNotEmpty) {
    for (final x in g.neighbours(q.removeLast())) {
      if (take(x) && seen.add(x)) q.add(x);
    }
  }
  return seen.length - 1;
}

int circles(LoopGrid g, int at, List<int> v, Set<int> rings) {
  final seen = {at}, met = <int>{};
  final q = [at];
  while (q.isNotEmpty) {
    for (final x in g.neighbours(q.removeLast())) {
      if (v[x] != 2 || !seen.add(x)) continue;
      rings.contains(x) ? met.add(x) : q.add(x);
    }
  }
  return met.length;
}

/// Числа для «Футари»: среди светлых в ряду не больше двух одинаковых,
/// под каждой закраской — третье.
List<LoopClue> futariNumbers(LoopGrid g, List<int> v, int size) {
  final num = List.filled(g.size, 0);
  final top = max(3, (size + 1) ~/ 2);
  List<int> line(int c) => [
    for (var i = 0; i < size; i++) ...[c ~/ g.w * g.w + i, i * g.w + c % g.w],
  ];
  int same(int c, int n, bool row) => [
    for (var i = 0; i < size; i++)
      row ? c ~/ g.w * g.w + i : i * g.w + c % g.w,
  ].where((x) => x != c && v[x] == 2 && num[x] == n).length;
  bool light(int c) {
    while (c < g.size && v[c] == 1) {
      c++;
    }
    if (c >= g.size) return true;
    for (final n in [for (var k = 1; k <= top; k++) k]..shuffle(rnd)) {
      if (same(c, n, true) > 1 || same(c, n, false) > 1) continue;
      num[c] = n;
      if (light(c + 1)) return true;
      num[c] = 0;
    }
    return false;
  }

  if (!light(0)) return const [];
  for (var c = 0; c < g.size; c++) {
    if (v[c] != 1) continue;
    final full = [
      for (var k = 1; k <= top; k++)
        if (same(c, k, true) == 2 || same(c, k, false) == 2) k,
    ];
    if (full.isEmpty) return const [];
    num[c] = full[rnd.nextInt(full.length)];
  }
  if (line(0).isEmpty) return const [];
  return [for (var c = 0; c < g.size; c++) LoopClue('num', c, n: num[c])];
}

/// Области под две звезды: звёзды ставятся первыми, поле делится между парами.
(String, List<int>)? starRegions(LoopGrid g) {
  final n = g.w;
  final row = List.filled(n, 0), col = List.filled(n, 0);
  final stars = <int>[];
  bool go(int y) {
    if (y == n) return true;
    final pairs = [
      for (var a = 0; a < n; a++)
        for (var z = a + 2; z < n; z++) (a, z),
    ]..shuffle(rnd);
    for (final (a, z) in pairs) {
      if (col[a] > 1 || col[z] > 1) continue;
      if (stars.any(
        (s) => s ~/ n == y - 1 && ((s % n - a).abs() < 2 || (s % n - z).abs() < 2),
      ))
        continue;
      col[a]++;
      col[z]++;
      stars.addAll([y * n + a, y * n + z]);
      if (go(y + 1)) return true;
      stars.removeRange(stars.length - 2, stars.length);
      col[a]--;
      col[z]--;
    }
    return false;
  }

  if (!go(0) || row.isEmpty) return null;
  final owner = List.filled(g.size, -1);
  final left = [...stars]..shuffle(rnd);
  var id = 0;
  // Пара звёзд соединяется коротким свободным путём.
  while (left.isNotEmpty) {
    final a = left.removeLast();
    final from = {a: -1};
    final q = [a];
    int? hit;
    for (var i = 0; i < q.length && hit == null; i++) {
      for (final x in g.neighbours(q[i])..toList().shuffle(rnd)) {
        if (owner[x] >= 0 || from.containsKey(x)) continue;
        from[x] = q[i];
        if (left.contains(x)) {
          hit = x;
          break;
        }
        if (!stars.contains(x)) q.add(x);
      }
    }
    if (hit == null) return null;
    left.remove(hit);
    for (var c = hit; c >= 0; c = from[c]!) {
      owner[c] = id;
    }
    id++;
  }
  while (owner.contains(-1)) {
    final grow = [
      for (var c = 0; c < g.size; c++)
        if (owner[c] < 0)
          for (final x in g.neighbours(c))
            if (owner[x] >= 0) (c, owner[x]),
    ];
    final (c, o) = grow[rnd.nextInt(grow.length)];
    owner[c] = o;
  }
  // Пока есть второй ответ, одна его звезда уходит в соседнюю область.
  for (var k = 0; k < 400; k++) {
    final other = otherStars(g, owner, stars.toSet());
    if (other == null) {
      return (letters(owner), [
        for (var c = 0; c < g.size; c++) stars.contains(c) ? 1 : 0,
      ]);
    }
    final moves = [
      for (final c in other)
        if (!stars.contains(c))
          for (final x in g.neighbours(c))
            if (owner[x] != owner[c]) (c, owner[x]),
    ]..shuffle(rnd);
    var moved = false;
    for (final (c, o) in moves) {
      final was = owner[c];
      owner[c] = o;
      if (regionsOf(g, (x) => owner[x] == was).length == 1) {
        moved = true;
        break;
      }
      owner[c] = was;
    }
    if (!moved) return null;
  }
  return null;
}

/// Расстановка, верная для областей и отличная от [mine]; null — её нет.
List<int>? otherStars(LoopGrid g, List<int> owner, Set<int> mine) {
  final n = g.w;
  final col = List.filled(n, 0), area = List.filled(n, 0);
  final put = <int>[];
  final last = List.filled(n, 0);
  for (var c = 0; c < g.size; c++) {
    if (c ~/ n > last[owner[c]]) last[owner[c]] = c ~/ n;
  }
  List<int>? found;
  void go(int y) {
    if (found != null) return;
    if (y == n) {
      if (!put.every(mine.contains)) found = [...put];
      return;
    }
    for (var o = 0; o < n; o++) {
      if (last[o] < y && area[o] != 2) return;
    }
    bool free(int x) {
      if (col[x] > 1 || area[owner[y * n + x]] > 1) return false;
      return !put.any((s) => s ~/ n == y - 1 && (s % n - x).abs() < 2);
    }

    void set(int x, int by) {
      col[x] += by;
      area[owner[y * n + x]] += by;
    }

    for (var a = 0; a < n; a++) {
      if (!free(a)) continue;
      set(a, 1);
      for (var z = a + 2; z < n; z++) {
        if (!free(z)) continue;
        set(z, 1);
        put.addAll([y * n + a, y * n + z]);
        go(y + 1);
        put.length -= 2;
        set(z, -1);
      }
      set(a, -1);
    }
  }

  go(0);
  return found;
}

// ---- Области: «Ректо» и «Араф» -------------------------------------------

/// Все разбиения, где каждая область годится; до двух.
int tilings(RegionRule rule, LoopBoard b, int limit) {
  final g = b.grid;
  final owner = List.filled(g.size, false);
  final clueAt = {for (final c in b.clues) c.at: c.n};
  final top = clueAt.values.reduce(max);
  final need = rule == RegionRule.recto ? 1 : 2;
  var found = 0, work = 0;
  bool go() {
    if (++work > 200000) {
      found = 99;
      return false;
    }
    final first = owner.indexOf(false);
    if (first < 0) return ++found < limit;
    bool place(List<int> r) {
      if (!rule.regionOk(b, r)) return true;
      for (final c in r) {
        owner[c] = true;
      }
      final more = go();
      for (final c in r) {
        owner[c] = false;
      }
      return more;
    }

    if (rule == RegionRule.recto) {
      final x = first % g.w, y = first ~/ g.w;
      for (var h = 1; y + h <= g.h; h++) {
        for (var w = 1; x + w <= g.w; w++) {
          final r = [
            for (var j = 0; j < h; j++)
              for (var i = 0; i < w; i++) first + j * g.w + i,
          ];
          if (r.any((c) => owner[c])) break;
          if (!place(r)) return false;
        }
      }
      return true;
    }
    // Каждая связная область с клеткой first перечисляется один раз.
    bool grow(List<int> r, List<int> next, Set<int> seen) {
      final own = r.where(clueAt.containsKey).length;
      if (own > need || r.length >= top) return true;
      if (own == need && !place([...r]..sort())) return false;
      final rest = [...next];
      while (rest.isNotEmpty) {
        final c = rest.removeLast();
        final fresh = [
          for (final x in g.neighbours(c))
            if (!owner[x] && !seen.contains(x)) x,
        ];
        if (!grow([...r, c], [...rest, ...fresh], {...seen, ...fresh}))
          return false;
      }
      return true;
    }

    final fresh = g.neighbours(first).where((x) => !owner[x]).toList();
    return grow([first], fresh, {first, ...fresh});
  }

  go();
  return found;
}

LoopBoard? regionAttempt(RegionRule rule, int size) {
  final g = LoopGrid(size, size);
  final parts = <List<int>>[];
  if (rule == RegionRule.recto) {
    final used = List.filled(g.size, false);
    while (used.contains(false)) {
      final first = used.indexOf(false);
      final fits = <List<int>>[];
      for (var h = 1; first ~/ size + h <= size && h <= 4; h++) {
        for (var w = 1; first % size + w <= size && w <= 4; w++) {
          final r = [
            for (var j = 0; j < h; j++)
              for (var i = 0; i < w; i++) first + j * size + i,
          ];
          if (r.any((c) => used[c])) break;
          if (r.length > 1 && r.length < 10) fits.add(r);
        }
      }
      if (fits.isEmpty) return null;
      final r = fits[rnd.nextInt(fits.length)];
      for (final c in r) {
        used[c] = true;
      }
      parts.add(r);
    }
  } else {
    final made = partition(g, 3, size + 1);
    if (made == null) return null;
    final by = <String, List<int>>{};
    for (var c = 0; c < g.size; c++) {
      (by[made[c]] ??= []).add(c);
    }
    parts.addAll(by.values);
  }
  if (parts.length < 3) return null;
  final own = <LoopClue>[];
  for (final r in parts) {
    final at = [...r]..shuffle(rnd);
    if (rule == RegionRule.recto) {
      final w = r.map((c) => c % size).toSet().length;
      own.add(LoopClue('num', at.first, n: w + r.length ~/ w));
    } else {
      final low = max(1, r.length - 1 - rnd.nextInt(2));
      own
        ..add(LoopClue('num', at[0], n: low))
        ..add(LoopClue('num', at[1], n: r.length + 1));
    }
  }
  final joins = parts.fold(0, (j, r) => j | joinsOf(g, r));
  final b = LoopBoard(w: size, h: size, clues: own, solution: joins);
  return tilings(rule, b, 2) == 1 ? b : null;
}

void main(List<String> args) {
  final slug = args.first;
  final limit = Duration(seconds: args.length > 1 ? int.parse(args[1]) : 50);
  final sizes = switch (slug) {
    'two-stars' => [8, 9, 9, 9, 9, 9, 10, 10, 10, 10],
    'cross-the-streams' || 'coral' => [4, 4, 5, 5, 5, 5, 6, 6, 6, 6, 6],
    'doppelblock' || 'nemo' => [4, 4, 5, 5, 5, 5, 5, 6, 6, 6, 6],
    'heyawake' || 'tapa' => [4, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7],
    'lakes' => [4, 5, 5, 5, 5, 5, 6, 6, 6],
    'lits-size' || 'araf' => [4, 4, 4, 5, 5, 5, 5, 5],
    _ => [4, 5, 5, 5, 5, 6, 6, 6, 6, 6, 6],
  };
  rnd = Random(312 + (args.length > 2 ? int.parse(args[2]) : 0));
  final logic = LogicRule.values.where((r) => r.slug == slug).firstOrNull;
  final region = RegionRule.values.where((r) => r.slug == slug).firstOrNull;
  final out = <String>{};
  final clock = Stopwatch()..start();
  for (final (i, size) in sizes.indexed) {
    LoopBoard? best;
    var tries = 0;
    final until = limit * ((i + 1) / sizes.length);
    var got = 0;
    // Из нескольких удачных берётся доска, где данных меньше всего.
    while (clock.elapsed < until && got < 12) {
      tries++;
      final b = region != null
          ? regionAttempt(region, size)
          : attempt(logic!, size, i < 2 ? 4 : i < 4 ? 2 : 0);
      if (b == null || out.contains(b.encode())) continue;
      if (logic != null && logic.steps(b).length < 5) continue;
      got++;
      if (best == null || b.clues.length < best.clues.length) best = b;
    }
    if (best != null) out.add(best.encode());
    stderr.writeln('$slug $size: попыток $tries, вышло $got');
  }
  File(args.length > 3 ? args[3] : 'tools/world_loops/$slug.txt').writeAsStringSync('${out.join('\n')}\n');
  print('$slug: ${out.length}');
}
