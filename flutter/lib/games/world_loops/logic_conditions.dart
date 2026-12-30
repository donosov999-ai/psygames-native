part of 'logic.dart';

const logicWays = {
  'u': (0, -1), 'r': (1, 0), 'd': (0, 1), 'l': (-1, 0), //
  'a': (1, -1), 'b': (1, 1), 'c': (-1, 1), 'e': (-1, -1),
};

/// Подходит ли к подсказке «Тапы» готовый круг с группами [got].
/// [n] — сколько чисел подсказки действует («Два из трёх»).
bool wallFits(LogicRule rule, List<int> want, List<int> got, int n) {
  String same(Iterable<int> x) => ([...x]..sort()).join('.');
  final real = same(got);
  switch (rule) {
    case LogicRule.knapp:
      // Каждое число сдвинуто на один; ставшее нулём пропадает.
      for (var bits = 0; bits < 1 << want.length; bits++) {
        final moved = [
          for (final (i, x) in want.indexed) x + (bits >> i & 1) * 2 - 1,
        ];
        if (same(moved.where((x) => x != 0)) == real) return true;
      }
      return false;
    case LogicRule.elimination:
      for (var i = 0; i < want.length; i++) {
        if (same([...want]..removeAt(i)) == real) return true;
      }
      return false;
    case LogicRule.tapaPossible:
      if (got.length != n) return false;
      final left = [...want];
      return got.every(left.remove);
    case LogicRule.falseTapa:
      return got.isNotEmpty &&
          got.length != want.length &&
          !got.any(want.contains);
    default:
      return same(want) == (got.isEmpty ? '0' : real);
  }
}

/// Форма куска без учёта поворота и отражения.
String shapeOf(Iterable<int> cells, int w) {
  final at = [for (final c in cells) (c % w, c ~/ w)];
  final all = <String>[];
  for (var turn = 0; turn < 8; turn++) {
    final moved = [
      for (final (x, y) in at)
        switch (turn) {
          0 => (x, y),
          1 => (-x, y),
          2 => (x, -y),
          3 => (-x, -y),
          4 => (y, x),
          5 => (-y, x),
          6 => (y, -x),
          _ => (-y, -x),
        },
    ];
    final left = moved.map((p) => p.$1).reduce((a, z) => a < z ? a : z);
    final top = moved.map((p) => p.$2).reduce((a, z) => a < z ? a : z);
    all.add(
      ([for (final (x, y) in moved) '${x - left}:${y - top}']..sort()).join(' '),
    );
  }
  return (all..sort()).first;
}

/// Правила второй партии. Клетка со значением 0 может стать любой, поэтому
/// отказ даётся, только когда исправить поле уже нельзя.
extension LogicConditions on LogicJudge {
  Iterable<int> _ray(int c, String way, {bool walls = false}) sync* {
    final (dx, dy) = logicWays[way]!;
    for (var k = 1; ; k++) {
      final x = c % w + dx * k, y = c ~/ w + dy * k;
      if (x < 0 || y < 0 || x >= w || y >= g.h) return;
      final z = y * w + x;
      if (!inside[z]) {
        if (walls) return;
        continue;
      }
      yield z;
    }
  }

  /// Наименьшее и наибольшее возможное число предметов среди клеток.
  (int, int) _span(Iterable<int> cells) {
    var low = 0, high = 0;
    for (final c in cells) {
      if (v[c] == 1) low++;
      if (v[c] != 2) high++;
    }
    return (low, high);
  }

  (int, int) _along(int at, String way) {
    if (rule == LogicRule.arrowsTapa) return _span(_ray(at, way));
    var low = 0, high = 0;
    for (final c in _ray(at, way)) {
      if (v[c] == rule.blank) continue;
      high++;
      if (v[c] != 0) low++;
    }
    return (low, high);
  }

  (int, int) _crossed(int at) =>
      _span([for (final way in const ['u', 'r', 'd', 'l']) ..._ray(at, way)]);

  (int, int) _beside(int at) =>
      _span(g.neighbours(at).where((x) => inside[x]));

