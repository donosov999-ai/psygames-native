import 'mode.dart';
import 'model.dart';
import 'regions.dart' show cornerOf, freeShape;

/// Режимы, где меняют сами клетки: ставят числа, черты или закраску.
enum CellRule implements WorldMode {
  hidato('WW-135', 'hidato', 'Hidato', WorldInk.numbers),
  knightHidato('WW-157', 'knight-hidato', 'KnightHidato', WorldInk.numbers),
  mathPath('WW-180', 'math-path', 'MathPath', WorldInk.numbers),
  meandering('WW-185', 'meandering-numbers', 'Meandering', WorldInk.numbers),
  juosan('WW-010', 'juosan', 'Juosan', WorldInk.dashes),
  slashPack('WW-260', 'slash-pack', 'SlashPack', WorldInk.slashes),
  pentopia('WW-214', 'pentopia', 'Pentopia', WorldInk.shade),
  quadPentopia('WW-225', 'quad-pentopia', 'QuadPentopia', WorldInk.shade),
  sashikabe('WW-242', 'sashikabe', 'Sashikabe', WorldInk.shade);

  const CellRule(this.ww, this.slug, this._key, this.ink);
  @override
  final String ww, slug;
  final String _key;
  @override
  final WorldInk ink;

  @override
  String get route => '/games/world-$slug';
  @override
  String get gameId => 'world_${slug.replaceAll('-', '_')}';
  @override
  String get titleKey => 'worldCell$_key';
  @override
  String get ruleKey => 'worldCell${_key}Rules';
  @override
  bool get dots => false;

  /// Числа одного пути по всему полю, а не по областям.
  bool get chain => this == hidato || this == knightHidato || this == mathPath;

  @override
  String get cueKey => switch (this) {
    hidato || knightHidato || mathPath || meandering => 'worldCellCueNumber',
    juosan => 'worldCellCueDash',
    slashPack => 'worldCellCueSlash',
    _ => 'worldCellCueShade',
  };

  Map<int, int> given(LoopBoard b) => {
    if (ink == WorldInk.numbers)
      for (final c in b.clues)
        if (c.kind == 'giv') c.at: c.n,
  };

  @override
  WorldState start(LoopBoard b) {
    final cells = List.filled(b.grid.size, 0);
    given(b).forEach((at, n) => cells[at] = n);
    return WorldState(cells: cells);
  }

  @override
  WorldState answer(LoopBoard b) =>
      WorldState(cells: b.words.first.split('.').map(int.parse).toList());

  /// Клетки, где ход невозможен.
  bool fixed(LoopBoard b, int cell) =>
      b.blocked.contains(cell) ||
      b.clues.any(
        (c) =>
            c.at == cell &&
            const {'giv', 'num', 'arr', 'round', 'arrow'}.contains(c.kind),
      );

  bool near(LoopGrid g, int a, int z) {
    final dx = (a % g.w - z % g.w).abs(), dy = (a ~/ g.w - z ~/ g.w).abs();
    return this == knightHidato
        ? dx * dy == 2
        : this == meandering
        ? dx + dy == 1
        : dx <= 1 && dy <= 1 && a != z;
  }

  /// Наибольшее число, которое может стоять в клетке.
  int most(LoopBoard b, int cell) =>
      chain ? _last(b) : b.regionCells[b.regions[cell]]!.length;

  int _last(LoopBoard b) => b.grid.size - b.blocked.length;

  @override
  bool isReady(LoopBoard b, WorldState s) => switch (ink) {
    WorldInk.numbers || WorldInk.dashes => [
      for (var c = 0; c < b.grid.size; c++)
        if (!b.blocked.contains(c)) s.cells[c],
    ].every((v) => v != 0),
    WorldInk.slashes =>
      s.cells.any((v) => v != 0) &&
          _looseEnds(b.grid, s.cells).isEmpty &&
          (_slashShort(b, s.cells) || brokenCells(b, s).isEmpty),
    _ when this == sashikabe =>
      _whites(b, s.cells).every((r) => cornerOf(b.grid, r) != null) &&
          _blacks(b, s.cells).length == 1 &&
          // Уголок, который ещё можно укоротить до верного, — не ошибка.
          (brokenClues(b, s).isEmpty || !_trimmable(b, s)),
    _ => () {
      final figures = _blacks(b, s.cells);
      return figures.length == b.number && figures.every((f) => f.length == 5);
    }(),
  };

  @override
  bool isSolved(LoopBoard b, WorldState s) =>
      isReady(b, s) && brokenCells(b, s).isEmpty && brokenClues(b, s).isEmpty;

