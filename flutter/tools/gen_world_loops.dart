// Банк досок «чемпионатных петель».
//
//   dart run tools/gen_world_loops.dart <режим|all> [зерно]
//
// Любая непересекающаяся петля на сетке — граница набора клеток между узлами,
// поэтому все петли поля до 6×6 перебираются целиком (2^25 наборов). Доска
// попадает в банк, только если во всём переборе условиям отвечает одна петля.
// Условия проверяет тот же файл правил, что и игра.
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/rules.dart';

final _pools = <String, Int64List>{};

/// Все связные петли; [cross] — узлы, где разрешён двойной проход.
Int64List loops(int w, int h, [Set<int> cross = const {}, bool bend = false]) {
  final key = '$w $h ${(cross.toList()..sort()).join(',')} $bend';
  final cached = _pools[key];
  if (cached != null) return cached;
  final g = LoopGrid(w, h);
  final faces = faceCount(g);
  final toggles = [
    for (var f = 0; f < faces; f++)
      faceSides(g, f).fold(0, (m, e) => m | 1 << e),
  ];
  final corners = [
    for (var f = 0; f < faces; f++)
      [
        for (final (i, node) in faceNodes(g, f).indexed)
          (
            node,
            const [
              loopRight | loopDown,
              loopLeft | loopDown,
              loopRight | loopUp,
              loopLeft | loopUp,
            ][i],
          ),
      ],
  ];
  final node = Uint8List(g.size);
  var edges = 0, crowded = 0;
  final found = <int>[];
  for (var i = 1; i < 1 << faces; i++) {
    final f = (i & -i).bitLength - 1;
    edges ^= toggles[f];
    for (final (cell, bits) in corners[f]) {
      final was = node[cell] == 15 && !cross.contains(cell);
      node[cell] ^= bits;
      final now = node[cell] == 15 && !cross.contains(cell);
      if (was != now) crowded += now ? 1 : -1;
    }
    if (crowded == 0 && _single(g, node, edges, bend)) found.add(edges);
  }
  final pool = Int64List.fromList(found);
  if (cross.isEmpty) _pools[key] = pool;
  return pool;
}

bool _single(LoopGrid g, Uint8List node, int edges, bool bend) {
  if (bend) return LoopTrace.read(g, edges, cross: _all(g), bend: true) != null;
  final low = (edges & -edges).bitLength - 1;
  final (start, _) = g.ends(low);
  final total = _bits(edges);
  var at = start, side = node[start] & -node[start], steps = 0;
  // Из узла пересечения идём прямо: обход замкнётся, когда вернёмся той же
  // стороной, какой вышли.
  final first = side;
  do {
    at = g.step(at, side);
    steps++;
    final from = loopOpposite(side);
    side = node[at] == 15 ? side : node[at] ^ from;
  } while (!(at == start && side == first) && steps <= total);
  return steps == total;
}

Set<int> _all(LoopGrid g) => {for (var i = 0; i < g.size; i++) i};
int _bits(int v) {
  var n = 0;
  for (; v != 0; v &= v - 1) {
    n++;
  }
  return n;
}

class Gen {
  Gen(this.rule, int seed) : rng = Random(seed);
  final LoopRule rule;
  final Random rng;

  String? _shadedKey;
  Int64List? _shadedPool;

  T pick<T>(List<T> list) => list[rng.nextInt(list.length)];
  bool chance(double p) => rng.nextDouble() < p;

  int _touching(LoopGrid g, Set<int> cells) {
    var mask = 0;
    for (final c in cells) {
      for (final n in g.neighbours(c)) {
        mask |= 1 << g.between(c, n);
      }
    }
    return mask;
  }

  /// Все петли, отвечающие механике доски (без подсказок).
  Iterable<LoopTrace> candidates(LoopBoard b) sync* {
    final g = b.grid;
    final cross = rule.crossings(b);
    final pool = loops(g.w, g.h, cross, rule.bends);
    final barred = _touching(g, b.blocked);
    final need = rule.coversAll ? g.size - b.blocked.length : 0;
    // У «Ядзилина» непройденные клетки не соседствуют: таких петель мало, и
    // для одного и того же поля список считается один раз.
    if (rule.shades && b.clues.isEmpty || rule == LoopRule.regionalYajilin) {
      final key = '${g.w} ${g.h} ${(b.blocked.toList()..sort()).join(',')}';
      if (_shadedKey != key) {
        _shadedKey = key;
        final probe = LoopBoard(w: g.w, h: g.h, blocked: b.blocked);
        _shadedPool = Int64List.fromList([
          for (final edges in pool)
            if (edges & barred == 0 &&
                _bits(edges) * 2 >= g.size - b.blocked.length)
              if (LoopTrace.read(g, edges) case final t?
                  when LoopRule.regionalYajilin.baseOk(probe, t))
                edges,
        ]);
      }
      for (final edges in _shadedPool!) {
        final t = LoopTrace.read(g, edges)!;
        if (rule == LoopRule.regionalYajilin || rule.baseOk(b, t)) yield t;
      }
      return;
    }
    for (final edges in pool) {
      if (edges & barred != 0) continue;
      if (need > 0 && _bits(edges) != need) continue;
      for (final t in rule.traces(b, edges)) {
        if (rule.baseOk(b, t)) yield t;
      }
    }
  }

  /// Сколько петель решает доску (считаем до двух).
  int count(LoopBoard b) {
    final seen = <int>{};
    for (final t in candidates(b)) {
      if (b.clues.every((c) => rule.clueOk(b, t, c)) && seen.add(t.edges)) {
        if (seen.length > 1) return 2;
      }
    }
    return seen.length;
  }

