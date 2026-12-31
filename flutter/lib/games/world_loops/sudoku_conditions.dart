part of 'sudoku_rules.dart';

/// Все подсказки одного рода: номер в списке и сама подсказка.
typedef _Mark = (int index, LoopClue clue);

/// Шаги по направлению: u, r, d, l и косые a (вверх-вправо), b (вниз-вправо),
/// c (вниз-влево), e (вверх-влево).
const sudokuWays = {
  'u': (0, -1), 'r': (1, 0), 'd': (0, 1), 'l': (-1, 0), //
  'a': (1, -1), 'b': (1, 1), 'c': (-1, 1), 'e': (-1, -1),
};

/// Условия второй партии. Ноль — пустая клетка: отказ даём только тогда, когда
/// дополнить поле уже нельзя.
extension SudokuConditions on SudokuJudge {
  /// Девять клеток ряда от подсказки за краем.
  List<int> own(int at) => at < w
      ? [for (var y = 0; y < 9; y++) _cell(at - from, y)]
      : [for (var x = 0; x < 9; x++) _cell(x, at ~/ w - from)];

  List<int> ray(int c, String way) {
    final (dx, dy) = sudokuWays[way]!;
    final (x, y) = _at(c);
    final out = <int>[];
    for (var k = 1; k < 9; k++) {
      final a = x + dx * k, z = y + dy * k;
      if (a < 0 || z < 0 || a > 8 || z > 8) break;
      out.add(_cell(a, z));
    }
    return out;
  }

  /// Четвёрка вокруг угла: слева сверху, справа сверху, слева снизу, справа снизу.
  List<int> four(int c) => [c, c + 1, c + w, c + w + 1];

  Iterable<_Mark> _of(String kind) sync* {
    for (final (i, c) in b.clues.indexed) {
      if (c.kind == kind) yield (i, c);
    }
  }

  Iterable<int> get _corners => inner.where((c) {
    final (x, y) = _at(c);
    return x < 8 && y < 8;
  });

  List<List<int>> get _diagonals => [
    [for (var k = 0; k < 9; k++) _cell(k, k)],
    [for (var k = 0; k < 9; k++) _cell(8 - k, k)],
  ];