  /// Клетки, которые видит лампа из [c]: до стены в каждую сторону.
  Iterable<int> lit(int c) => [
    for (final way in const ['u', 'r', 'd', 'l']) ..._ray(c, way, walls: true),
  ];

  /// Прямоугольник вокруг куска одного цвета, в котором лежит [c].
  List<int> _box(int c) => _around(_flood(c, (x) => v[x] == v[c]));

  List<int> _around(Iterable<int> cells) {
    var left = w, top = g.h, right = 0, down = 0;
    for (final c in cells) {
      final x = c % w, y = c ~/ w;
      if (x < left) left = x;
      if (x > right) right = x;
      if (y < top) top = y;
      if (y > down) down = y;
    }
    return [
      for (var y = top; y <= down; y++)
        for (var x = left; x <= right; x++) y * w + x,
    ];
  }

  void _wallMore() {
    switch (rule) {
      case LogicRule.noSquares:
        _noSquare(2);
      case LogicRule.whitePento:
        for (final p in _parts((c) => v[c] == 2 && clueAt[c] < 0)) {
          if (p.length > 5 && _fail(p)) return;
        }
        for (final p in _parts((c) => v[c] != 1 && clueAt[c] < 0)) {
          if (p.length < 5 && p.any((c) => v[c] == 2) && _fail(p)) return;
        }
      case LogicRule.tapaIslands:
        for (final p in _parts((c) => v[c] == 2)) {
          final own = p.where((c) => clueAt[c] >= 0).toList();
          if (own.length > 1 && _fail(own)) return;
          if (own.length != 1) continue;
          final i = clueAt[own.first], text = b.clues[i].text;
          if (text == '?') continue;
          final most = _flood(own.first, (x) => v[x] != 1).length;
          final fits = text.split('.').map(int.parse);
          if (!fits.any((n) => p.length <= n && n <= most) && _fail(p, i)) {
            return;
          }
        }
      default:
        break;
    }
  }