  @override
  List<int> brokenClues(LoopBoard b, WorldState s) {
    bool holds(LoopClue c) {
      switch (c.kind) {
        case 'cnt': // Дзюосан: черт какого-то направления ровно столько.
          final r = b.regionCells[b.regions[c.at]]!;
          final across = r.where((x) => s.cells[x] == 1).length;
          final down = r.where((x) => s.cells[x] == 2).length;
          return (across > down ? across : down) == c.n;
        case 'op':
          final values = [
            for (final x in b.regionCells[b.regions[c.at]]!) s.cells[x],
          ];
          return mathResults(values)
              .any((r) => r.$1 == c.n && (c.text.isEmpty || r.$2 == c.text));
        case 'arr':
          return nearestShade(this, b, s.cells, c.at) == c.text;
        case 'round' || 'arrow':
          final r = _whites(
            b,
            s.cells,
          ).firstWhere((r) => r.contains(c.at), orElse: () => const []);
          final corner = r.isEmpty ? null : cornerOf(b.grid, r);
          if (corner == null) return false;
          if (c.kind == 'round') {
            return c.at == corner && (c.n < 0 || c.n == r.length);
          }
          final next = b.grid.neighbours(c.at).where(r.contains);
          return c.at != corner &&
              next.length == 1 &&
              b.grid.step(c.at, sideOf(c.text)) == next.single;
        default:
          return true;
      }
    }

    return [
      for (var i = 0; i < b.clues.length; i++)
        if (!holds(b.clues[i])) i,
    ];
  }

  @override
  Set<int> brokenCells(LoopBoard b, WorldState s) {
    final g = b.grid;
    final v = s.cells;
    final bad = <int>{};
    switch (this) {
      case hidato || knightHidato || mathPath:
        final at = <int, int>{};
        for (var c = 0; c < g.size; c++) {
          if (v[c] == 0) continue;
          if (v[c] > _last(b) || at.containsKey(v[c])) bad.add(c);
          at[v[c]] = c;
        }
        at.forEach((n, c) {
          final next = at[n + 1];
          if (next != null && !near(g, c, next)) bad.addAll([c, next]);
        });
      case meandering:
        for (final r in b.regionCells.values) {
          final at = <int, int>{};
          for (final c in r) {
            if (v[c] == 0) continue;
            if (at.containsKey(v[c])) bad.addAll([c, at[v[c]]!]);
            at[v[c]] = c;
          }
          at.forEach((n, c) {
            final next = at[n + 1];
            if (next != null && !near(g, c, next)) bad.addAll([c, next]);
          });
        }
        for (var c = 0; c < g.size; c++) {
          for (var z = c + 1; z < g.size; z++) {
            final dx = (c % g.w - z % g.w).abs(), dy = z ~/ g.w - c ~/ g.w;
            if (dx <= 1 && dy <= 1 && v[c] != 0 && v[c] == v[z]) {
              bad.addAll([c, z]);
            }
          }
        }
      case juosan:
        for (var c = 0; c < g.size; c++) {
          for (final (side, dash) in const [(loopRight, 2), (loopDown, 1)]) {
            final one = g.step(c, side);
            final two = one < 0 ? -1 : g.step(one, side);
            if (two >= 0 && v[c] == dash && v[one] == dash && v[two] == dash) {
              bad.addAll([c, one, two]);
            }
          }
        }
      case slashPack:
        final top = b.clues.map((c) => c.n).reduce((a, z) => a > z ? a : z);
        final numbers = {for (final c in b.clues) c.at: c.n};
        for (final region in slashRegions(g, v)) {
          final own = [
            for (final c in region)
              ?numbers[c],
          ]..sort();
          var whole = own.length == top;
          for (var i = 0; whole && i < top; i++) {
            whole = own[i] == i + 1;
          }
          if (!whole) bad.addAll(region.where(numbers.containsKey));
        }
        // Область вовсе без чисел показать не на чем, кроме её черт.
        if (bad.isEmpty &&
            slashRegions(g, v).any((r) => !r.any(numbers.containsKey))) {
          bad.addAll([
            for (var c = 0; c < g.size; c++)
              if (v[c] != 0) c,
          ]);
        }
      case pentopia || quadPentopia:
        bad.addAll(_pentominoClash(b, v));
      case sashikabe:
        for (var c = 0; c < g.size; c++) {
          if (c % g.w + 1 >= g.w || c ~/ g.w + 1 >= g.h) continue;
          final block = [c, c + 1, c + g.w, c + g.w + 1];
          if (block.every((x) => v[x] == 1)) bad.addAll(block);
        }
        for (final r in _whites(b, v)) {
          if (cornerOf(g, r) == null) bad.addAll(r);
        }
        final dark = _blacks(b, v);
        if (dark.length > 1) {
          dark.sort((a, z) => z.length - a.length);
          bad.addAll(dark.skip(1).expand((r) => r));
        }
    }
    return bad;
  }