  void _more() {
    _heads();
    if (rule.isHundred) _hundred();
    switch (rule) {
      case SudokuRule.pole:
        for (var k = 0; k < 9; k++) {
          for (final line in [
            [for (var i = 0; i < 9; i++) _cell(i, k)],
            [for (var i = 0; i < 9; i++) _cell(k, i)],
          ]) {
            for (var i = 1; i < 9; i++) {
              _pair(line[0], line[i], (a, z) => (a == i + 1) == (z == 1));
            }
          }
        }
      case SudokuRule.antiDiagonal || SudokuRule.hundredDiagonal:
        for (final d in _diagonals) {
          _check(d, (v) => _kinds(d, v, 3));
        }
      case SudokuRule.multiDiagonal:
        for (final (i, c) in _of('diag')) {
          _differ(SudokuJudge.path(c.text), i);
        }
      case SudokuRule.queen:
        for (final d in _slopes()) {
          for (final (k, a) in d.indexed) {
            for (final z in d.skip(k + 1)) {
              _pair(a, z, (p, q) => p != 9 || q != 9);
            }
          }
        }
      case SudokuRule.disguisedQueen:
        final all = _slopes();
        _check([...inner], (v) {
          var spoiled = 0;
          for (final d in all) {
            var seen = 0;
            for (final c in d) {
              final bit = 1 << v[c] & 0x3fe;
              spoiled |= seen & bit;
              seen |= bit;
            }
          }
          return spoiled != 0x3fe;
        });
      case SudokuRule.antiWindoku:
        for (final (x, y) in const [(1, 1), (5, 1), (1, 5), (5, 5)]) {
          final box = [
            for (var k = 0; k < 9; k++) _cell(x + k % 3, y + k ~/ 3),
          ];
          _check(box, (v) => _kinds(box, v, 4));
        }
      case SudokuRule.labyrinth:
        _check([...inner], (v) {
          bool open(int c) => v[c] == 0 || v[c].isOdd;
          final last = _cell(8, 8), first = _cell(0, 0);
          if (!open(first)) return false;
          final seen = {first}, queue = [first];
          while (queue.isNotEmpty) {
            final c = queue.removeLast();
            if (c == last) return true;
            for (final z in b.grid.neighbours(c)) {
              if (open(z) && seen.add(z)) queue.add(z);
            }
          }
          return false;
        });
      case SudokuRule.ticTacToe:
        for (var y = 0; y < 9; y += 3) {
          for (var x = 0; x < 9; x += 3) {
            for (final line in const [
              [0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], //
              [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6],
            ]) {
              final t = [for (final k in line) _cell(x + k % 3, y + k ~/ 3)];
              _check(t, (v) {
                return t.any((c) => v[c] == 0) ||
                    t.map((c) => v[c].isOdd).toSet().length == 2;
              });
            }
          }
        }
      case SudokuRule.fractal:
        for (final a in inner) {
          final (x, y) = _at(a);
          for (var k = 1; k < 3; k++) {
            if (x % 3 + k < 3) {
              _pair(a, _cell(x + k, y), (p, q) => (p - 1) ~/ 3 != (q - 1) ~/ 3);
            }
            if (y % 3 + k < 3) {
              _pair(a, _cell(x, y + k), (p, q) => (p - 1) ~/ 3 != (q - 1) ~/ 3);
            }
          }
        }
      case SudokuRule.touchy:
        for (final c in inner) {
          final near = [...b.grid.neighbours(c)];
          _check([c, ...near], (v) {
            return v[c] == 0 ||
                near.any((z) => v[z] == 0 || (v[z] - v[c]).abs() == 1);
          });
        }
      case SudokuRule.topBottom:
        // Девять цифр на девять строк: каждый шаг — ровно на строку ниже.
        bool chain(List<int> v, int Function(int row) digit) {
          var reach = 0x1ff;
          for (var y = 0; y < 9; y++) {
            var here = 0;
            for (var x = 0; x < 9; x++) {
              final d = v[_cell(x, y)];
              if (d == 0 || d == digit(y)) here |= 1 << x;
            }
            reach = here & (y == 0 ? 0x1ff : reach | reach << 1 | reach >> 1);
            if (reach == 0) return false;
          }
          return true;
        }
        _check([...inner], (v) {
          return chain(v, (y) => y + 1) && chain(v, (y) => 9 - y);
        });
      case SudokuRule.inequality ||
          SudokuRule.relation ||
          SudokuRule.hundredInequality:
        for (final (i, c) in _of('less')) {
          final (a, z) = b.grid.ends(c.at);
          _pair(a, z, c.text == '<' ? (p, q) => p < q : (p, q) => p > q, i);
        }
        for (final (_, c) in _of('evn')) {
          allowed[c.at] &= 0x154;
        }
        for (final (_, c) in _of('odd')) {
          allowed[c.at] &= 0x2aa;
        }
      case SudokuRule.repeated:
        final marked = {for (final (i, c) in _of('ring')) c.at: i};
        for (final c in inner) {
          final near = [...b.grid.neighbours(c)];
          _check(near, (v) {
            final seen = [for (final x in near) if (v[x] != 0) v[x]];
            final twice = seen.toSet().length < seen.length;
            return marked.containsKey(c)
                ? twice || seen.length < near.length
                : !twice;
          }, marked[c] ?? -1);
        }
      case SudokuRule.battenburg:
        _vertices('vert', (a, b, c, d) {
          return a.isOdd == d.isOdd && b.isOdd == c.isOdd && a.isOdd != b.isOdd;
        });
      case SudokuRule.equalSums:
        _vertices('vert', (a, b, c, d) => a + d == b + c);
      case SudokuRule.differences:
        for (final (i, c) in _of('wall')) {
          final (a, z) = b.grid.ends(c.at);
          _pair(a, z, (p, q) => (p - q).abs() == c.n, i);
        }
      case SudokuRule.divisor:
        for (final (i, c) in _of('wall')) {
          final (a, z) = b.grid.ends(c.at);
          _pair(a, z, (p, q) => (p + q) % c.n == 0, i);
        }
      case SudokuRule.exclusion:
        for (final (_, c) in _of('vert')) {
          for (final z in four(c.at)) {
            for (final d in c.text.split('')) {
              allowed[z] &= ~(1 << int.parse(d));
            }
          }
        }
      case SudokuRule.plusMinus:
        for (final (i, c) in _of('vert')) {
          final f = four(c.at);
          _check(f, (v) {
            if (f.any((x) => v[x] == 0)) return true;
            final [a, p, q, d] = [for (final x in f) v[x]];
            return c.text == '+'
                ? a + d == p + q
                : (a - d).abs() == (p - q).abs();
          }, i);
        }
      case SudokuRule.dotSum:
        for (final (i, c) in _of('vert')) {
          final f = four(c.at);
          _check(f, (v) {
            final d = [for (final x in f) v[x]];
            if (d.contains(0)) return true;
            final sum = d.fold(0, (s, x) => s + x);
            return d.any((x) => 2 * x == sum);
          }, i);
        }
      case SudokuRule.products:
        for (final (i, c) in _of('sq')) {
          final f = four(c.at);
          _check(f, (v) {
            final [a, z, ten, one] = [for (final x in f) v[x]];
            if (a == 0 || z == 0) return true;
            final p = a * z;
            return p > 9 &&
                p % 10 != 0 &&
                (ten == 0 || ten == p ~/ 10) &&
                (one == 0 || one == p % 10);
          }, i);
        }
      case SudokuRule.diagonalBars:
        final marked = {
          for (final (i, c) in _of('bar')) (c.at, c.text): i,
        };
        for (final c in _corners) {
          final f = four(c);
          for (final (way, a, z) in [('x', f[0], f[3]), ('y', f[1], f[2])]) {
            final i = marked[(c, way)];
            _pair(
              a,
              z,
              (p, q) => ((p - q).abs() == 1) == (i != null),
              i ?? -1,
            );
          }
        }
      case SudokuRule.sameParity:
        for (final (i, c) in _of('zone')) {
          final cells = SudokuJudge.path(c.text);
          for (final (k, a) in cells.indexed) {
            for (final z in cells.skip(k + 1)) {
              _pair(a, z, (p, q) => p.isOdd == q.isOdd, i);
            }
          }
        }
      case SudokuRule.antiXv:
        for (final a in b.shaded) {
          for (final z in b.grid.neighbours(a)) {
            _pair(a, z, (p, q) => (p + q) % 5 != 0 || p + q == 15);
          }
        }
      case SudokuRule.fortress:
        for (final a in b.shaded) {
          for (final z in b.grid.neighbours(a)) {
            if (!b.shaded.contains(z)) _pair(a, z, (p, q) => p > q);
          }
        }
      case SudokuRule.sameSum || SudokuRule.sameProduct:
        final zones = [
          for (final (_, c) in _of('zone')) SudokuJudge.path(c.text),
        ];
        final times = rule == SudokuRule.sameProduct;
        if (zones.isEmpty) break;
        _check([for (final z in zones) ...z], (v) {
          var low = 0, high = 1 << 40, exact = 0;
          for (final zone in zones) {
            var a = times ? 1 : 0, z = a, open = false;
            for (final c in zone) {
              final d = v[c];
              if (d == 0) open = true;
              final x = d == 0 ? 1 : d, y = d == 0 ? 9 : d;
              a = times ? a * x : a + x;
              z = times ? z * y : z + y;
            }
            if (!open) {
              if (exact != 0 && exact != a) return false;
              exact = a;
            }
            if (a > low) low = a;
            if (z < high) high = z;
          }
          return low <= high;
        });
      case SudokuRule.sequences || SudokuRule.hundredSequence:
        for (final (i, c) in _of('path')) {
          final p = SudokuJudge.path(c.text);
          _check(p, (v) => _progress(p, v), i);
        }
      case SudokuRule.upperRight:
        final marked = {for (final (i, c) in _of('sum')) c.at: (i, c.n)};
        for (final a in inner) {
          final (x, y) = _at(a);
          if (x == 8 || y == 0) continue;
          final m = marked[a];
          _pair(
            a,
            _cell(x + 1, y - 1),
            m == null ? (p, q) => p >= q : (p, q) => p < q && p + q == m.$2,
            m?.$1 ?? -1,
          );
        }
      case SudokuRule.selfJoint:
        for (final c in inner) {
          final (x, y) = _at(c);
          final bit = 1 << y % 3 * 3 + x % 3 + 1;
          allowed[c] &= b.shaded.contains(c) ? bit : ~bit;
        }
      case SudokuRule.alive:
        for (final (i, c) in _of('cage')) {
          final cells = SudokuJudge.path(c.text);
          _differ(cells, i);
          _check(cells, (v) {
            var low = 0, high = 0;
            for (final x in cells) {
              low += v[x] == 0 ? 1 : v[x];
              high += v[x] == 0 ? 9 : v[x];
            }
            return const [5, 15, 25, 35, 45].any((n) => low <= n && n <= high);
          }, i);
        }
      case SudokuRule.disparity:
        for (final (i, c) in _of('arr')) {
          for (final way in c.text.split('')) {
            _pair(c.at, ray(c.at, way).first, (p, q) => p.isOdd != q.isOdd, i);
          }
        }
      case SudokuRule.leader:
        for (final (i, c) in _of('arr')) {
          final rays = {
            for (final way in const ['u', 'r', 'd', 'l']) way: ray(c.at, way),
          };
          allowed[c.at] &= ~(1 << 9);
          _check([c.at, for (final r in rays.values) ...r], (v) {
            final way = leaders(rays, v, v[c.at]);
            return way == null || way == c.text;
          }, i);
        }
      case SudokuRule.insideTowers:
        for (final (i, c) in _of('arr')) {
          final line = ray(c.at, c.text);
          allowed[c.at] &= (1 << line.length + 1) - 2;
          _check([c.at, ...line], (v) {
            return v[c.at] == 0 || _seen(line, v, v[c.at]);
          }, i);
        }
      case SudokuRule.pointing:
        for (final (i, c) in _of('arr')) {
          final line = ray(c.at, c.text);
          allowed[c.at] &= (1 << line.length + 1) - 2;
          for (final (k, z) in line.indexed) {
            _pair(c.at, z, (p, q) => p != k + 1 || q == p, i);
          }
        }
      case SudokuRule.pointNext:
        for (final (i, c) in _of('arr')) {
          final line = ray(c.at, c.text);
          allowed[c.at] &= ~(1 << 9);
          _check([c.at, ...line], (v) {
            return v[c.at] == 0 ||
                line.any((z) => v[z] == 0 || v[z] == v[c.at] + 1);
          }, i);
        }
      case SudokuRule.sumDetector:
        for (final (i, c) in _of('arr')) {
          final line = ray(c.at, c.text);
          _check([c.at, ...line], (v) {
            final want = v[c.at];
            if (want == 0) return true;
            var sum = 0;
            for (final z in line) {
              if (v[z] == 0) return sum < want;
              sum += v[z];
              if (sum >= want) return sum == want;
            }
            return false;
          }, i);
        }
      case SudokuRule.coded:
        final letters = [..._of('let')];
        for (final (k, (i, a)) in letters.indexed) {
          for (final (_, z) in letters.skip(k + 1)) {
            final same = a.text == z.text;
            _pair(a.at, z.at, (p, q) => (p == q) == same, i);
          }
        }
      default:
        break;
    }
  }