  void _more() {
    switch (rule) {
      case LogicRule.aqre:
        if (_oneArea(1)) return;
        for (var c = 0; c < n; c++) {
          if (v[c] == 0) continue;
          for (final (dx, dy) in const [(1, 0), (0, 1)]) {
            final run = [
              for (var k = 0; k < 4; k++) _shift(c, dx * k, dy * k),
            ];
            if (run.contains(-1) || run.any((x) => v[x] != v[c])) continue;
            if (_fail(run)) return;
          }
        }
      case LogicRule.lits:
        if (_noSquare(1) || _oneArea(1)) return;
        final shapes = List.filled(regions.length, '');
        for (final (i, r) in regions.indexed) {
          final dark = r.where((c) => v[c] == 1).toList();
          final open = r.where((c) => v[c] != 2).toSet();
          if ((dark.length > 4 || open.length < 4) && _fail(dark)) return;
          if (dark.isEmpty) continue;
          final reach = _flood(dark.first, open.contains);
          if ((reach.length < 4 || !dark.every(reach.contains)) &&
              _fail(dark)) {
            return;
          }
          if (dark.length == 4) shapes[i] = shapeOf(dark, w);
        }
        for (var c = 0; c < n; c++) {
          if (v[c] != 1) continue;
          for (final x in near[c]) {
            if (x < c || v[x] != 1 || owner[x] == owner[c]) continue;
            final one = shapes[owner[c]];
            if (one.isEmpty || one != shapes[owner[x]]) continue;
            if (_fail([c, x])) return;
          }
        }
      case LogicRule.singularCave:
        if (_oneArea(2) || _toEdge(1) || b.clues.isEmpty) return;
        final only = b.clues.first.n;
        for (var c = 0; c < n; c++) {
          // Без числа — значит, клетка видит другое количество.
          if (v[c] != 2 || clueAt[c] >= 0 || _view(c, 2) != only) continue;
          if (_view(c, 0) == only && _fail([c])) return;
        }
      case LogicRule.mochikoro:
        if (_noSquare(1) || _oneArea(2, corners: true)) return;
        for (final p in _parts((c) => v[c] == 2)) {
          final box = _around(p);
          final spoiled = box.where((c) => v[c] == 1);
          if (spoiled.isNotEmpty && _fail(spoiled)) return;
          final own = box.where((c) => clueAt[c] >= 0);
          if (own.length > 1 && _fail(own)) return;
        }
      case LogicRule.squareChain:
        _squares();
      case LogicRule.archipelago:
        if (_apart(1) || _oneArea(2)) return;
        for (var c = 0; c < n; c++) {
          if (v[c] != 2 || !inside[c] || near[c].any((x) => v[x] != 2)) continue;
          // Море не распалось бы без этой клетки — значит, здесь есть место.
          final reach = _flood(near[c].first, (x) => v[x] == 2 && x != c);
          if (near[c].every(reach.contains) && _fail([c])) return;
        }
      case LogicRule.quietHitori:
        if (_apart(1) || _oneArea(2) || b.clues.isEmpty) return;
        for (final line in [...rows, ...columns]) {
          for (final (i, a) in line.indexed) {
            if (v[a] != 2) continue;
            for (final z in line.skip(i + 1)) {
              if (v[z] != 2) continue;
              final gap = b.clues[clueAt[a]].n - b.clues[clueAt[z]].n;
              if (gap.abs() < 2 && _fail([a, z])) return;
            }
          }
        }
      case LogicRule.totalAkari || LogicRule.singularAkari:
        for (var c = 0; c < n; c++) {
          if (!inside[c]) continue;
          final seen = lit(c);
          if (v[c] == 1) {
            final other = seen.where((x) => v[x] == 1);
            if (other.isNotEmpty && _fail([c, ...other])) return;
          } else if (v[c] == 2 && seen.every((x) => v[x] == 2)) {
            if (_fail([c])) return;
          }
        }
        if (rule == LogicRule.totalAkari || b.clues.isEmpty) return;
        for (final c in b.blocked) {
          final (low, high) = _beside(c);
          if (clueAt[c] < 0 && low == high && low == b.clues.first.n) {
            if (_fail(g.neighbours(c).where((x) => v[x] == 1))) return;
          }
        }
      case LogicRule.lighthouses:
        for (var c = 0; c < n; c++) {
          if (v[c] != 1) continue;
          final close = [
            for (final (dx, dy) in LogicJudge._ring)
              if ((c % w + dx, c ~/ w + dy) case (final x, final y)
                  when x >= 0 && y >= 0 && x < w && y < g.h)
                y * w + x,
          ];
          final bad = close.where((x) => !inside[x] || v[x] == 1);
          if (bad.isNotEmpty && _fail([c, ...bad.where((x) => inside[x])])) {
            return;
          }
        }
      case LogicRule.dosun:
        for (final r in regions) {
          for (final kind in const [1, 2]) {
            final own = r.where((c) => v[c] == kind);
            if (own.length > 1 && _fail(own)) return;
            if (own.isEmpty && !r.any((c) => v[c] == 0) && _fail(r)) return;
          }
        }
        for (var c = 0; c < n; c++) {
          if (v[c] != 1 && v[c] != 2) continue;
          final x = _shift(c, 0, v[c] == 1 ? 1 : -1);
          if (x >= 0 && v[x] != 0 && v[x] != v[c] && _fail([c])) return;
        }
      case LogicRule.go:
        for (final (i, c) in b.clues.indexed) {
          final color = v[c.at], want = int.parse(c.text);
          final own = _flood(c.at, (x) => v[x] == color);
          final wide = _flood(c.at, (x) => v[x] == color || v[x] == 0);
          int rim(Set<int> set) => {
            for (final x in set) ...near[x].where((z) => v[z] == 3 - color),
          }.length;
          final open = wide.where((x) => v[x] == 0).length;
          final closed = own.length == wide.length;
          final low = rim(own), high = closed ? low : rim(wide) + open;
          if ((want < low || want > high) && _fail(own, i)) return;
        }
      case LogicRule.xSandwich:
        for (final line in [...rows, ...columns]) {
          for (var k = 1; k <= line.length ~/ 2; k++) {
            final own = line.where((c) => v[c] == k);
            if (own.length > 2 && _fail(own)) return;
          }
        }
      case LogicRule.singularTowers:
        if (_noTwins()) return;
        final only = b.clues.isEmpty ? 0 : b.clues.first.n;
        for (final (i, line) in columns.indexed) {
          final (top, down) = (i + 1, (g.h - 1) * w + i + 1);
          if (_towers(line, top, only) || _towers(line.reversed, down, only)) {
            return;
          }
        }
        for (final (i, line) in rows.indexed) {
          final (left, right) = ((i + 1) * w, (i + 2) * w - 1);
          if (_towers(line, left, only) ||
              _towers(line.reversed, right, only)) {
            return;
          }
        }
      case LogicRule.pointNumbers:
        if (_noTwins()) return;
        final top = rule.most(b, 0);
        for (final line in [...rows, ...columns]) {
          final empty = line.where((c) => v[c] == rule.blank);
          if (empty.length > line.length - top && _fail(line)) return;
        }
      default:
        break;
    }
  }