  /// Из [clues] оставляет набор, при котором решение [t] единственное.
  /// [keep] — доля лишних подсказок, оставленных ради лёгкого входа.
  LoopBoard? reduce(
    LoopBoard b,
    LoopTrace t,
    List<LoopClue> clues,
    double keep,
  ) {
    clues = [...clues]..shuffle(rng);
    if (clues.length > 60) clues = clues.sublist(0, 60);
    if (!clues.every((c) => rule.clueOk(b, t, c))) {
      throw StateError('${rule.name}: подсказка не верна для своего решения');
    }
    // Первые подсказки отсеивают почти весь перебор и остаются на доске;
    // выбор лишних идёт уже среди немногих уцелевших петель.
    final anchors = min(3, clues.length);
    final conflicts = <int>{};
    for (final other in candidates(b)) {
      if (other.edges == t.edges) continue;
      var passed = true;
      for (var i = 0; passed && i < anchors; i++) {
        passed = rule.clueOk(b, other, clues[i]);
      }
      if (!passed) continue;
      var bad = 0;
      for (var i = anchors; i < clues.length; i++) {
        if (!rule.clueOk(b, other, clues[i])) bad |= 1 << i;
      }
      if (bad == 0) return null;
      conflicts.add(bad);
    }
    var left = (1 << clues.length) - 1;
    for (var i = anchors; i < clues.length; i++) {
      final without = left & ~(1 << i);
      if (chance(keep)) continue;
      if (conflicts.every((bad) => bad & without != 0)) left = without;
    }
    final kept = [
      for (var i = 0; i < clues.length; i++)
        if (left >> i & 1 == 1) clues[i],
    ]..sort((a, z) => a.at.compareTo(z.at));
    return b.copyWith(clues: kept, solution: t.edges);
  }

  /// То же для условий, которые проверяются только все вместе.
  LoopBoard? reduceTogether(
    LoopBoard b,
    LoopTrace t,
    double keep, {
    bool Function(LoopClue)? fixed,
  }) {
    if (!rule.baseOk(b, t)) throw StateError('${rule.name}: решение не верно');
    if (count(b) != 1) return null;
    var clues = [...b.clues];
    for (final clue in [...clues]..shuffle(rng)) {
      if (fixed?.call(clue) ?? false) continue;
      if (chance(keep)) continue;
      final without = clues.where((c) => c != clue).toList();
      if (count(b.copyWith(clues: without)) == 1) clues = without;
    }
    clues.sort((a, z) => a.at.compareTo(z.at));
    return b.copyWith(clues: clues, solution: t.edges);
  }

  Set<int> scatter(LoopGrid g, int n) {
    final cells = List.generate(g.size, (i) => i)..shuffle(rng);
    return cells.take(n).toSet();
  }

  /// Пятна особых клеток: [count] кусков размером 1…[size], без касаний.
  Set<int> patches(LoopGrid g, int count, int size) {
    final taken = <int>{}, near = <int>{};
    for (var tries = 0; tries < 60 && count > 0; tries++) {
      final patch = {rng.nextInt(g.size)};
      final want = 1 + rng.nextInt(size);
      while (patch.length < want) {
        patch.add(pick(g.neighbours(pick(patch.toList())).toList()));
      }
      if (patch.any(near.contains)) continue;
      taken.addAll(patch);
      near.addAll(patch);
      for (final c in patch) {
        near.addAll(g.neighbours(c));
      }
      count--;
    }
    return taken;
  }

  /// Разбивает поле на связные области примерно по [size] клеток.
  String carve(LoopGrid g, int size) {
    final region = List.filled(g.size, '');
    var id = 0;
    for (final seed in List.generate(g.size, (i) => i)..shuffle(rng)) {
      if (region[seed].isNotEmpty) continue;
      final cells = [seed];
      region[seed] = _name(id);
      final want = size - 1 + rng.nextInt(3);
      for (var tries = 0; tries < 30 && cells.length < want; tries++) {
        final next = pick(g.neighbours(pick(cells)).toList());
        if (region[next].isEmpty) {
          region[next] = _name(id);
          cells.add(next);
        }
      }
      if (cells.length == 1) {
        final host = g
            .neighbours(seed)
            .map((n) => region[n])
            .where((r) => r.isNotEmpty && r != _name(id))
            .firstOrNull;
        if (host != null) {
          region[seed] = host;
          continue;
        }
      }
      id++;
    }
    return region.join();
  }

  String _name(int id) => String.fromCharCode(id < 26 ? 65 + id : 97 + id - 26);

  /// Области, в каждую из которых петля входит ровно один раз.
  String? countryRegions(LoopGrid g, LoopTrace t) {
    final region = List.filled(g.size, '');
    var id = 0, i = 0;
    final shift = rng.nextInt(t.length);
    while (i < t.length) {
      var n = min(2 + rng.nextInt(4), t.length - i);
      if (t.length - i - n == 1) n++;
      for (var k = 0; k < n; k++) {
        region[t.order[(shift + i + k) % t.length]] = _name(id);
      }
      i += n;
      id++;
    }
    if (id < 3) return null;
    // Соседние пустые клетки обязаны быть в одной области.
    for (var c = 0; c < g.size; c++) {
      if (region[c].isNotEmpty) continue;
      final blob = [c];
      region[c] = '?';
      for (var k = 0; k < blob.length; k++) {
        for (final n in g.neighbours(blob[k])) {
          if (region[n].isEmpty) {
            region[n] = '?';
            blob.add(n);
          }
        }
      }
      final hosts = {
        for (final x in blob)
          for (final n in g.neighbours(x))
            if (region[n] != '?' && t.visits(n)) region[n],
      }.toList();
      final host = pick(hosts);
      for (final x in blob) {
        region[x] = host;
      }
    }
    return region.join();
  }

  LoopTrace? solutionIn(LoopBoard b, {int minLength = 0}) {
    final list = [
      for (final t in candidates(b))
        if (t.length >= minLength) t,
    ];
    return list.isEmpty ? null : pick(list);
  }

  LoopTrace anyLoop(LoopGrid g, {required int minLength}) {
    final pool = loops(g.w, g.h);
    while (true) {
      final edges = pick(pool);
      if (_bits(edges) >= minLength) return LoopTrace.read(g, edges)!;
    }
  }