  void _differ(List<int> cells, int clue) {
    for (final (k, a) in cells.indexed) {
      for (final z in cells.skip(k + 1)) {
        _pair(a, z, (p, q) => p != q, clue);
      }
    }
  }

  /// Ровно [n] разных цифр.
  bool _kinds(List<int> cells, List<int> v, int n) {
    final seen = {for (final c in cells) if (v[c] != 0) v[c]};
    final free = cells.where((c) => v[c] == 0).length;
    return seen.length <= n && seen.length + free >= n;
  }

  /// Отмечены все подходящие углы: без отметки четвёрка не подходит.
  void _vertices(String kind, bool Function(int, int, int, int) fits) {
    final marked = {for (final (i, c) in _of(kind)) c.at: i};
    for (final c in _corners) {
      final f = four(c), i = marked[c];
      _check(f, (v) {
        if (f.any((x) => v[x] == 0)) return true;
        return fits(v[f[0]], v[f[1]], v[f[2]], v[f[3]]) == (i != null);
      }, i ?? -1);
    }
  }

  /// Все диагонали длиннее одной клетки.
  List<List<int>> _slopes() => [
    for (final way in const ['b', 'c'])
      for (final c in inner)
        if (_at(c) case (final x, final y)
            when y == 0 || x == (way == 'b' ? 0 : 8))
          if (ray(c, way) case final r when r.isNotEmpty) [c, ...r],
  ];

