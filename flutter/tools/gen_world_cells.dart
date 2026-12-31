// Банк досок с числами и закраской: dart run tools/gen_world_cells.dart <режим|all> [зерно]
//
// У каждого режима свой полный перебор; итог сверяется тем же правилом, что в
// игре. Не уложился в потолок шагов — доска отброшена, а не признана верной.
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/world_loops/cells.dart';
import 'package:psygames_flutter/games/world_loops/mode.dart';
import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/regions.dart';

class TooDeep implements Exception {}

class Gen {
  Gen(this.rule, int seed) : rng = Random(seed);
  final CellRule rule;
  final Random rng;
  int _budget = 0;
  T pick<T>(List<T> list) => list[rng.nextInt(list.length)];
  void _tick() {
    if (--_budget < 0) throw TooDeep();
  }

  List<List<int>> solutions(LoopBoard b, {int cap = 2, int budget = 1500000}) {
    _budget = budget;
    final found = <List<int>>[];
    bool add(List<int> v) {
      if (rule.isSolved(b, WorldState(cells: v))) found.add([...v]);
      return found.length < cap;
    }

    switch (rule) {
      case CellRule.hidato || CellRule.knightHidato || CellRule.mathPath:
        _chains(b, add);
      case CellRule.meandering:
        _meander(b, add);
      case CellRule.juosan:
        _dashes(b, add);
      case CellRule.slashPack:
        _slashes(b, add);
      case CellRule.pentopia:
        _pentopia(b, add);
      case CellRule.quadPentopia:
        _quads(b, add);
      case CellRule.sashikabe:
        _kabe(b, add);
    }
    return found;
  }

  // ---- Один путь через всё поле ----
  void _chains(LoopBoard b, bool Function(List<int>) add) {
    final g = b.grid;
    final v = [...rule.start(b).cells];
    final where = {
      for (var c = 0; c < g.size; c++)
        if (v[c] != 0) v[c]: c,
    };
    final near = [
      for (var c = 0; c < g.size; c++)
        [
          for (var z = 0; z < g.size; z++)
            if (rule.near(g, c, z)) z,
        ],
    ];
    var open = true;
    bool regionFine(int cell) {
      if (rule != CellRule.mathPath) return true;
      final name = b.regions[cell];
      final values = [for (final c in b.regionCells[name]!) v[c]];
      if (values.contains(0)) return true;
      return b.clues
          .where((c) => c.kind == 'op' && b.regions[c.at] == name)
          .every(
            (c) => mathResults(values)
                .any((r) => r.$1 == c.n && (c.text.isEmpty || r.$2 == c.text)),
          );
    }

    void go(int n, int at) {
      _tick();
      if (n == g.size) {
        open = add(v);
        return;
      }
      final set = where[n + 1];
      for (final z in set == null ? near[at] : [set]) {
        if (!open) return;
        if (set != null) {
          if (near[at].contains(z)) go(n + 1, z);
          continue;
        }
        if (v[z] != 0) continue;
        v[z] = n + 1;
        if (regionFine(z)) go(n + 1, z);
        v[z] = 0;
      }
    }

    if (where[1] case final at?) return go(1, at);
    for (var c = 0; c < g.size && open; c++) {
      if (v[c] != 0) continue;
      v[c] = 1;
      if (regionFine(c)) go(1, c);
      v[c] = 0;
    }
  }

  List<int>? _randomChain(LoopGrid g) {
    final v = List.filled(g.size, 0);
    int free(int c) => [
      for (var z = 0; z < g.size; z++)
        if (v[z] == 0 && rule.near(g, c, z)) z,
    ].length;
    var at = rng.nextInt(g.size);
    v[at] = 1;
    for (var n = 2; n <= g.size; n++) {
      // Правило Варнсдорфа со случайным выбором среди равных.
      final next = [
        for (var z = 0; z < g.size; z++)
          if (v[z] == 0 && rule.near(g, at, z)) z,
      ]..shuffle(rng);
      if (next.isEmpty) return null;
      final cost = {for (final z in next) z: free(z) + rng.nextDouble() * 1.8};
      next.sort((a, z) => cost[a]!.compareTo(cost[z]!));
      at = next.first;
      v[at] = n;
    }
    return v;
  }

