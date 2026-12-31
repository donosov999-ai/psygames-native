part of 'mix.dart';

/// Одно условие. Значение 0 — «ещё не решено»; ложь — только когда условие
/// уже не спасти. [scope] — номера величин: клетки, затем скрытые.
final class MixLaw {
  const MixLaw(this.scope, this.holds, {this.clue = -1, this.show});
  final List<int> scope;
  final bool Function(List<int> v) holds;
  final int clue;
  final List<int>? show;
}

const mixWays = {
  'u': (0, -1), 'r': (1, 0), 'd': (0, 1), 'l': (-1, 0), //
  'a': (1, -1), 'b': (1, 1), 'c': (-1, 1), 'e': (-1, -1),
};
const mixHexWays = ['l', 'e', 'a', 'r', 'b', 'c'];

/// Сосед шестиугольника: нечётные ряды сдвинуты вправо на полклетки.
int hexStep(LoopGrid g, int c, String way) {
  final x = c % g.w, y = c ~/ g.w, odd = y.isOdd;
  final (nx, ny) = switch (way) {
    'l' => (x - 1, y),
    'r' => (x + 1, y),
    'e' => (odd ? x : x - 1, y - 1),
    'a' => (odd ? x + 1 : x, y - 1),
    'c' => (odd ? x : x - 1, y + 1),
    _ => (odd ? x + 1 : x, y + 1),
  };
  return nx < 0 || ny < 0 || nx >= g.w || ny >= g.h ? -1 : ny * g.w + nx;
}

/// Треугольник смотрит вершиной вверх.
bool triUp(LoopGrid g, int c) => (c % g.w + c ~/ g.w).isEven;

/// Сосед треугольника: по ряду и через основание.
int triStep(LoopGrid g, int c, String way) {
  final x = c % g.w, y = c ~/ g.w, up = triUp(g, c);
  final (nx, ny) = switch (way) {
    'l' => (x - 1, y),
    'r' => (x + 1, y),
    'u' when !up => (x, y - 1),
    'd' when up => (x, y + 1),
    _ => (-1, -1),
  };
  return nx < 0 || ny < 0 || nx >= g.w || ny >= g.h ? -1 : ny * g.w + nx;
}

/// Судья: сетка, условия и перебор скрытых величин.
final class MixJudge {
  MixJudge(this.rule, this.b)
    : g = b.grid,
      w = b.grid.w,
      n = b.grid.size,
      inside = [for (var c = 0; c < b.grid.size; c++) !b.blocked.contains(c)] {
    cells = [
      for (var c = 0; c < n; c++)
        if (inside[c]) c,
    ];
    near = [
      for (var c = 0; c < n; c++)
        !inside[c]
            ? const []
            : [
                for (final way
                    in rule.hex ? mixHexWays : const ['u', 'r', 'd', 'l'])
                  if (step(c, way) case final x when x >= 0 && inside[x]) x,
              ],
    ];
    around = [
      for (var c = 0; c < n; c++)
        [
          for (final way in const ['e', 'u', 'a', 'r', 'b', 'd', 'c', 'l'])
            if (step(c, way) case final x) x >= 0 && inside[x] ? x : -1,
        ],
    ];
    squares = [
      if (!rule.hex && !rule.tri)
        for (final c in cells)
          if ([c, _on(c, 'r'), _on(c, 'd'), _on(c, 'b')] case final q
              when !q.contains(-1))
            q,
    ];
    regions = b.regionCells.values.toList();
    owner = List.filled(n, -1);
    for (final (i, r) in regions.indexed) {
      for (final c in r) {
        owner[c] = i;
      }
    }
    fixed = List.filled(n, 0);
    clueAt = List.filled(n, -1);
    domain = [
      for (var c = 0; c < n; c++)
        [
          if (inside[c])
            for (var k = 1; k <= rule.most(b, c); k++) k,
        ],
    ];
    for (final (i, c) in b.clues.indexed) {
      if (c.kind == 'giv') fixed[c.at] = c.n;
      if (c.at >= n || c.kind == 'dot' || c.kind == 'mid') continue;
      // Данная клетка не заслоняет настоящую подсказку на том же месте.
      if (c.kind != 'giv' || clueAt[c.at] < 0) clueAt[c.at] = i;
    }
    laws = [];
    _write();
    for (var c = 0; c < n; c++) {
      if (fixed[c] > 0) domain[c] = [fixed[c]];
      if (domain[c].length == 1 && inside[c]) fixed[c] = domain[c].first;
    }
    touching = List.generate(domain.length, (_) => []);
    wide = [];
    for (final law in laws) {
      if (law.scope.length > 64) {
        wide.add(law);
      } else {
        for (final x in law.scope) {
          touching[x].add(law);
        }
      }
    }
  }