  List<LoopClue> masyu(LoopBoard b, LoopTrace t) => [
    for (final cell in t.order.toSet())
      if (!b.shaded.contains(cell))
        for (final kind in const ['mw', 'mb'])
          if (rule.clueOk(b, t, LoopClue(kind, cell))) LoopClue(kind, cell),
  ];

  List<LoopClue> mids(LoopBoard b, LoopTrace t) => [
    for (final cell in t.order)
      if (rule.clueOk(b, t, LoopClue('mid', cell))) LoopClue('mid', cell),
  ];

  List<LoopClue> symmetric(LoopBoard b, LoopTrace t) => const [];

  /// Прямоугольник, внутри которого линия симметрична относительно центра.
  List<(List<int>, int)> symmetricRects(LoopGrid g, LoopTrace t) {
    final found = <(List<int>, int)>[];
    for (final (rw, rh) in const [
      (2, 3),
      (3, 2),
      (3, 3),
      (2, 2),
      (4, 2),
      (2, 4),
      (4, 3),
      (3, 4),
    ]) {
      for (var y = 0; y + rh <= g.h; y++) {
        for (var x = 0; x + rw <= g.w; x++) {
          final cells = [
            for (var j = 0; j < rh; j++)
              for (var i = 0; i < rw; i++) (y + j) * g.w + x + i,
          ];
          final center = (2 * y + rh - 1) * 100 + 2 * x + rw - 1;
          final b = LoopBoard(w: g.w, h: g.h, regions: _mark(g, {'A': cells}));
          final clue = LoopClue('sym', cells.first, n: center);
          if (rule.clueOk(b, t, clue)) found.add((cells, center));
        }
      }
    }
    return found;
  }

  String _mark(LoopGrid g, Map<String, List<int>> regions) {
    final out = List.filled(g.size, '.');
    regions.forEach((name, cells) {
      for (final c in cells) {
        out[c] = name;
      }
    });
    return out.join();
  }

