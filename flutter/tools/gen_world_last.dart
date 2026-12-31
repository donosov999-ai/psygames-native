// Последние четыре режима: dart run tools/gen_world_last.dart <режим> [сек] [файл]
// «Звёздное судоку», числовой кроссворд, пары крест-накрест и рисунки по
// порядку. Единственность доказывает общий решатель гибридов.
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/world_loops/mix.dart';
import 'package:psygames_flutter/games/world_loops/model.dart';

final rnd = Random(345);
T any<T>(List<T> x) => x[rnd.nextInt(x.length)];

List<List<int>>? answers(MixRule rule, LoopBoard b, int limit, int steps) =>
    MixSolver(MixJudge(rule, b), steps: steps).run(limit);

LoopBoard star(int level) {
  final g = LoopGrid(13, 8), map = starRegions(g);
  final out = {
    for (var c = 0; c < g.size; c++)
      if (map[c] == '.') c,
  };
  // Середина — шесть клеток вокруг центра; прочее лежит вне звезды.
  final middle = {
    for (final c in out)
      if ((c % 13 - 6).abs() < 2 && (c ~/ 13 == 3 || c ~/ 13 == 4)) c,
  };
  LoopBoard board(Map<int, int> givens, List<int> v) => LoopBoard(
    w: 13,
    h: 8,
    regions: map,
    shaded: out.difference(middle),
    blocked: out,
    clues: [for (final e in givens.entries) LoopClue('giv', e.key, n: e.value)],
    words: [v.join('.')],
  );
  const rule = MixRule.starSudoku;
  while (true) {
    final empty = board({}, List.filled(g.size, 0));
    final got = MixSolver(
      MixJudge(rule, empty),
      steps: 400,
      pick: rnd.nextInt,
    ).run(1);
    if (got == null || got.isEmpty) continue;
    final v = got.first;
    final keep = {
      for (var c = 0; c < g.size; c++)
        if (v[c] > 0) c: v[c],
    };
    final want = 38 - level * 2;
    for (final c in keep.keys.toList()..shuffle(rnd)) {
      if (keep.length <= want) break;
      final n = keep.remove(c)!;
      if (answers(rule, board(keep, v), 2, 60)?.length != 1) keep[c] = n;
    }
    if (keep.length > want + 2) continue;
    return board(
      Map.fromEntries(keep.entries.toList()..sort((a, z) => a.key - z.key)),
      v,
    );
  }
}

LoopBoard criss(int level) {
  // Поле 7×7 вместе со списком и клавишами мельче 32 точек на узком экране.
  final s = level < 3 ? 5 : 6;
  final want = const [4, 5, 6, 7, 7, 8, 8, 9, 9, 10, 10][level];
  const rule = MixRule.crissCross;
  final g = LoopGrid(s, s);
  while (true) {
    final on = <int>{};
    List<int> cells(int c, bool across, int len) => [
      for (var i = 0; i < len; i++) c + i * (across ? 1 : s),
    ];
    bool put(int c, bool across, int len) {
      final x = c % s, y = c ~/ s;
      if ((across ? x : y) + len > s) return false;
      final line = cells(c, across, len);
      final before = across ? (x > 0 ? c - 1 : -1) : c - s;
      final after = across
          ? (x + len < s ? c + len : -1)
          : (y + len < s ? c + len * s : -1);
      if (on.contains(before) || on.contains(after)) return false;
      final cross = line.where(on.contains).length;
      if (on.isNotEmpty && (cross == 0 || cross == len)) return false;
      for (final p in line) {
        if (on.contains(p)) continue;
        // Рядом с новой клеткой сбоку чужих быть не должно.
        final sides = across
            ? [p - s, p + s]
            : [if (p % s > 0) p - 1, if (p % s + 1 < s) p + 1];
        if (sides.any(on.contains)) return false;
      }
      on.addAll(line);
      return true;
    }

    var count = 0;
    for (var t = 0; t < 600 && count < want; t++) {
      if (put(
        rnd.nextInt(s * s),
        rnd.nextBool(),
        2 + rnd.nextInt(min(4, s - 2)),
      )) {
        count++;
      }
    }
    // Пустых рядов нет: поле занято целиком.
    if (count < want ||
        on.map((c) => c % s).toSet().length < s ||
        on.map((c) => c ~/ s).toSet().length < s) {
      continue;
    }
    final blocked = {
      for (var c = 0; c < g.size; c++)
        if (!on.contains(c)) c,
    };
    for (var t = 0; t < 6; t++) {
      final top = 4 + rnd.nextInt(6);
      final v = [
        for (var c = 0; c < g.size; c++)
          on.contains(c) ? 1 + rnd.nextInt(top) : 0,
      ];
      final bare = LoopBoard(w: s, h: s, blocked: blocked);
      final words = [
        for (final r in MixJudge(MixRule.windows, bare).runs())
          if (r.length > 1) r.map((c) => v[c]).join(),
      ];
      if (words.length != count || words.toSet().length != count) continue;
      words.sort(
        (a, z) => a.length != z.length ? a.length - z.length : a.compareTo(z),
      );
      LoopBoard board(List<LoopClue> clues) => LoopBoard(
        w: s,
        h: s,
        blocked: blocked,
        clues: clues,
        words: [v.join('.'), ...words],
      );
      final clues = <LoopClue>[];
      for (final c in (on.toList()..shuffle(rnd)).take(3)) {
        if (answers(rule, board(clues), 2, 400)?.length == 1) {
          return board(clues);
        }
        clues.add(LoopClue('giv', c, n: v[c]));
      }
    }
  }
}