  bool _progress(List<int> p, List<int> v) {
    for (var d = -8; d < 9; d++) {
      if (d == 0) continue;
      for (var a = 1; a < 10; a++) {
        final end = a + d * (p.length - 1);
        if (end < 1 || end > 9) continue;
        var ok = true;
        for (var k = 0; k < p.length && ok; k++) {
          ok = v[p[k]] == 0 || v[p[k]] == a + d * k;
        }
        if (ok) return true;
      }
    }
    return false;
  }

  /// Видно ли в ряду ровно [n] башен: пустые места могут скрыть и добавить.
  bool _seen(List<int> line, List<int> v, int n) {
    var top = 0, count = 0;
    for (final c in line) {
      if (v[c] == 0) return count <= n;
      if (v[c] > top) {
        top = v[c];
        count++;
      }
    }
    return count == n;
  }

  /// Стороны, где ближе всего стоит цифра больше; null — пока не ясно.
  static String? leaders(Map<String, List<int>> rays, List<int> v, int mine) {
    if (mine == 0) return null;
    var best = 99, found = '';
    for (final MapEntry(key: way, value: line) in rays.entries) {
      for (final (k, c) in line.indexed) {
        if (k > best) break;
        if (v[c] == 0) return null;
        if (v[c] <= mine) continue;
        if (k < best) found = '';
        best = k;
        found += way;
        break;
      }
    }
    return found;
  }