  LoopBoard? attempt(int w, int h, double keep) {
    final g = LoopGrid(w, h);
    final empty = LoopBoard(w: w, h: h);
    final faces = List.generate(faceCount(g), (i) => i);
    const arrows = ['u', 'r', 'd', 'l'];
    switch (rule) {
      case LoopRule.castleWall:
        final t = anyLoop(g, minLength: g.size * 5 ~/ 9);
        final free = [
          for (var c = 0; c < g.size; c++)
            if (!t.visits(c)) c,
        ]..shuffle(rng);
        if (free.length < 3) return null;
        final walls = free.take(min(free.length, 3 + g.size ~/ 9)).toSet();
        final b = LoopBoard(w: w, h: h, blocked: walls);
        final clues = <LoopClue>[];
        for (final c in walls) {
          final colour = rule.clueOk(b, t, LoopClue('in', c)) ? 'in' : 'out';
          final arrow = pick([
            for (final a in arrows)
              if (g.ray(c, sideOf(a)).isNotEmpty) a,
          ]);
          for (var n = 0; n <= 6; n++) {
            final clue = LoopClue(colour, c, n: n, text: arrow);
            if (rule.clueOk(b, t, clue)) clues.add(clue);
          }
        }
        if (clues.length < walls.length) return null;
        // Каждый камень остаётся на поле, поэтому подсказки не сокращаем,
        // а ослабляем: где число лишнее — остаётся только цвет.
        return _weaken(
          b,
          t,
          clues,
          keep,
          (c) => [
            LoopClue('any', c.at, n: c.n, text: c.text),
            LoopClue(c.kind, c.at),
          ],
        );
      case LoopRule.yajilin:
        final loop = _shadedLoop(g);
        if (loop == null) return null;
        final (t, spare) = loop;
        final b = LoopBoard(w: w, h: h, blocked: spare);
        final clues = [
          for (final c in spare)
            for (final a in arrows)
              if (g.ray(c, sideOf(a)).length > 1)
                LoopClue('yaj', c, n: _shadeCount(b, t, c, a), text: a),
        ];
        final oneEach = <int, LoopClue>{};
        for (final c in clues..shuffle(rng)) {
          oneEach[c.at] ??= c;
        }
        if (oneEach.length < spare.length) return null;
        return _exact(b, t, oneEach.values.toList());
      case LoopRule.invisibleYajilin:
        final loop = _shadedLoop(g, extra: true);
        if (loop == null) return null;
        final (t, spare) = loop;
        final b = LoopBoard(w: w, h: h, blocked: spare);
        for (final hidden in _hidden(b, t)) {
          final clues = [
            for (final c in spare)
              () {
                final a = pick([
                  for (final a in arrows)
                    if (g.ray(c, sideOf(a)).length > 1) a,
                ]);
                final n = g
                    .ray(c, sideOf(a))
                    .where(
                      (x) =>
                          !t.visits(x) &&
                          !spare.contains(x) &&
                          !hidden.contains(x),
                    )
                    .length;
                return LoopClue('yaj', c, n: n, text: a);
              }(),
          ];
          final full = b.copyWith(clues: clues, solution: t.edges);
          if (rule.baseOk(full, t) && count(full) == 1) return full;
        }
        return null;
      case LoopRule.regionalYajilin:
        final loop = _shadedLoop(g, spares: 0);
        if (loop == null) return null;
        final (t, _) = loop;
        final b = LoopBoard(w: w, h: h, regions: carve(g, 5));
        return reduce(b, t, [
          for (final cells in b.regionCells.values)
            LoopClue(
              'shd',
              cells.first,
              n: cells.where((c) => !t.visits(c)).length,
            ),
        ], keep);
      case LoopRule.balanceLoop || LoopRule.geradeweg:
        final t = anyLoop(g, minLength: g.size * 5 ~/ 9);
        final clues = <LoopClue>[];
        for (final (i, cell) in t.order.indexed) {
          final a = t.ahead(i), z = t.behind(i);
          if (rule == LoopRule.balanceLoop) {
            clues.add(
              LoopClue(
                a == z ? 'bal' : 'unb',
                cell,
                n: chance(.6) ? a + z : -1,
              ),
            );
          } else if (!t.turnAt(i) || a == z) {
            clues.add(LoopClue('ger', cell, n: t.turnAt(i) ? a : a + z));
          }
        }
        return reduce(empty, t, clues, keep);
      case LoopRule.countryRoad:
        final t = anyLoop(g, minLength: g.size * 6 ~/ 9);
        final regions = countryRegions(g, t);
        if (regions == null) return null;
        final b = LoopBoard(w: w, h: h, regions: regions);
        return reduce(b, t, [
          for (final cells in b.regionCells.values)
            LoopClue('cnt', cells.first, n: cells.where(t.visits).length),
        ], keep);
      case LoopRule.crossingMasyu:
        final b = LoopBoard(w: w, h: h, shaded: scatter(g, 2 + g.size ~/ 12));
        final t = solutionIn(b, minLength: g.size * 5 ~/ 9);
        if (t == null || !b.shaded.any((c) => t.mask[c] == 15)) return null;
        return reduce(b, t, masyu(b, t), keep);
      case LoopRule.simpleLoop:
        final b = LoopBoard(
          w: w,
          h: h,
          blocked: scatter(g, 3 + rng.nextInt(g.size ~/ 4)),
        );
        final list = candidates(b).take(2).toList();
        return list.length == 1 ? b.copyWith(solution: list.first.edges) : null;
      case LoopRule.fullLoops:
        final b = _holes(g);
        final t = b == null ? null : solutionIn(b);
        if (t == null) return null;
        final rects = symmetricRects(g, t)..shuffle(rng);
        final sym = rects
            .where((r) => !r.$1.any(b!.blocked.contains))
            .firstOrNull;
        if (sym == null) return null;
        // Пунктирная область: все проходы одной длины.
        final others = [
          for (final cells in _rects(g))
            if (!cells.any(sym.$1.contains) && !cells.any(b!.blocked.contains))
              cells,
        ]..shuffle(rng);
        for (final cells in others) {
          final board = LoopBoard(
            w: w,
            h: h,
            blocked: b!.blocked,
            regions: _mark(g, {'A': sym.$1, 'B': cells}),
          );
          final run = [
            for (var n = 1; n <= 9; n++)
              if (rule.clueOk(board, t, LoopClue('eq', cells.first, n: n))) n,
          ].firstOrNull;
          if (run == null || run == cells.length) continue;
          final fixed = [
            LoopClue('sym', sym.$1.first, n: sym.$2),
            LoopClue('eq', cells.first, n: run),
          ];
          final small = mids(board, t);
          final big = masyu(
            board,
            t,
          ).where((c) => !fixed.any((f) => f.at == c.at));
          final seen = <int>{for (final f in fixed) f.at};
          final clues = [
            for (final c in [...small, ...big]..shuffle(rng))
              if (seen.add(c.at)) c,
          ];
          final made = reduce(board, t, clues, keep);
          if (made == null) continue;
          final kinds = {for (final c in made.clues) c.kind};
          if (!kinds.contains('mid') ||
              !(kinds.contains('mw') || kinds.contains('mb'))) {
            continue;
          }
          return made.copyWith(clues: [...fixed, ...made.clues]);
        }
        return null;
      case LoopRule.symmetryLoop:
        final b = _holes(g);
        final t = b == null ? null : solutionIn(b);
        if (t == null) return null;
        final rects = symmetricRects(g, t)..shuffle(rng);
        final picked = <(List<int>, int)>[];
        for (final r in rects) {
          if (r.$1.any(b!.blocked.contains)) continue;
          if (picked.any((p) => p.$1.any(r.$1.contains))) continue;
          picked.add(r);
        }
        if (picked.length < 2) return null;
        final board = LoopBoard(
          w: w,
          h: h,
          blocked: b!.blocked,
          regions: _mark(g, {
            for (final (i, r) in picked.indexed) _name(i): r.$1,
          }),
        );
        final made = reduce(board, t, [
          for (final r in picked) LoopClue('sym', r.$1.first, n: r.$2),
        ], 1);
        return made;
      case LoopRule.equalSegments:
        final b = _holes(g);
        final t = b == null ? null : solutionIn(b);
        if (t == null) return null;
        // Области, где петля проходит не раз и всегда одинаково долго.
        final found = <(List<int>, int)>[];
        for (var tries = 0; tries < 400; tries++) {
          final cells = [rng.nextInt(g.size)];
          final want = 3 + rng.nextInt(5);
          for (var k = 0; k < 30 && cells.length < want; k++) {
            final n = pick(g.neighbours(pick(cells)).toList());
            if (!cells.contains(n)) cells.add(n);
          }
          cells.sort();
          if (cells.any(b!.blocked.contains)) continue;
          if (found.any((p) => p.$1.any(cells.contains))) continue;
          final probe = b.copyWith(regions: _mark(g, {'A': cells}));
          for (var n = 1; n * 2 <= cells.length; n++) {
            if (rule.clueOk(probe, t, LoopClue('eq', cells.first, n: n))) {
              found.add((cells, n));
            }
          }
        }
        if (found.length < 3) return null;
        final all = [
          for (final (cells, n) in found)
            LoopClue('eq', cells.first, n: chance(.35) ? -1 : n),
        ];
        final board = b!.copyWith(
          regions: _mark(g, {
            for (final (i, r) in found.indexed) _name(i): r.$1,
          }),
        );
        final made = reduce(board, t, all, keep);
        if (made == null || made.clues.length < 3) return null;
        // Контур без числа ничего не говорит: снимаем.
        final kept = {for (final c in made.clues) board.regions[c.at]};
        return made.copyWith(
          regions: [
            for (final r in board.regions.split('')) kept.contains(r) ? r : '.',
          ].join(),
        );
      case LoopRule.lineOfSight:
        final t = anyLoop(g, minLength: g.size * 5 ~/ 9);
        final made = reduce(empty, t, [
          for (final f in faces)
            for (final a in [pick(arrows)])
              if (firstSegment(g, t.edges, f, sideOf(a)) case final n
                  when n > 0)
                LoopClue(
                  'xln',
                  f,
                  n: faceInside(g, t.edges, f)
                      ? n
                      : (n > 1 && chance(.5) ? n - 1 : n + 1),
                  text: a,
                ),
        ], keep);
        return _twoSides(g, t, made);
      case LoopRule.polygraph:
        final t = anyLoop(g, minLength: g.size * 5 ~/ 9);
        final made = reduce(empty, t, [
          for (final f in faces)
            LoopClue(
              'xpl',
              f,
              n: faceInside(g, t.edges, f)
                  ? faceEdges(g, t.edges, f)
                  : 4 - faceEdges(g, t.edges, f),
            ),
        ], keep);
        return _twoSides(g, t, made);
      case LoopRule.sheepWolf:
        final t = anyLoop(g, minLength: g.size * 5 ~/ 9);
        final made = reduce(empty, t, [
          for (final f in faces)
            chance(.5)
                ? LoopClue('sl', f, n: faceEdges(g, t.edges, f))
                : LoopClue(faceInside(g, t.edges, f) ? 'fin' : 'fout', f),
        ], keep);
        final kinds = {
          for (final c in made?.clues ?? const <LoopClue>[]) c.kind,
        };
        return kinds.length == 3 ? made : null;
      case LoopRule.midLoop:
        final b = _holes(g);
        final t = b == null ? null : solutionIn(b);
        return t == null ? null : reduce(b!, t, mids(b, t), keep);
      case LoopRule.kropkiLoop:
        final b = _holes(g);
        final t = b == null ? null : solutionIn(b);
        if (t == null) return null;
        return reduce(
          b!,
          t,
          [
                for (var e = 0; e < g.edgeCount; e++)
                  if (t.edges >> e & 1 == 1)
                    for (final kind in const ['kw', 'kb'])
                      if (rule.clueOk(b, t, LoopClue(kind, e)))
                        LoopClue(kind, e),
              ]
              .fold<Map<int, LoopClue>>({}, (m, c) => m..[c.at] = c)
              .values
              .toList(),
          keep,
        );
      case LoopRule.maxiLoop || LoopRule.maxiMasyu || LoopRule.railPool:
        final holes = _holes(g);
        final t = holes == null ? null : solutionIn(holes);
        if (t == null) return null;
        final b = LoopBoard(
          w: w,
          h: h,
          blocked: holes!.blocked,
          regions: carve(g, 5),
        );
        final clues = <LoopClue>[];
        for (final cells in b.regionCells.values) {
          final set = cells.toSet();
          if (rule == LoopRule.railPool) {
            final lengths = railLengths(t, set).toList()..sort();
            if (lengths.isEmpty || lengths.length > 3) continue;
            clues.add(LoopClue('rail', cells.first, text: lengths.join('.')));
          } else {
            for (var n = 1; n <= cells.length; n++) {
              final clue = LoopClue('run', cells.first, n: n);
              if (rule.clueOk(b, t, clue)) clues.add(clue);
            }
          }
        }
        if (rule == LoopRule.maxiMasyu) {
          final taken = {for (final c in clues) c.at};
          clues.addAll(masyu(b, t).where((c) => !taken.contains(c.at)));
          final made = reduce(b, t, clues, keep);
          final kinds = {
            for (final c in made?.clues ?? const <LoopClue>[]) c.kind,
          };
          return kinds.contains('run') && kinds.length > 1 ? made : null;
        }
        return reduce(b, t, clues, keep);
      case LoopRule.geminiLoop:
        final t = anyLoop(g, minLength: g.size * 5 ~/ 9);
        final byMask = <int, List<int>>{};
        for (final c in t.order) {
          (byMask[t.mask[c]] ??= []).add(c);
        }
        final clues = <LoopClue>[];
        final kinds = byMask.keys.toList()..shuffle(rng);
        for (final (i, m) in kinds.indexed) {
          for (final c in (byMask[m]!..shuffle(rng)).take(2 + rng.nextInt(3))) {
            clues.add(LoopClue('let', c, text: _name(i)));
          }
        }
        final made = reduceTogether(empty.copyWith(clues: clues), t, keep);
        if (made == null) return null;
        final names = made.clues.map((c) => c.text).toSet().toList()..sort();
        return made.copyWith(
          clues: [
            for (final c in made.clues)
              LoopClue('let', c.at, text: _name(names.indexOf(c.text))),
          ],
        );
      case LoopRule.sutunaLoop:
        final holes = _holes(g);
        final t = holes == null ? null : solutionIn(holes);
        if (t == null) return null;
        const signs = 'ABCDE';
        final start = rng.nextInt(t.length);
        final words = <String>[];
        final clues = <LoopClue>[];
        var i = 0;
        while (i < t.length - 4 && words.length < 5) {
          var word = '';
          for (var k = 0; k < 3; k++) {
            word += signs[rng.nextInt(signs.length)];
            clues.add(
              LoopClue('chr', t.order[(start + i) % t.length], text: word[k]),
            );
            i += 1 + rng.nextInt(2);
          }
          words.add(word);
        }
        final b = LoopBoard(
          w: w,
          h: h,
          blocked: holes!.blocked,
          clues: clues,
          words: words,
        );
        return rule.baseOk(b, t) && count(b) == 1
            ? b.copyWith(solution: t.edges)
            : null;
      case LoopRule.transporter:
        final t = anyLoop(g, minLength: g.size * 5 ~/ 9);
        final slots = [for (var i = 1; i < t.length; i++) i]..shuffle(rng);
        final clues = [LoopClue('start', t.order[0])];
        // Чем плотнее стоят грузы, тем меньше чужих маршрутов.
        final letters = min(4, (t.length - 1) ~/ 3);
        for (var k = 0; k < letters; k++) {
          final used = slots.take(min(4, 3 + rng.nextInt(2))).toList()..sort();
          slots.removeRange(0, used.length);
          if (used.length < 2) return null;
          for (final i in used.take(used.length - 1)) {
            clues.add(
              LoopClue(
                'obj',
                t.order[i],
                n: 1 + rng.nextInt(3),
                text: _name(k),
              ),
            );
          }
          clues.add(LoopClue('dst', t.order[used.last], text: _name(k)));
        }
        for (var capacity = 3; capacity < 9; capacity++) {
          final b = LoopBoard(w: w, h: h, clues: clues, number: capacity);
          if (!rule.baseOk(b, t)) continue;
          return count(b) == 1 ? b.copyWith(solution: t.edges) : null;
        }
        return null;
      case LoopRule.traitorLoops:
        return traitor(g, rng.nextInt(4));
      case LoopRule.adjacentWalk ||
          LoopRule.energyWalk ||
          LoopRule.fireWalk ||
          LoopRule.iceWalk ||
          LoopRule.matrixWalk ||
          LoopRule.miasmaWalk ||
          LoopRule.morningWalk ||
          LoopRule.roboticWalk ||
          LoopRule.waterWalk:
        return _walk(g, keep);
      case LoopRule.myopia:
        final t = anyLoop(g, minLength: g.size ~/ 2);
        return reduce(empty, t, [
          for (final f in faces..shuffle(rng))
            LoopClue('my', f, text: faceArrows(g, t.edges, f)),
        ], keep);
      case LoopRule.turningSlitherlink:
        final t = anyLoop(g, minLength: g.size ~/ 2);
        return reduce(empty, t, [
          for (final f in faces)
            LoopClue(
              'tn',
              f,
              n: faceNodes(
                g,
                f,
              ).where((x) => t.visits(x) && !isStraight(t.mask[x])).length,
            ),
        ], keep);
      case LoopRule.invisibleSlitherlink:
        final t = solutionIn(empty, minLength: g.size * 5 ~/ 9);
        if (t == null) return null;
        return reduce(empty, t, [
          for (final f in faces) LoopClue('sl', f, n: faceEdges(g, t.edges, f)),
        ], keep);
      case LoopRule.singularSlitherlink:
        return _singular(g);
      case LoopRule.loopMashup:
        final t = anyLoop(g, minLength: g.size * 5 ~/ 9);
        final clues = <LoopClue>[];
        for (final f in faces) {
          final inside = faceInside(g, t.edges, f);
          switch (rng.nextInt(4)) {
            case 0:
              final arrows = faceArrows(g, t.edges, f, farthest: !inside);
              if (arrows.isNotEmpty) {
                clues.add(LoopClue('xmy', f, text: arrows));
              }
            case 1:
              final a = pick(arrows);
              final n = firstSegment(g, t.edges, f, sideOf(a));
              if (n < 1) continue;
              final said = inside ? n : (n > 1 && chance(.5) ? n - 1 : n + 1);
              clues.add(LoopClue('xln', f, n: said, text: a));
            case 2:
              final n = faceEdges(g, t.edges, f);
              clues.add(LoopClue('xpl', f, n: inside ? n : 4 - n));
            default:
              clues.add(LoopClue(inside ? 'fin' : 'fout', f));
          }
        }
        for (var e = 0; e < g.edgeCount; e++) {
          if (t.edges >> e & 1 == 1 || chance(.6)) continue;
          final (a, z) = parallelGaps(g, t.edges, e);
          final clue = LoopClue('xpc', e, n: a + z);
          if (rule.clueOk(empty, t, clue)) clues.add(clue);
        }
        final made = reduce(empty, t, clues, keep);
        final kinds = {
          for (final c in made?.clues ?? const <LoopClue>[]) c.kind,
        };
        return kinds.length >= 4 ? made : null;
    }
  }