  final MixRule rule;
  final LoopBoard b;
  final LoopGrid g;
  final int w, n;
  final List<bool> inside;
  late final List<int> cells, owner, clueAt;
  late final List<List<int>> near, around, squares, regions;

  /// Клетка с данным значением; скрытые величины идут в [domain] после клеток.
  late final List<int> fixed;
  late final List<List<int>> domain;
  late final List<MixLaw> laws, wide;
  late final List<List<MixLaw>> touching;

  int step(int c, String way) {
    if (rule.hex) return hexStep(g, c, way);
    if (rule.tri) return triStep(g, c, way);
    final (dx, dy) = mixWays[way]!;
    var x = c % w + dx;
    final y = c ~/ w + dy;
    if (rule.ring) x = (x + w) % w;
    return x < 0 || y < 0 || x >= w || y >= g.h ? -1 : y * w + x;
  }

  int _on(int c, String way) {
    final x = step(c, way);
    return x >= 0 && inside[x] ? x : -1;
  }

  /// Клетки луча до стены или края; [through] — стены не мешают.
  List<int> ray(int c, String way, {bool through = false}) {
    final out = <int>[];
    for (
      var x = step(c, way);
      x >= 0 && out.length < w + g.h;
      x = step(x, way)
    ) {
      if (inside[x]) {
        out.add(x);
      } else if (!through) {
        break;
      }
    }
    return out;
  }

  int hide(int top) {
    domain.add([for (var k = 1; k <= top; k++) k]);
    return domain.length - 1;
  }

  void law(
    List<int> scope,
    bool Function(List<int> v) holds, {
    int clue = -1,
    List<int>? show,
  }) => laws.add(MixLaw(scope, holds, clue: clue, show: show));

  List<List<int>> parts(
    List<int> v,
    bool Function(int value) take, {
    bool corners = false,
    Iterable<int>? among,
  }) {
    final seen = List.filled(n, among != null);
    if (among != null) {
      for (final c in among) {
        seen[c] = false;
      }
    }
    final found = <List<int>>[];
    for (final c in among ?? cells) {
      if (seen[c] || !take(v[c])) continue;
      seen[c] = true;
      final part = [c];
      for (var i = 0; i < part.length; i++) {
        for (final x in corners ? around[part[i]] : near[part[i]]) {
          if (x < 0 || seen[x] || !take(v[x])) continue;
          seen[x] = true;
          part.add(x);
        }
      }
      found.add(part);
    }
    return found;
  }

  Set<int> flood(int from, bool Function(int cell) take) {
    final seen = {from};
    final queue = [from];
    while (queue.isNotEmpty) {
      for (final x in near[queue.removeLast()]) {
        if (take(x) && seen.add(x)) queue.add(x);
      }
    }
    return seen;
  }

  /// Все величины решены верно: скрытые подбираются перебором.
  bool solves(List<int> state) {
    final v = [...state, for (var i = n; i < domain.length; i++) 0];
    return _hidden(v, n);
  }

  bool _hidden(List<int> v, int at) {
    if (at == n) {
      // Условия без скрытых величин отсекают перебор сразу.
      if (!laws.every((l) => l.holds(v))) return false;
    }
    if (at == domain.length) return true;
    for (final x in domain[at]) {
      v[at] = x;
      if (laws.every((l) => l.scope.contains(at) ? l.holds(v) : true) &&
          _hidden(v, at + 1)) {
        return true;
      }
    }
    v[at] = 0;
    return false;
  }