  /// Одно число не стоит в ряду дважды.
  bool _noTwins() {
    for (final line in [...rows, ...columns]) {
      final at = <int, int>{};
      for (final c in line) {
        if (v[c] == 0 || v[c] == rule.blank) continue;
        if (at[v[c]] case final x? when _fail([c, x])) return true;
        at[v[c]] = c;
      }
    }
    return false;
  }

  /// Сколько домов видно с края. Нет числа — видно не [only].
  bool _towers(Iterable<int> line, int from, int only) {
    if (only == 0) return false;
    var top = 0, seen = 0;
    for (final c in line) {
      if (v[c] == 0) {
        // Самый высокий ещё впереди, поэтому виден хотя бы один новый.
        return clueAt[from] >= 0 && seen >= only && _fail(line, clueAt[from]);
      }
      if (v[c] > top) {
        top = v[c];
        seen++;
      }
      if (top == line.length) break;
    }
    return (seen == only) != (clueAt[from] >= 0) && _fail(line, clueAt[from]);
  }

  void _squares() {
    if (_oneArea(1, corners: true)) return;
    final side = List.filled(n, 0); // У готовых квадратов — длина стороны.
    for (final p in _parts((c) => v[c] == 1)) {
      final box = _around(p);
      final spoiled = box.where((c) => v[c] == 2);
      if (spoiled.isNotEmpty && _fail(p)) return;
      if (p.any((c) => near[c].any((x) => v[x] == 0))) continue;
      final wide = box.last % w - box.first % w + 1;
      if ((box.length != p.length || wide * wide != p.length) && _fail(p)) {
        return;
      }
      for (final c in p) {
        side[c] = wide;
      }
      final corner = {
        'e': _shift(box.first, -1, -1),
        'a': _shift(box.first, wide, -1),
        'c': _shift(box.last, -wide, 1),
        'b': _shift(box.last, 1, 1),
      };
      for (final c in p.where((c) => clueAt[c] >= 0)) {
        final text = b.clues[clueAt[c]].text;
        for (final MapEntry(key: way, value: x) in corner.entries) {
          final want = text.contains(way);
          final got = x >= 0 && v[x] == 1, open = x >= 0 && v[x] == 0;
          if (!open && want != got && _fail(p, clueAt[c])) return;
        }
      }
    }
    for (var c = 0; c < n; c++) {
      if (side[c] == 0) continue;
      for (final (dx, dy) in const [(1, 1), (-1, 1)]) {
        final x = _shift(c, dx, dy);
        if (x < 0 || side[x] != side[c]) continue;
        // Наискосок внутри самого квадрата — та же фигура.
        if (v[_shift(c, dx, 0)] == 1) continue;
        if (_fail([c, x])) return;
      }
    }
  }
}