  bool _trimmable(LoopBoard b, WorldState s) {
    final wrong = {for (final i in brokenClues(b, s)) b.clues[i].at};
    return _whites(b, s.cells).any((r) {
      final own = b.clues.where((c) => r.contains(c.at)).toList();
      if (!own.any((c) => wrong.contains(c.at))) return false;
      return own.every((c) => c.kind != 'round' || c.n < 0 || r.length > c.n);
    });
  }

  /// Есть часть, где числа не хватает: новые черты её только раздробят.
  /// Лишние числа — ещё не ошибка, часть можно разделить дальше.
  bool _slashShort(LoopBoard b, List<int> v) {
    final top = b.clues.map((c) => c.n).reduce((a, z) => a > z ? a : z);
    final numbers = {for (final c in b.clues) c.at: c.n};
    return slashRegions(
      b.grid,
      v,
    ).any((r) => {for (final c in r) ?numbers[c]}.length < top);
  }

  Set<int> _pentominoClash(LoopBoard b, List<int> v) {
    final g = b.grid;
    final bad = <int>{};
    final figures = _blacks(b, v);
    final owner = <int, int>{
      for (final (i, f) in figures.indexed)
        for (final c in f) c: i,
    };
    int zone(int c) => this == pentopia ? 0 : quadrant(g, c);
    final shapes = <String, int>{};
    for (final (i, f) in figures.indexed) {
      if (f.length != 5) bad.addAll(f);
      final key = '${zone(f.first)} ${freeShape(g, f)}';
      if (shapes[key] case final j?) bad.addAll([...f, ...figures[j]]);
      shapes[key] = i;
    }
    for (final c in owner.keys) {
      for (final z in owner.keys) {
        if (owner[c] == owner[z] || zone(c) != zone(z)) continue;
        if ((c % g.w - z % g.w).abs() <= 1 && (c ~/ g.w - z ~/ g.w).abs() <= 1) {
          bad.addAll([c, z]);
        }
      }
    }
    if (this == quadPentopia) {
      final q = g.w ~/ 2;
      for (var i = 0; i < g.w; i++) {
        for (final (a, z) in [
          (i * g.w + q - 1, i * g.w + q),
          ((q - 1) * g.w + i, q * g.w + i),
        ]) {
          if (v[a] != v[z]) bad.addAll([a, z]);
        }
      }
    }
    return bad;
  }

  /// Закрашенные фигуры; у четырёх полей фигура не переходит через разрез.
  List<List<int>> _blacks(LoopBoard b, List<int> v) =>
      _areas(b, (c) => v[c] == 1);
  List<List<int>> _whites(LoopBoard b, List<int> v) =>
      _areas(b, (c) => v[c] != 1);

  List<List<int>> _areas(LoopBoard b, bool Function(int) inside) {
    final g = b.grid;
    final seen = <int>{};
    final found = <List<int>>[];
    for (var c = 0; c < g.size; c++) {
      if (!inside(c) || !seen.add(c)) continue;
      final r = [c];
      for (var i = 0; i < r.length; i++) {
        for (final n in g.neighbours(r[i])) {
          if (!inside(n)) continue;
          if (this == quadPentopia && quadrant(g, n) != quadrant(g, r[i])) {
            continue;
          }
          if (seen.add(n)) r.add(n);
        }
      }
      found.add(r..sort());
    }
    return found;
  }

  @override
  (WorldState, bool)? drag(
    LoopBoard b,
    WorldState s,
    int from,
    int to,
    bool? draw,
  ) {
    if (ink != WorldInk.shade) return null;
    final paint = draw ?? s.cells[from] == 0;
    var next = s;
    for (final c in [from, to]) {
      if (!fixed(b, c)) next = next.withCell(c, paint ? 1 : 0);
    }
    return (next, paint);
  }

  @override
  (WorldState, int?)? tap(LoopBoard b, WorldState s, int cell, int? picked) {
    if (b.blocked.contains(cell)) return (s, picked);
    final now = s.cells[cell];
    if (fixed(b, cell)) return (s, ink == WorldInk.numbers ? null : picked);
    // Число набирают на клавишах, нажатие только выбирает клетку.
    if (ink == WorldInk.numbers) return (s, cell);
    final top = ink == WorldInk.shade ? 1 : 2;
    return (s.withCell(cell, now == top ? 0 : now + 1), null);
  }