  late final List<int> _secret = () {
    final v = [
      ...rule._whole(b, rule.answer(b).cells),
      for (var i = n; i < domain.length; i++) 0,
    ];
    _hidden(v, n);
    return v.sublist(n);
  }();

  /// Клетки и подсказки, которым ход противоречит.
  (Set<int>, Set<int>) explain(List<int> state) {
    final badCells = <int>{}, badClues = <int>{};
    void look(List<int> hidden) {
      final v = [...state, ...hidden];
      for (final l in laws) {
        if (l.holds(v)) continue;
        if (l.clue >= 0) badClues.add(l.clue);
        if (l.clue < 0 || l.show != null) {
          badCells.addAll(
            (l.show ?? (l.scope.length > 12 ? const <int>[] : l.scope)).where(
              (c) => c < n && inside[c] && state[c] != 0,
            ),
          );
        }
      }
    }

    look(List.filled(domain.length - n, 0));
    if (badCells.isEmpty &&
        badClues.isEmpty &&
        domain.length > n &&
        !state.asMap().entries.any((e) => inside[e.key] && e.value == 0)) {
      look(_secret);
    }
    return (badCells, badClues);
  }
}

/// Перебор с отсечением: до [limit] разных ответов.
final class MixSolver {
  MixSolver(this.j, {this.steps = 4000, this.pick});
  final MixJudge j;
  int steps;

  /// Порядок значений и клеток для случайного ответа.
  final int Function(int max)? pick;
  final found = <String, List<int>>{};

  /// null — не уложились в шаги.
  List<List<int>>? run(int limit) {
    final v = List.filled(j.domain.length, 0);
    final dom = [for (final d in j.domain) d];
    for (var x = 0; x < v.length; x++) {
      if (x < j.n && !j.inside[x]) continue;
      if (dom[x].length == 1) v[x] = dom[x].single;
    }
    if (!j.laws.every((l) => l.holds(v))) return [];
    final all = {
      for (var x = 0; x < v.length; x++)
        if (v[x] == 0 && (x >= j.n || j.inside[x])) x,
    };
    _go(v, dom, all, limit);
    return steps < 0 && found.length < limit ? null : found.values.toList();
  }

  bool _fits(List<int> v, int x, int value, {bool all = true}) {
    v[x] = value;
    var good = true;
    for (final l in j.touching[x]) {
      if (!l.holds(v)) {
        good = false;
        break;
      }
    }
    if (good && all) {
      for (final l in j.wide) {
        if (!l.holds(v)) {
          good = false;
          break;
        }
      }
    }
    v[x] = 0;
    return good;
  }

  bool _go(List<int> v, List<List<int>> dom, Set<int> dirty, int limit) {
    final open = <int>{
      for (var x = 0; x < v.length; x++)
        if (v[x] == 0 && (x >= j.n || j.inside[x])) x,
    };
    var todo = dirty;
    while (true) {
      var changed = false;
      final next = <int>{};
      for (final x in open.toList()) {
        if (!todo.contains(x) || v[x] != 0) continue;
        final can = [
          for (final k in dom[x])
            if (_fits(v, x, k)) k,
        ];
        if (can.isEmpty) return true;
        if (can.length < dom[x].length) dom[x] = can;
        if (can.length == 1) {
          v[x] = can.single;
          open.remove(x);
          changed = true;
          for (final l in j.touching[x]) {
            next.addAll(l.scope);
          }
        }
      }
      if (!changed) break;
      // Общие условия могли сработать где угодно.
      todo = j.wide.isEmpty ? next : open;
    }
    if (open.isEmpty) {
      found[v.sublist(0, j.n).join('.')] = v.sublist(0, j.n);
      return found.length < limit;
    }
    if (--steps < 0) return false;
    var at = -1;
    final turn = pick;
    for (final x in open) {
      if (at < 0 ||
          dom[x].length < dom[at].length ||
          turn != null && dom[x].length == dom[at].length && turn(4) == 0) {
        at = x;
      }
    }
    final order = [...dom[at]];
    if (turn != null) {
      for (var i = order.length - 1; i > 0; i--) {
        final k = turn(i + 1);
        final t = order[i];
        order[i] = order[k];
        order[k] = t;
      }
    }
    for (final k in order) {
      final nv = [...v]..[at] = k;
      if (!j.touching[at].every((l) => l.holds(nv))) continue;
      final nd = [...dom]..[at] = [k];
      if (!_go(nv, nd, {...open}, limit)) {
        return false;
      }
    }
    return true;
  }
}