  void _hundred() {
    for (var y = 0; y < 9; y++) {
      final row = [for (var x = 0; x < 9; x++) _cell(x, y)];
      if (!row.any(b.shaded.contains)) continue;
      _check(row, (v) {
        var low = 0, high = 0, a = 0, z = 0;
        for (final c in [...row, -1]) {
          if (c >= 0 && b.shaded.contains(c)) {
            a = a * 10 + (v[c] == 0 ? 1 : v[c]);
            z = z * 10 + (v[c] == 0 ? 9 : v[c]);
          } else {
            low += a;
            high += z;
            a = z = 0;
          }
        }
        return low <= 100 && 100 <= high;
      });
    }
    if (rule == SudokuRule.hundredDisjoint) {
      for (final a in inner) {
        final (ax, ay) = _at(a);
        for (final z in inner) {
          final (x, y) = _at(z);
          if (z > a && x % 3 == ax % 3 && y % 3 == ay % 3) {
            _pair(a, z, (p, q) => p != q);
          }
        }
      }
    }
  }

  void _heads() {
    final heads = [..._of('head')];
    if (rule == SudokuRule.rossini) {
      final marked = {for (final (i, c) in heads) c.at: (i, c.text)};
      for (var k = 1; k < 10; k++) {
        for (final at in [k, k * w]) {
          final t = own(at).take(3).toList(), m = marked[at];
          _check(t, (v) {
            final [a, z, c] = [for (final x in t) v[x]];
            if (a == 0 || z == 0 || c == 0) {
              // Две известные цифры уже могут спорить со стрелкой.
              if (m == null) return true;
              final sign = m.$2 == '+' ? 1 : -1;
              final known = [a, z, c].where((x) => x != 0).toList();
              return known.length < 2 || (known[1] - known[0]) * sign > 0;
            }
            final way = a < z && z < c
                ? '+'
                : a > z && z > c
                ? '-'
                : '';
            return way == (m?.$2 ?? '');
          }, m?.$1 ?? -1);
        }
      }
      return;
    }
    if (heads.isEmpty) return;
    if (rule == SudokuRule.nextX || rule == SudokuRule.magicSword) {
      final cells = {for (final (_, c) in heads) ...own(c.at)}.toList();
      final lines = [for (final (_, c) in heads) (own(c.at), c)];
      _check(cells, (v) {
        for (var x = 1; x < 10; x++) {
          final ok = lines.every((l) {
            final (line, c) = l;
            if (rule == SudokuRule.nextX) return _beside(line, v, c.text, x);
            for (var k = 0; k <= c.n && k < 9; k++) {
              final d = v[line[k]];
              if (d != 0 && (d < x) != (k < c.n)) return false;
            }
            return true;
          });
          if (ok) return true;
        }
        return false;
      });
      return;
    }
    for (final (i, c) in heads) {
      final line = own(c.at), n = c.n;
      void keep(int digit, bool Function(int k) here) {
        for (final (k, x) in line.indexed) {
          if (!here(k)) allowed[x] &= ~(1 << digit);
        }
      }

      switch (rule) {
        case SudokuRule.outside:
          keep(n, (k) => k < 3);
          _check(line.sublist(0, 3), (v) {
            return line.take(3).any((x) => v[x] == 0 || v[x] == n);
          }, i);
        case SudokuRule.outside234 || SudokuRule.hundredOutside:
          keep(n, (k) => k > 0 && k < 4);
          _check(line.sublist(1, 4), (v) {
            return line.skip(1).take(3).any((x) => v[x] == 0 || v[x] == n);
          }, i);
        case SudokuRule.antiOutside:
          keep(n, (k) => k > 2);
        case SudokuRule.firstParity:
          _check(line, (v) {
            var open = false;
            for (final x in line) {
              if (v[x] == n) return true;
              if (v[x] == 0) {
                open = true;
              } else if (v[x].isOdd == n.isOdd) {
                return open;
              }
            }
            return open;
          }, i);
        case SudokuRule.beforeNine:
          _check(line, (v) {
            var sum = 0, free = 0;
            for (final x in line) {
              final d = v[x];
              if (d == 9 || d == 0) {
                if (sum + free * (free + 1) ~/ 2 <= n &&
                    n <= sum + free * (17 - free) ~/ 2) {
                  return true;
                }
                if (d == 9) return false;
                free++;
              } else {
                sum += d;
              }
            }
            return false;
          }, i);
        case SudokuRule.maximin || SudokuRule.minimax:
          final t = line.sublist(0, 3);
          _check(t, (v) {
            final d = [for (final x in t) v[x]]..sort();
            if (d[0] == 0) {
              return rule == SudokuRule.minimax || d[1] == 0 || d[2] - d[1] <= n;
            }
            return rule == SudokuRule.maximin
                ? d[2] - d[0] == n
                : d[2] + d[0] == n;
          }, i);
        case SudokuRule.nextNine:
          _check(line, (v) => _beside(line, v, c.text, 9), i);
        case SudokuRule.distances || SudokuRule.unordered:
          final [p, q] = c.text.split('.').map(int.parse).toList();
          bool apart(List<int> v, int a, int z) {
            for (var k = 0; k + n < 9; k++) {
              final x = v[line[k]], y = v[line[k + n]];
              if ((x == 0 || x == a) && (y == 0 || y == z)) return true;
            }
            return false;
          }
          _check(line, (v) {
            return apart(v, p, q) ||
                rule == SudokuRule.unordered && apart(v, q, p);
          }, i);
        case SudokuRule.primeRun:
          _check(line, (v) {
            var sum = 0;
            for (final x in line) {
              if (v[x] == 0) return sum <= n;
              if (const {2, 3, 5, 7}.contains(v[x])) {
                sum += v[x];
              } else if (sum > 0) {
                return sum == n;
              }
            }
            return sum == n;
          }, i);
        case SudokuRule.indexOne:
          _check(line, (v) {
            final at = v[line[n - 1]];
            if (at != 0) return v[line[at - 1]] == 0 || v[line[at - 1]] == 1;
            return true;
          }, i);
        case SudokuRule.hundredEdge:
          _pair(line.first, line.last, (a, z) => (a - z).abs() == n, i);
        case SudokuRule.hundredTowers:
          _check(line, (v) => _seen(line, v, n), i);
        default:
          break;
      }
    }
  }

  /// Соседи цифры [x] в ряду — ровно названные цифры в любом порядке.
  static bool _beside(List<int> line, List<int> v, String text, int x) {
    final want = text.split('.').map(int.parse).toList();
    if (want.contains(x)) return false;
    final placed = line.any((c) => v[c] == x);
    for (var k = 0; k < 9; k++) {
      final here = v[line[k]];
      if (here != x && (here != 0 || placed)) continue;
      final near = [if (k > 0) v[line[k - 1]], if (k < 8) v[line[k + 1]]];
      if (near.length != want.length) continue;
      final rest = [...want];
      if (near.where((d) => d != 0).every(rest.remove)) return true;
    }
    return false;
  }
}