  @override
  List<WorldState Function(WorldState)> steps(LoopBoard b) {
    final want = answer(b).cells, from = start(b).cells;
    final order = [
      for (var c = 0; c < want.length; c++)
        if (want[c] != from[c]) c,
    ];
    if (chain) order.sort((a, z) => want[a] - want[z]);
    return [for (final c in order) (s) => s.withCell(c, want[c])];
  }

  @override
  WorldState hint(LoopBoard b, WorldState s) {
    final want = answer(b).cells;
    for (var c = 0; c < want.length; c++) {
      if (s.cells[c] != 0 && s.cells[c] != want[c]) {
        return s.withCell(c, want[c]);
      }
    }
    for (final step in steps(b)) {
      final next = step(s);
      if (!next.same(s)) return next;
    }
    return s;
  }
}

int quadrant(LoopGrid g, int c) =>
    (c % g.w >= g.w ~/ 2 ? 1 : 0) + (c ~/ g.w >= g.h ~/ 2 ? 2 : 0);

/// Что даёт область при каждом из четырёх действий, если считать с большего.
List<(int, String)> mathResults(List<int> values) {
  if (values.length < 2 || values.contains(0)) return const [];
  final v = [...values]..sort((a, z) => z - a);
  var quotient = v.first;
  var whole = true;
  for (final n in v.skip(1)) {
    whole = whole && quotient % n == 0;
    if (whole) quotient ~/= n;
  }
  return [
    (v.fold(0, (a, z) => a + z), '+'),
    (v.skip(1).fold(v.first, (a, z) => a - z), '−'),
    (v.fold(1, (a, z) => a * z), '×'),
    if (whole) (quotient, '÷'),
  ];
}

/// Стороны, где закраска ближе всего к клетке со стрелками.
String nearestShade(CellRule rule, LoopBoard b, List<int> v, int cell) {
  final g = b.grid;
  final away = <String, int>{};
  for (final way in const ['u', 'r', 'd', 'l']) {
    var n = 0;
    for (final c in g.ray(cell, sideOf(way))) {
      if (rule == CellRule.quadPentopia && quadrant(g, c) != quadrant(g, cell)) {
        break;
      }
      n++;
      if (v[c] == 1) {
        away[way] = n;
        break;
      }
    }
  }
  if (away.isEmpty) return '';
  final best = away.values.reduce((a, z) => a < z ? a : z);
  return away.keys.where((way) => away[way] == best).join();
}

/// Вершины, где черта обрывается внутри поля.
Set<int> _looseEnds(LoopGrid g, List<int> v) {
  final w = g.w + 1;
  final degree = List.filled(w * (g.h + 1), 0);
  for (var c = 0; c < g.size; c++) {
    final corner = c ~/ g.w * w + c % g.w;
    if (v[c] == 1) {
      degree[corner + 1]++;
      degree[corner + w]++;
    } else if (v[c] == 2) {
      degree[corner]++;
      degree[corner + w + 1]++;
    }
  }
  return {
    for (var i = 0; i < degree.length; i++)
      if (degree[i] == 1 &&
          i % w > 0 &&
          i % w < g.w &&
          i ~/ w > 0 &&
          i ~/ w < g.h)
        i,
  };
}

/// Области между диагоналями: клетка с чертой делится на две половины.
/// Возвращаются клетки каждой области; разрезанная входит в обе.
List<Set<int>> slashRegions(LoopGrid g, List<int> v) {
  // Половины клетки: 0 — левая, 1 — правая; целая клетка держит обе вместе.
  final group = List.generate(g.size * 2, (i) => i);
  int root(int x) => group[x] == x ? x : group[x] = root(group[x]);
  int half(int c, int side) {
    if (v[c] == 0) return c * 2;
    final right =
        side == loopRight ||
        side == loopUp && v[c] == 2 ||
        side == loopDown && v[c] == 1;
    return c * 2 + (right ? 1 : 0);
  }

  for (var c = 0; c < g.size; c++) {
    if (v[c] == 0) group[root(c * 2)] = root(c * 2 + 1);
    for (final side in const [loopRight, loopDown]) {
      final n = g.step(c, side);
      if (n >= 0) {
        group[root(half(c, side))] = root(half(n, loopOpposite(side)));
      }
    }
  }
  final found = <int, Set<int>>{};
  for (var i = 0; i < group.length; i++) {
    (found[root(i)] ??= {}).add(i ~/ 2);
  }
  return found.values.toList();
}