  /// Подсказки стоят и внутри, и снаружи: иначе смысл правила не виден.
  LoopBoard? _twoSides(LoopGrid g, LoopTrace t, LoopBoard? b) {
    if (b == null) return null;
    final inside = b.clues.where((c) => faceInside(g, t.edges, c.at)).length;
    return inside == 0 || inside == b.clues.length ? null : b;
  }

  List<List<int>> _rects(LoopGrid g) => [
    for (final (rw, rh) in const [(2, 2), (3, 2), (2, 3), (3, 3)])
      for (var y = 0; y + rh <= g.h; y++)
        for (var x = 0; x + rw <= g.w; x++)
          [
            for (var j = 0; j < rh; j++)
              for (var i = 0; i < rw; i++) (y + j) * g.w + x + i,
          ],
  ];

  /// Немного вырезанных клеток, при которых полный обход ещё возможен.
  LoopBoard? _holes(LoopGrid g) {
    for (var tries = 0; tries < 40; tries++) {
      final n = g.size.isOdd ? 1 + 2 * rng.nextInt(2) : 2 * rng.nextInt(3);
      final cut = scatter(g, n);
      final dark = cut.where((c) => (c % g.w + c ~/ g.w).isEven).length;
      if (g.size.isOdd ? dark != n - dark + 1 : dark * 2 != n) continue;
      final b = LoopBoard(w: g.w, h: g.h, blocked: cut);
      if (candidates(b).take(4).length >= 3) return b;
    }
    return null;
  }