LoopBoard? doubles(int level) {
  // Поле 7×7 вместе со списком и клавишами мельче 32 точек на узком экране.
  final s = level < 3 ? 5 : 6;
  final want = const [2, 2, 2, 3, 3, 3, 3, 3, 4, 4, 4][level];
  const rule = MixRule.doubleCross;
  final g = LoopGrid(s, s);
  final v = List.filled(g.size, 10);
  final marks = <int>[], pairs = <String>[];
  final top = 3 + rnd.nextInt(4);
  for (var t = 0; t < 300 && marks.length < want; t++) {
    final m = rnd.nextInt(g.size),
        a = 2 + rnd.nextInt(3),
        z = 2 + rnd.nextInt(3);
    final i = rnd.nextInt(a), q = rnd.nextInt(z), x = m % s - i, y = m ~/ s - q;
    if (x < 0 || y < 0 || x + a > s || y + z > s) continue;
    final own = {
      for (var k = 0; k < a; k++) m - i + k,
      for (var k = 0; k < z; k++) m + (k - q) * s,
    };
    if (own.any(
      (c) => [
        for (var dy = -1; dy <= 1; dy++)
          for (var dx = -1; dx <= 1; dx++)
            if (c % s + dx case final nx when nx >= 0 && nx < s)
              if (c ~/ s + dy case final ny when ny >= 0 && ny < s)
                v[ny * s + nx],
      ].any((d) => d != 10),
    )) {
      continue;
    }
    for (final c in own) {
      v[c] = 1 + rnd.nextInt(top);
    }
    marks.add(m);
    pairs.add(
      '${[for (var k = 0; k < a; k++) v[m - i + k]].join()}x${[for (var k = 0; k < z; k++) v[m + (k - q) * s]].join()}',
    );
  }
  if (marks.length < want || pairs.toSet().length < want) return null;
  final b = LoopBoard(
    w: s,
    h: s,
    clues: [
      for (final m in [...marks]..sort()) LoopClue('cro', m),
    ],
    words: [v.map((d) => d == 10 ? 0 : d).join('.'), ...pairs..sort()],
  );
  final got = answers(rule, b, 2, 300);
  if (got?.length != 1) return null;
  // Каждая пара встаёт только в одно место — думать не о чем.
  return b;
}

const stories = [
  ('candle', 4), ('apple', 5), ('egg', 5), ('house', 6), ('plant', 6), //
  ('snow', 6), ('tree', 6), ('moth', 6), ('domino', 7), ('pizza', 8), //
  ('match', 8),
];
LoopBoard story(int level) {
  final (name, n) = stories[level];
  final w = n == 4 ? 2 : (n < 7 ? 3 : 4), h = (n / w).ceil();
  while (true) {
    final order = [for (var i = 1; i <= n; i++) i]..shuffle(rnd);
    // Порядок не должен читаться слева направо.
    var next = 0;
    for (var i = 1; i < n; i++) {
      if (order[i] == order[i - 1] + 1) next++;
    }
    if (next > 1 || order.first == 1) continue;
    final all = [...order, for (var i = n; i < w * h; i++) 0];
    return LoopBoard(
      w: w,
      h: h,
      shaded: {for (var i = n; i < w * h; i++) i},
      blocked: {for (var i = n; i < w * h; i++) i},
      number: n,
      clues: [
        for (var i = 0; i < n; i++) LoopClue('pic', i, n: order[i], text: name),
      ],
      words: [all.join('.')],
    );
  }
}

void main(List<String> args) {
  final rule = MixRule.values.firstWhere((r) => r.slug == args.first);
  final limit = args.length > 1 ? int.parse(args[1]) : 60;
  final clock = Stopwatch()..start();
  final out = <String>[];
  for (var level = 0; level < 11; level++) {
    LoopBoard? b;
    final until = limit * 1000 * (level + 1) ~/ 11;
    if (rule == MixRule.doubleCross) {
      // Берётся доска, где мест у пар больше всего.
      var best = 0;
      while (clock.elapsedMilliseconds < until || b == null) {
        final now = doubles(level);
        if (now == null || out.contains(now.encode())) continue;
        final wide = MixJudge(
          rule,
          now,
        ).domain.skip(now.grid.size).fold(0, (n, d) => n + d.length);
        if (wide > best) {
          b = now;
          best = wide;
        }
      }
    } else {
      b = switch (rule) {
        MixRule.starSudoku => star(level),
        MixRule.crissCross => criss(level),
        _ => story(level),
      };
    }
    if (!rule.isSolved(b, rule.answer(b)) || rule.isSolved(b, rule.start(b))) {
      print('СБОЙ ${b.encode()}');
      exit(1);
    }
    out.add(b.encode());
    stderr.writeln('$rule $level: ${clock.elapsed}');
  }
  File(args.length > 2 ? args[2] : 'tools/world_loops/${rule.slug}.txt')
      .writeAsStringSync('${out.join('\n')}\n');
  print('${rule.slug}: ${out.length}');
}