/// Середина клетки и размер поля в сторонах клетки.
(double, double) mixCentre(MixRule rule, LoopGrid g, int c) {
  final x = c % g.w, y = c ~/ g.w;
  if (rule.tri) return ((x + 1) / 2, (y + (triUp(g, c) ? 2 : 1) / 3) * _hexRow);
  return rule.hex
      ? (x + (y.isOdd ? 1.0 : .5), y * _hexRow + _hexHalf)
      : (x + .5 + mixRim(rule), y + .5);
}

const _hexRow = .8660254, _hexHalf = .5773503;

(double, double) mixExtent(MixRule rule, LoopGrid g) => rule.hex
    ? (g.w + .5, (g.h - 1) * _hexRow + 2 * _hexHalf)
    : rule.tri
    ? ((g.w + 1) / 2, g.h * _hexRow)
    : (g.w + 2 * mixRim(rule), g.h.toDouble());

/// Поле за склеенным краем: там стрелки «строка идёт дальше».
double mixRim(MixRule rule) => rule.ring ? .4 : 0;

/// Углы клетки от её середины и сторона, на которую смотрит каждое ребро.
const mixSquare = [
  ('u', -.5, -.5), ('r', .5, -.5), ('d', .5, .5), ('l', -.5, .5), //
];
const mixTriUp = [
  ('r', 0.0, -_hexHalf), ('d', .5, _hexHalf / 2), ('l', -.5, _hexHalf / 2), //
];
const mixTriDown = [
  ('u', -.5, -_hexHalf / 2), ('r', .5, -_hexHalf / 2), ('l', 0.0, _hexHalf), //
];
const mixHexagon = [
  ('a', 0.0, -_hexHalf), ('r', .5, -_hexHalf / 2), ('b', .5, _hexHalf / 2), //
  ('c', 0.0, _hexHalf), ('l', -.5, _hexHalf / 2), ('e', -.5, -_hexHalf / 2),
];

/// Ряды треугольников в трёх направлениях; пустая середина их не рвёт.
List<List<int>> triLanes(LoopGrid g) {
  final out = List.generate(3, (_) => <int, List<int>>{});
  for (var c = 0; c < g.size; c++) {
    final x = (c % g.w - g.w ~/ 2) / 2;
    final y = c ~/ g.w + (triUp(g, c) ? 2 : 1) / 3 - g.h / 2;
    for (final (k, at) in [
      c ~/ g.w,
      (x + y / 2).floor(),
      (x - y / 2).floor(),
    ].indexed) {
      (out[k][at] ??= []).add(c);
    }
  }
  return [for (final way in out) ...way.values];
}

/// Звезда из шести треугольников по девять клеток: рядов восемь, столбцов
/// тринадцать, в середине пустой шестиугольник. Строка — запись областей.
String starRegions(LoopGrid g) {
  final out = StringBuffer();
  for (var c = 0; c < g.size; c++) {
    final x = (c % g.w - g.w ~/ 2) / 2;
    final y = -(c ~/ g.w + (triUp(g, c) ? 2 : 1) / 3 - g.h / 2) * _hexRow;
    var name = '.';
    for (var k = 0; k < 6; k++) {
      final a = (120 - 60 * k) * pi / 180;
      final px = x - 2 * cos(a), py = y - 2 * sin(a);
      // Чётные треугольники стоят вершиной вверх, нечётные — вниз.
      final s = k.isEven ? 1 : -1;
      if ([90, 210, 330].every((d) {
        final n = (d + 180) * pi / 180;
        return px * cos(n) + py * s * sin(n) < _hexRow;
      })) {
        name = 'ABCDEF'[k];
      }
    }
    out.write(name);
  }
  return out.toString();
}