  int _shadeCount(LoopBoard b, LoopTrace t, int c, String a) => b.grid
      .ray(c, sideOf(a))
      .where((x) => !t.visits(x) && !b.blocked.contains(x))
      .length;

  /// Петля, вокруг которой пустые клетки не соседствуют; часть из них
  /// отдаётся под стрелки.
  (LoopTrace, Set<int>)? _shadedLoop(
    LoopGrid g, {
    int? spares,
    bool extra = false,
  }) {
    final want = spares ?? 2 + rng.nextInt(max(1, g.size ~/ 9));
    for (var tries = 0; tries < 4000; tries++) {
      final t = anyLoop(g, minLength: g.size * 6 ~/ 10);
      final empty = [
        for (var c = 0; c < g.size; c++)
          if (!t.visits(c)) c,
      ]..shuffle(rng);
      if (empty.length < want + (extra ? g.w : 2)) continue;
      final spare = <int>{};
      // Стрелки ставим туда, где пустые клетки слиплись.
      for (final c in empty) {
        if (spare.length < want &&
            g.neighbours(c).any((n) => !t.visits(n) && !spare.contains(n))) {
          spare.add(c);
        }
      }
      for (final c in empty) {
        if (spare.length < want) spare.add(c);
      }
      final b = LoopBoard(w: g.w, h: g.h, blocked: spare);
      final probe = extra || spares == 0 ? LoopRule.yajilin : rule;
      if (!probe.baseOk(b, t)) continue;
      if (extra && _hidden(b, t).isEmpty) continue;
      return (t, spare);
    }
    return null;
  }