  // ---- Цепочка в каждой области ----
  void _meander(LoopBoard b, bool Function(List<int>) add) {
    final g = b.grid;
    final given = rule.given(b);
    final v = List.filled(g.size, 0);
    final all = b.regionCells.values.toList();
    final fills = [for (final r in all) _fills(g, r, given)];
    final order = [for (var i = 0; i < all.length; i++) i]
      ..sort((a, z) => fills[a].length - fills[z].length);
    var open = true;
    bool clash(List<int> r) => r.any((c) {
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final x = c % g.w + dx, y = c ~/ g.w + dy;
          if (dx == 0 && dy == 0 || x < 0 || y < 0 || x >= g.w || y >= g.h) {
            continue;
          }
          if (v[y * g.w + x] == v[c]) return true;
        }
      }
      return false;
    });
    void go(int i) {
      _tick();
      if (!open) return;
      if (i == order.length) {
        open = add(v);
        return;
      }
      final r = all[order[i]];
      for (final path in fills[order[i]]) {
        for (final (n, c) in path.indexed) {
          v[c] = n + 1;
        }
        if (!clash(r)) go(i + 1);
        for (final c in r) {
          v[c] = 0;
        }
        if (!open) return;
      }
    }

    go(0);
  }

  List<List<int>> _fills(LoopGrid g, List<int> region, Map<int, int> given) {
    final found = <List<int>>[];
    void go(List<int> path) {
      _tick();
      final want = given[path.last];
      if (want != null && want != path.length) return;
      if (path.length == region.length) {
        found.add([...path]);
        return;
      }
      for (final n in g.neighbours(path.last)) {
        if (region.contains(n) && !path.contains(n)) go([...path, n]);
      }
    }

    for (final c in region) {
      go([c]);
    }
    return found;
  }

  // ---- Черты ----
  void _dashes(LoopBoard b, bool Function(List<int>) add) {
    final g = b.grid;
    final v = List.filled(g.size, 0);
    final need = <String, int>{for (final c in b.clues) b.regions[c.at]: c.n};
    var open = true;
    void go(int c) {
      _tick();
      if (!open) return;
      if (c == g.size) {
        open = add(v);
        return;
      }
      for (final dash in const [1, 2]) {
        v[c] = dash;
        final row = c % g.w, line = c ~/ g.w;
        final run =
            dash == 2 && row > 1 && v[c - 1] == 2 && v[c - 2] == 2 ||
            dash == 1 && line > 1 && v[c - g.w] == 1 && v[c - 2 * g.w] == 1;
        var fits = !run;
        if (fits && need[b.regions[c]] != null) {
          final r = b.regionCells[b.regions[c]]!;
          final a = r.where((x) => v[x] == 1).length,
              z = r.where((x) => v[x] == 2).length;
          final n = need[b.regions[c]]!;
          fits = a <= n && z <= n && (a + z < r.length || max(a, z) == n);
        }
        if (fits) go(c + 1);
      }
      v[c] = 0;
    }

    go(0);
  }

  // ---- Диагонали ----
  void _slashes(LoopBoard b, bool Function(List<int>) add) {
    final g = b.grid;
    final v = List.filled(g.size, 0);
    final w = g.w + 1;
    final degree = List.filled(w * (g.h + 1), 0);
    var open = true;
    void go(int c) {
      _tick();
      if (!open) return;
      if (c == g.size) {
        open = add(v);
        return;
      }
      final corner = c ~/ g.w * w + c % g.w;
      for (final slash in b.blocked.contains(c) ? const [0] : const [0, 1, 2]) {
        final ends = slash == 0
            ? const <int>[]
            : slash == 1
            ? [corner + 1, corner + w]
            : [corner, corner + w + 1];
        for (final e in ends) {
          degree[e]++;
        }
        v[c] = slash;
        // Верхний левый узел клетки больше никто не тронет.
        final closed = c % g.w > 0 && c >= g.w && degree[corner] == 1;
        if (!closed) go(c + 1);
        for (final e in ends) {
          degree[e]--;
        }
      }
      v[c] = 0;
    }

    go(0);
  }

  // ---- Пентамино ----
  static final _placed =
      <String, List<({List<int> cells, String shape, Set<int> halo})>>{};

  List<({List<int> cells, String shape, Set<int> halo})> _pentominoes(
    int w,
    int h,
  ) => _placed['$w $h'] ??= () {
    final g = LoopGrid(w, h);
    final seen = <String>{};
    final out = <({List<int> cells, String shape, Set<int> halo})>[];
    void grow(List<int> r) {
      final key = ([...r]..sort()).join(' ');
      if (!seen.add(key)) return;
      if (r.length == 5) {
        out.add((
          cells: [...r]..sort(),
          shape: freeShape(g, r),
          halo: {
            for (final c in r)
              for (var dy = -1; dy <= 1; dy++)
                for (var dx = -1; dx <= 1; dx++)
                  if (c % w + dx >= 0 &&
                      c % w + dx < w &&
                      c ~/ w + dy >= 0 &&
                      c ~/ w + dy < h)
                    c + dy * w + dx,
          },
        ));
        return;
      }
      for (final c in r) {
        for (final n in g.neighbours(c)) {
          if (!r.contains(n)) grow([...r, n]);
        }
      }
    }

    for (var c = 0; c < g.size; c++) {
      grow([c]);
    }
    return out;
  }();

  /// Наборы из [count] фигур, которые не касаются друг друга и не повторяются.
  void _packs(
    int w,
    int h,
    int least,
    int most,
    Set<int> clear,
    bool Function(List<int> v) visit,
  ) {
    final all = [
      for (final p in _pentominoes(w, h))
        if (!p.cells.any(clear.contains)) p,
    ];
    final v = List.filled(w * h, 0);
    var open = true;
    void go(int from, int count, Set<int> halo, List<String> shapes) {
      _tick();
      if (count >= least) open = visit(v);
      if (count == most || !open) return;
      for (var i = from; i < all.length && open; i++) {
        final p = all[i];
        if (shapes.contains(p.shape) || p.cells.any(halo.contains)) continue;
        for (final c in p.cells) {
          v[c] = 1;
        }
        go(i + 1, count + 1, {...halo, ...p.halo}, [...shapes, p.shape]);
        for (final c in p.cells) {
          v[c] = 0;
        }
      }
    }

    go(0, 0, const {}, const []);
  }

  void _pentopia(LoopBoard b, bool Function(List<int>) add) => _packs(
    b.grid.w,
    b.grid.h,
    b.number,
    b.number,
    {for (final c in b.clues) c.at},
    (v) =>
        !b.clues.every((c) => nearestShade(rule, b, v, c.at) == c.text) ||
        add(v),
  );

  void _quads(LoopBoard b, bool Function(List<int>) add) {
    final g = b.grid;
    final q = g.w ~/ 2;
    int cell(int k, int i) =>
        (k >= 2 ? q : 0) * g.w + i ~/ q * g.w + (k.isOdd ? q : 0) + i % q;
    final small = LoopBoard(w: q, h: q);
    final options = [
      for (var k = 0; k < 4; k++)
        () {
          final clues = <int, String>{
            for (final c in b.clues)
              if (quadrant(g, c.at) == k)
                [for (var i = 0; i < q * q; i++) cell(k, i)].indexOf(c.at):
                    c.text,
          };
          final list = <List<int>>[];
          _packs(q, q, 0, 2, clues.keys.toSet(), (v) {
            if (clues.entries.every(
              (e) =>
                  nearestShade(CellRule.pentopia, small, v, e.key) == e.value,
            )) {
              list.add([...v]);
            }
            return true;
          });
          return list;
        }(),
    ];
    String side(List<int> v, String way) => [
      for (var i = 0; i < q; i++)
        v[switch (way) {
          'l' => i * q,
          'r' => i * q + q - 1,
          'u' => i,
          _ => (q - 1) * q + i,
        }],
    ].join();
    final right = <String, List<List<int>>>{},
        below = <String, List<List<int>>>{},
        last = <String, List<List<int>>>{};
    for (final v in options[1]) {
      (right[side(v, 'l')] ??= []).add(v);
    }
    for (final v in options[2]) {
      (below[side(v, 'u')] ??= []).add(v);
    }
    for (final v in options[3]) {
      (last['${side(v, 'l')} ${side(v, 'u')}'] ??= []).add(v);
    }
    for (final a in options[0]) {
      for (final c in below[side(a, 'd')] ?? const <List<int>>[]) {
        for (final z in right[side(a, 'r')] ?? const <List<int>>[]) {
          _tick();
          for (final d
              in last['${side(c, 'r')} ${side(z, 'd')}'] ??
                  const <List<int>>[]) {
            final v = List.filled(g.size, 0);
            for (final (k, part) in [a, z, c, d].indexed) {
              for (var i = 0; i < part.length; i++) {
                v[cell(k, i)] = part[i];
              }
            }
            if (v.where((x) => x == 1).length != b.number * 5) continue;
            if (!add(v)) return;
          }
        }
      }
    }
  }

  // ---- Уголки в чёрном ----
  void _kabe(LoopBoard b, bool Function(List<int>) add) {
    final g = b.grid;
    final white = {for (final c in b.clues) c.at};
    final v = List.filled(g.size, 0);
    var open = true;
    void go(int c) {
      _tick();
      if (!open) return;
      if (c == g.size) {
        open = add(v);
        return;
      }
      for (final dark in const [1, 0]) {
        if (dark == 1 && white.contains(c)) continue;
        v[c] = dark;
        final block =
            c % g.w > 0 &&
            c >= g.w &&
            v[c - 1] == dark &&
            v[c - g.w] == dark &&
            v[c - g.w - 1] == dark;
        if (block || dark == 0 && !_thin(g, v, c)) continue;
        // Верхняя клетка с уже известными соседями не бывает одинокой.
        if (c >= g.w && v[c - g.w] == 0 && !_grown(g, v, c - g.w)) continue;
        go(c + 1);
      }
      v[c] = 0;
    }

    go(0);
  }

  /// Белый кусок до клетки [c] ещё может стать уголком.
  bool _thin(LoopGrid g, List<int> v, int c) {
    final r = _white(g, v, c, c);
    if (r.length < 3) return true;
    var turns = 0;
    for (final x in r) {
      final near = g.neighbours(x).where(r.contains).toList();
      if (near.length > 2) return false;
      if (near.length == 2 && (near[0] - x).abs() != (near[1] - x).abs()) {
        turns++;
      }
    }
    return turns <= 1;
  }

  /// Кусок, которому больше некуда расти, обязан быть уголком.
  bool _grown(LoopGrid g, List<int> v, int at) {
    final last = at + g.w;
    final r = _white(g, v, at, last);
    if (r.any((x) => g.neighbours(x).any((n) => n > last))) return true;
    return cornerOf(g, r) != null;
  }

  List<int> _white(LoopGrid g, List<int> v, int at, int last) {
    final r = [at];
    for (var i = 0; i < r.length; i++) {
      for (final n in g.neighbours(r[i])) {
        if (n <= last && v[n] == 0 && !r.contains(n)) r.add(n);
      }
    }
    return r;
  }

  // ---- Сочинение ----
  String? carve(LoopGrid g, int low, int high) {
    final owner = List.filled(g.size, -1);
    final size = <int>[];
    for (final seed in List.generate(g.size, (i) => i)..shuffle(rng)) {
      if (owner[seed] >= 0) continue;
      final id = size.length;
      final r = [seed];
      owner[seed] = id;
      final want = low + rng.nextInt(high - low + 1);
      for (var tries = 0; tries < 40 && r.length < want; tries++) {
        final n = pick(g.neighbours(pick(r)).toList());
        if (owner[n] < 0) {
          owner[n] = id;
          r.add(n);
        }
      }
      size.add(r.length);
    }
    for (var c = 0; c < g.size; c++) {
      final id = owner[c];
      if (size[id] >= low) continue;
      final hosts = [
        for (final n in g.neighbours(c))
          if (owner[n] != id && size[owner[n]] < high + 1) owner[n],
      ];
      if (hosts.isEmpty) return null;
      final host = pick(hosts);
      owner[c] = host;
      size[id]--;
      size[host]++;
    }
    final names = <int, String>{};
    return owner
        .map((i) => names[i] ??= String.fromCharCode(65 + names.length))
        .join();
  }

  LoopBoard? attempt(int w, int h, double keep) {
    _budget = 1500000;
    final g = LoopGrid(w, h);
    LoopBoard make(
      List<LoopClue> clues,
      List<int> v, {
      String regions = '',
      Set<int> blocked = const {},
      int number = 0,
    }) => LoopBoard(
      w: w,
      h: h,
      regions: regions,
      blocked: blocked,
      clues: clues..sort((a, z) => a.at.compareTo(z.at)),
      words: [v.join('.')],
      number: number,
    );
    LoopBoard? trim(LoopBoard b, {bool Function(LoopClue)? must}) {
      if (solutions(b).length != 1) return null;
      for (final clue in [...b.clues]..shuffle(rng)) {
        if (rng.nextDouble() < keep || (must?.call(clue) ?? false)) continue;
        final less = b.copyWith(
          clues: b.clues.where((c) => c != clue).toList(),
        );
        if (solutions(less).length == 1) b = less;
      }
      return b;
    }

    switch (rule) {
      case CellRule.hidato || CellRule.knightHidato:
        final v = _randomChain(g);
        if (v == null) return null;
        // Первое и последнее числа остаются: с них начинают счёт.
        return trim(
          make([
            for (var c = 0; c < g.size; c++) LoopClue('giv', c, n: v[c]),
          ], v),
          must: (c) => c.n == 1 || c.n == g.size,
        );
      case CellRule.mathPath:
        final v = _randomChain(g);
        final regions = carve(g, 2, 3);
        if (v == null || regions == null) return null;
        final plain = LoopBoard(w: w, h: h, regions: regions);
        final clues = <LoopClue>[];
        for (final r in plain.regionCells.values) {
          final results = mathResults([for (final c in r) v[c]])
              .where((x) => x.$1 >= 0 && x.$1 < 200)
              .toList();
          final (n, op) = pick(results);
          clues.add(
            LoopClue(
              'op',
              r.first,
              n: n,
              text: rng.nextDouble() < .5 + keep ? op : '',
            ),
          );
        }
        final inner = [for (var c = 0; c < g.size; c++) c]..shuffle(rng);
        clues.addAll(
          inner.take(g.size ~/ 3).map((c) => LoopClue('giv', c, n: v[c])),
        );
        return trim(
          make(clues, v, regions: regions),
          must: (c) => c.kind == 'op' || c.n == 1,
        );
      case CellRule.meandering:
        final regions = carve(g, 3, 6);
        if (regions == null) return null;
        final found = <List<int>>[];
        try {
          _budget = 200000;
          _meander(LoopBoard(w: w, h: h, regions: regions), (v) {
            found.add([...v]);
            return found.length < 1 + rng.nextInt(12);
          });
        } on TooDeep {
          // Хватит и того, что нашлось.
        }
        if (found.isEmpty) return null;
        final v = found.last;
        return trim(
          make(
            [for (var c = 0; c < g.size; c++) LoopClue('giv', c, n: v[c])],
            v,
            regions: regions,
          ),
        );
      case CellRule.juosan:
        final regions = carve(g, 2, 6);
        if (regions == null) return null;
        final v = List.filled(g.size, 0);
        // В области одно направление заметно преобладает: число тогда говорит больше.
        final most = <String, int>{
          for (final r in regions.split('')) r: 1 + rng.nextInt(2),
        };
        for (var c = 0; c < g.size; c++) {
          final want = rng.nextDouble() < .82
              ? most[regions[c]]!
              : 3 - most[regions[c]]!;
          final turn = c % g.w > 1 && v[c - 1] == 2 && v[c - 2] == 2;
          final flat = c ~/ g.w > 1 && v[c - g.w] == 1 && v[c - 2 * g.w] == 1;
          if (turn && flat) return null;
          v[c] = turn
              ? 1
              : flat
              ? 2
              : want;
        }
        final plain = LoopBoard(w: w, h: h, regions: regions);
        final clues = [
          for (final r in plain.regionCells.values)
            LoopClue(
              'cnt',
              r.first,
              n: max(
                r.where((c) => v[c] == 1).length,
                r.where((c) => v[c] == 2).length,
              ),
            ),
        ];
        return trim(make(clues, v, regions: regions));
      case CellRule.slashPack:
        final v = List.filled(g.size, 0);
        // Чертим ломаные от края до края и оставляем их, если концы сошлись.
        for (var k = 0; k < 1 + g.size ~/ 6; k++) {
          var x = rng.nextInt(g.w), y = 0;
          var right = rng.nextBool();
          final line = <int, int>{};
          while (x >= 0 && x < g.w && y >= 0 && y < g.h) {
            line[y * g.w + x] = right ? 2 : 1;
            y++;
            if (right) {
              x++;
            } else {
              x--;
            }
            if (rng.nextDouble() < .35) {
              right = !right;
              if (right) {
                x++;
              } else {
                x--;
              }
            }
          }
          if (line.keys.any((c) => v[c] != 0)) continue;
          line.forEach((c, s) => v[c] = s);
        }
        final regions = slashRegions(g, v);
        if (regions.length < 2) return null;
        final whole = [
          for (final r in regions)
            r.where((c) => v[c] == 0).toList()..shuffle(rng),
        ];
        final most = whole.map((r) => r.length).reduce(min);
        if (most < 2) return null;
        final top = min(5, most);
        // Чем меньше пустых клеток, тем меньше чужих решений.
        if (whole.length * top * 2 < g.size) return null;
        final clues = [
          for (final r in whole)
            for (var n = 1; n <= top; n++) LoopClue('num', r[n - 1], n: n),
        ];
        final b = make(clues, v, blocked: {for (final c in clues) c.at});
        return solutions(b).length == 1 ? b : null;
      case CellRule.pentopia:
        final count = g.size <= 25 ? 2 : 2 + rng.nextInt(2);
        final all = [..._pentominoes(w, h)]..shuffle(rng);
        final v = List.filled(g.size, 0);
        final halo = <int>{};
        final shapes = <String>[];
        for (final p in all) {
          if (shapes.length == count) break;
          if (shapes.contains(p.shape) || p.cells.any(halo.contains)) continue;
          for (final c in p.cells) {
            v[c] = 1;
          }
          halo.addAll(p.halo);
          shapes.add(p.shape);
        }
        if (shapes.length < count) return null;
        final plain = LoopBoard(w: w, h: h);
        final spots = [
          for (var c = 0; c < g.size; c++)
            if (v[c] == 0 && nearestShade(rule, plain, v, c).isNotEmpty) c,
        ]..shuffle(rng);
        return trim(
          make(
            [
              for (final c in spots.take(g.size ~/ 3))
                LoopClue('arr', c, text: nearestShade(rule, plain, v, c)),
            ],
            v,
            number: count,
          ),
        );
      case CellRule.quadPentopia:
        final q = w ~/ 2;
        final options = <List<int>>[];
        _packs(q, q, 1, 2, const {}, (v) {
          options.add([...v]);
          return true;
        });
        int at(int k, int i) =>
            (k >= 2 ? q : 0) * w + i ~/ q * w + (k.isOdd ? q : 0) + i % q;
        final v = List.filled(g.size, 0);
        final a = pick(options);
        final right = options
            .where(
              (o) =>
                  [for (var i = 0; i < q; i++) o[i * q] == a[i * q + q - 1]]
                      .every((x) => x),
            )
            .toList();
        final below = options
            .where(
              (o) =>
                  [for (var i = 0; i < q; i++) o[i] == a[(q - 1) * q + i]]
                      .every((x) => x),
            )
            .toList();
        if (right.isEmpty || below.isEmpty) return null;
        final z = pick(right), c = pick(below);
        final last = options
            .where(
              (o) => [
                for (var i = 0; i < q; i++)
                  o[i * q] == c[i * q + q - 1] && o[i] == z[(q - 1) * q + i],
              ].every((x) => x),
            )
            .toList();
        if (last.isEmpty) return null;
        for (final (k, part) in [a, z, c, pick(last)].indexed) {
          for (var i = 0; i < part.length; i++) {
            v[at(k, i)] = part[i];
          }
        }
        final plain = LoopBoard(w: w, h: h);
        final spots = [
          for (var x = 0; x < g.size; x++)
            if (v[x] == 0 && nearestShade(rule, plain, v, x).isNotEmpty) x,
        ]..shuffle(rng);
        return trim(
          make(
            [
              for (final x in spots.take(g.size ~/ 3))
                LoopClue('arr', x, text: nearestShade(rule, plain, v, x)),
            ],
            v,
            number: v.where((x) => x == 1).length ~/ 5,
          ),
        );
      case CellRule.sashikabe:
        final v = List.filled(g.size, 1);
        for (var tries = 0; tries < 80; tries++) {
          final corner = rng.nextInt(g.size);
          final up = g.ray(corner, rng.nextBool() ? loopUp : loopDown).toList();
          final side = g
              .ray(corner, rng.nextBool() ? loopLeft : loopRight)
              .toList();
          if (up.isEmpty || side.isEmpty) continue;
          final r = [
            corner,
            ...up.take(1 + rng.nextInt(min(3, up.length))),
            ...side.take(1 + rng.nextInt(min(3, side.length))),
          ];
          if (r.any((c) => v[c] == 0 || g.neighbours(c).any((n) => v[n] == 0))) {
            continue;
          }
          for (final c in r) {
            v[c] = 0;
          }
        }
        final plain = make([], v);
        if (!rule.isSolved(plain, WorldState(cells: v))) return null;
        final clues = <LoopClue>[];
        final left = {
          for (var c = 0; c < g.size; c++)
            if (v[c] == 0) c,
        };
        while (left.isNotEmpty) {
          final r = _white(g, v, left.first, g.size);
          left.removeAll(r);
          final corner = cornerOf(g, r)!;
          clues.add(LoopClue('round', corner, n: r.length));
          for (final c in r) {
            final near = g.neighbours(c).where(r.contains).toList();
            if (near.length != 1) continue;
            final way = const [
              'u',
              'r',
              'd',
              'l',
            ].firstWhere((w) => g.step(c, sideOf(w)) == near.single);
            clues.add(LoopClue('arrow', c, text: way));
          }
        }
        return trim(make(clues, v));
    }
  }
}