  Iterable<Set<int>> _hidden(LoopBoard b, LoopTrace t) sync* {
    final g = b.grid;
    Iterable<Set<int>> go(int row, Set<int> have) sync* {
      if (row == g.h) {
        yield have;
        return;
      }
      for (var x = 0; x < g.w; x++) {
        final c = row * g.w + x;
        if (t.visits(c) ||
            b.blocked.contains(c) ||
            have.any((h) => h % g.w == x)) {
          continue;
        }
        yield* go(row + 1, {...have, c});
      }
    }

    yield* go(0, const {});
  }

  LoopBoard? _exact(LoopBoard b, LoopTrace t, List<LoopClue> clues) {
    clues.sort((a, z) => a.at.compareTo(z.at));
    final full = b.copyWith(clues: clues, solution: t.edges);
    return count(full) == 1 ? full : null;
  }

  LoopBoard? _weaken(
    LoopBoard b,
    LoopTrace t,
    List<LoopClue> clues,
    double keep,
    List<LoopClue> Function(LoopClue) weaker,
  ) {
    var board = _exact(b, t, clues);
    if (board == null) return null;
    for (var i = 0; i < clues.length; i++) {
      for (final option in weaker(board!.clues[i])..shuffle(rng)) {
        if (chance(keep)) continue;
        final next = [...board!.clues]..[i] = option;
        final trial = board.copyWith(clues: next);
        if (count(trial) == 1) {
          board = trial;
          break;
        }
      }
    }
    return board;
  }

  LoopBoard? _walk(LoopGrid g, double keep) {
    final terrain = switch (rule) {
      // Молнию нельзя соединить с ней самой, поэтому пересечений хотя бы три:
      // на плоскости узел с двумя перекрёстками так пройти нельзя.
      LoopRule.energyWalk => ([
        for (var c = 0; c < g.size; c++)
          if (g.neighbours(c).length == 4) c,
      ]..shuffle(rng)).take(3 + rng.nextInt(2 + g.size ~/ 30)).toSet(),
      LoopRule.miasmaWalk => patches(g, 3 + g.size ~/ 12, 1),
      LoopRule.matrixWalk => _twins(g),
      LoopRule.iceWalk || LoopRule.fireWalk => patches(g, 2 + g.size ~/ 14, 3),
      _ => patches(g, 2 + g.size ~/ 12, 3),
    };
    if (terrain == null || terrain.isEmpty) return null;
    final b = LoopBoard(w: g.w, h: g.h, shaded: terrain);
    final t = solutionIn(b, minLength: g.size ~/ 2);
    if (t == null) return null;
    if (rule.crossings(b).isNotEmpty && !b.shaded.any((c) => t.mask[c] == 15)) {
      return null;
    }
    final sections = loopSections(b, t);
    if (sections.length < 4) return null;
    if (rule == LoopRule.matrixWalk && !_twinsUsed(b, t)) return null;
    return reduce(b, t, [
      for (final s in sections)
        if (!s.shaded)
          for (final c in s.cells) LoopClue('num', c, n: s.cells.length),
    ], keep);
  }

  Set<int>? _twins(LoopGrid g) {
    const shapes = [
      [(0, 0), (1, 0)],
      [(0, 0), (0, 1), (1, 1)],
      [(0, 0), (1, 0), (1, 1)],
      [(0, 0), (1, 0), (0, 1), (1, 1)],
      [(0, 0), (1, 0), (2, 0)],
    ];
    for (var tries = 0; tries < 40; tries++) {
      final shape = pick(shapes);
      final taken = <int>{}, near = <int>{};
      var placed = 0;
      for (var k = 0; k < 30 && placed < 2 + g.size ~/ 30; k++) {
        final ox = rng.nextInt(g.w), oy = rng.nextInt(g.h);
        final cells = [
          for (final (x, y) in shape)
            if (ox + x < g.w && oy + y < g.h) (oy + y) * g.w + ox + x,
        ];
        if (cells.length < shape.length || cells.any(near.contains)) continue;
        placed++;
        taken.addAll(cells);
        near.addAll(cells);
        for (final c in cells) {
          near.addAll(g.neighbours(c));
        }
      }
      if (placed > 1) return taken;
    }
    return null;
  }

  bool _twinsUsed(LoopBoard b, LoopTrace t) =>
      b.patches.map((p) => patchShape(b.grid, p)).toSet().length <
      b.patches.length;

  LoopBoard? _singular(LoopGrid g) {
    final n = 1 + rng.nextInt(3);
    final seen = <int, int>{};
    final pool = loops(g.w, g.h);
    final faces = faceCount(g);
    final sides = [for (var f = 0; f < faces; f++) faceSides(g, f)];
    int signature(int edges) {
      var s = 0;
      for (var f = 0; f < faces; f++) {
        var used = 0;
        for (final e in sides[f]) {
          used += edges >> e & 1;
        }
        if (used == n) s |= 1 << f;
      }
      return s;
    }

    for (final edges in pool) {
      final s = signature(edges);
      seen[s] = seen.containsKey(s) ? -1 : edges;
    }
    final unique = [
      for (final e in seen.entries)
        if (e.value > 0 && _bits(e.value) >= g.size ~/ 2 && _bits(e.key) >= 3)
          e,
    ];
    if (unique.isEmpty) return null;
    final e = pick(unique);
    return LoopBoard(
      w: g.w,
      h: g.h,
      number: n,
      solution: e.value,
      clues: [
        for (var f = 0; f < faces; f++)
          if (e.key >> f & 1 == 1) LoopClue('sl', f, n: n),
      ],
    );
  }

  /// Доска, где из четырёх правил не действует ровно [liar].
  LoopBoard? traitor(LoopGrid g, int liar) {
    final t = anyLoop(g, minLength: g.size * 5 ~/ 9);
    final free = [
      for (var c = 0; c < g.size; c++)
        if (!t.visits(c)) c,
    ]..shuffle(rng);
    // Правило «все белые клетки» верно, когда серое — всё, что вне петли.
    final grey = liar == 0
        ? free.take(max(2, free.length - 1 - rng.nextInt(2))).toSet()
        : free.toSet();
    if (grey.length < 2 || liar == 0 && grey.length == free.length) return null;
    final want = 4 + 2 * rng.nextInt(2);
    final spots = [for (var i = 0; i < t.length; i++) i]..shuffle(rng);
    final chosen = spots.take(want).toList()..sort();
    if (chosen.length < want) return null;
    final clues = <LoopClue>[];
    for (final (k, i) in chosen.indexed) {
      final cell = t.order[i];
      final straight = isStraight(t.mask[cell]);
      // Белый — прямо, чёрный — поворот; у лжеца «чередование» цвет по форме,
      // у лжеца «поворот» — по очереди.
      final white = liar == 1 ? k.isEven : straight;
      clues.add(LoopClue(white ? 'w' : 'b', cell));
    }
    for (final c in grey) {
      var turns = 0;
      for (var x = 0; x < g.size; x++) {
        if ((x % g.w - c % g.w).abs() <= 1 &&
            (x ~/ g.w - c ~/ g.w).abs() <= 1 &&
            t.visits(x) &&
            !isStraight(t.mask[x])) {
          turns++;
        }
      }
      clues.add(
        LoopClue(
          'near',
          c,
          n: liar == 3 && chance(.6)
              ? max(0, turns + (chance(.5) ? 1 : -1))
              : turns,
        ),
      );
    }
    final b = LoopBoard(
      w: g.w,
      h: g.h,
      blocked: grey,
      clues: clues,
      number: liar,
    );
    final holds = traitorHolds(b, t);
    if (holds.isEmpty || holds.where((x) => x).length != 3 || holds[liar]) {
      return null;
    }
    return count(b) == 1 ? b.copyWith(solution: t.edges) : null;
  }
}

void main(List<String> args) {
  final seed = args.length > 1 ? int.parse(args[1]) : 20261230;
  final rules = args.first == 'all'
      ? LoopRule.values
      : [
          for (final name in args.first.split(','))
            LoopRule.values.byName(name),
        ];
  final out = Directory('tools/world_loops')..createSync(recursive: true);
  for (final rule in rules) {
    final clock = Stopwatch()..start();
    // Чётная высота нужна полному обходу без вырезов; остальным — разный размер.
    final sizes = switch (rule) {
      LoopRule.fullLoops => [
        (5, 5),
        (5, 5),
        (6, 5),
        (6, 5),
        (6, 6),
        (6, 6),
        (6, 6),
        (6, 6),
      ],
      LoopRule.invisibleYajilin || LoopRule.invisibleSlitherlink => [
        (4, 4),
        (5, 5),
        (5, 5),
        (5, 5),
        (5, 5),
        (6, 6),
        (6, 6),
        (6, 6),
      ],
      LoopRule.energyWalk => [
        for (var i = 0; i < 6; i++) (5, 5),
        for (var i = 0; i < 3; i++) (6, 5),
      ],
      LoopRule.equalSegments => [
        for (var i = 0; i < 2; i++) (5, 4),
        for (var i = 0; i < 3; i++) (6, 5),
        for (var i = 0; i < 5; i++) (6, 6),
      ],
      LoopRule.symmetryLoop => [
        for (var i = 0; i < 3; i++) (5, 4),
        for (var i = 0; i < 3; i++) (6, 5),
        for (var i = 0; i < 4; i++) (6, 6),
      ],
      LoopRule.transporter => [
        for (var i = 0; i < 4; i++) (4, 4),
        for (var i = 0; i < 4; i++) (5, 4),
        (5, 5),
      ],
      LoopRule.traitorLoops => [
        for (var i = 0; i < 4; i++) (5, 5),
        for (var i = 0; i < 4; i++) (6, 5),
      ],
      _ => [
        (4, 4),
        (4, 4),
        (5, 4),
        (5, 5),
        (5, 5),
        (6, 5),
        (6, 5),
        (6, 6),
        (6, 6),
        (6, 6),
      ],
    };
    sizes.insert(
      0,
      sizes.first,
    ); // Первая доска — для разбора, в лесенку не входит.
    final rows = <String>[];
    final gen = Gen(rule, seed + rule.index);
    for (final (level, (w, h)) in sizes.indexed) {
      final keep = max(0.0, .45 - level * .07);
      LoopBoard? best;
      for (
        var tries = 0;
        tries < 20000 && clock.elapsed.inSeconds < 20 * (level + 1);
        tries++
      ) {
        best = rule == LoopRule.traitorLoops
            ? gen.traitor(LoopGrid(w, h), const [2, 0, 3, 1][level % 4])
            : gen.attempt(w, h, keep);
        if (best != null && !rows.contains(best.encode())) break;
        best = null;
      }
      if (best == null) {
        stderr.writeln(
          '  ${rule.name}: уровень ${level + 1} ($w×$h) не найден',
        );
        continue;
      }
      rows.add(best.encode());
    }
    File('${out.path}/${rule.slug}.txt')
        .writeAsStringSync('${rows.join('\n')}\n');
    stdout.writeln(
      '${rule.ww} ${rule.name}: ${rows.length} досок, ${clock.elapsed.inSeconds} с',
    );
  }
}