void main(List<String> args) {
  final seed = args.length > 1 ? int.parse(args[1]) : 20261230;
  final rules = args.first == 'all'
      ? CellRule.values
      : [
          for (final name in args.first.split(','))
            CellRule.values.byName(name),
        ];
  final out = Directory('tools/world_loops')..createSync(recursive: true);
  for (final rule in rules) {
    final clock = Stopwatch()..start();
    final sizes = switch (rule) {
      CellRule.knightHidato => const [
        (4, 3),
        (4, 3),
        (4, 3),
        (4, 5),
        (4, 5),
        (5, 5),
        (5, 5),
        (6, 5),
        (6, 5),
        (6, 6),
        (6, 6),
      ],
      CellRule.mathPath => const [
        (3, 3),
        (3, 3),
        (3, 3),
        (3, 3),
        (4, 3),
        (4, 3),
        (4, 3),
        (4, 4),
        (4, 4),
        (4, 4),
        (4, 4),
      ],
      CellRule.pentopia => const [
        (5, 5),
        (5, 5),
        (5, 5),
        (6, 6),
        (6, 6),
        (6, 6),
        (6, 6),
        (7, 6),
        (7, 6),
        (7, 7),
        (7, 7),
      ],
      CellRule.quadPentopia => const [
        (8, 8),
        (8, 8),
        (8, 8),
        (8, 8),
        (8, 8),
        (8, 8),
        (8, 8),
        (8, 8),
        (10, 10),
        (10, 10),
        (10, 10),
      ],
      CellRule.sashikabe => const [
        (4, 4),
        (4, 4),
        (4, 4),
        (5, 4),
        (5, 5),
        (5, 5),
        (5, 5),
        (6, 5),
        (6, 5),
        (6, 6),
        (6, 6),
      ],
      _ => const [
        (4, 4),
        (4, 4),
        (4, 4),
        (5, 4),
        (5, 5),
        (5, 5),
        (5, 5),
        (6, 5),
        (6, 5),
        (6, 6),
        (6, 6),
      ],
    };
    final gen = Gen(rule, seed + rule.index);
    final rows = <String>[];
    for (final (level, (w, h)) in sizes.indexed) {
      final keep = max(0.0, .45 - level * .05);
      LoopBoard? best;
      for (
        var tries = 0;
        tries < 300000 && clock.elapsed.inSeconds < 10 * (level + 1);
        tries++
      ) {
        try {
          best = gen.attempt(w, h, keep);
        } on TooDeep {
          best = null;
        }
        if (best != null && !rows.contains(best.encode())) break;
        best = null;
      }
      if (best == null) {
        stderr.writeln('  ${rule.name}: уровень $level ($w×$h) не найден');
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
