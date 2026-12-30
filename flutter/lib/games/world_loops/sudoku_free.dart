part of 'sudoku_rules.dart';

/// Слова режима «Буквы в числах»: испанские названия цифр.
const letterWords = [
  'UNO', 'DOS', 'TRES', 'CUATRO', 'CINCO', 'SEIS', 'SIETE', 'OCHO', 'NUEVE', //
];

/// Точки граней кубика битами 3×3, слева направо и сверху вниз.
const pipFaces = [0, 0x010, 0x101, 0x111, 0x145, 0x155, 0x16d];

/// Дроби по порядку клавиш: сначала с меньшим знаменателем.
List<(int, int)> fractionsOf(int n) => [
  if (n == 4) ...const [(1, 3), (2, 3), (1, 4), (3, 4)] //
  else ...const [
    (1, 2), (1, 3), (2, 3), (1, 4), (3, 4), //
    (1, 5), (2, 5), (3, 5), (4, 5),
  ],
];

/// Половины разрезанной клетки: `x` — разрез ╲, `z` — разрез ╱.
/// Цифра первой (верхней) половины хранится как есть, второй — плюс десять.
int sudokuFace(int v) => v == 0 ? 0 : (v - 1) % 10 + 1;

/// Судоку на свободной сетке: размер, пустоты, области и связи записаны в
/// самой доске, поэтому правило не знает про 9×9.
extension FreeSudoku on SudokuJudge {
  int get size => b.number;

  /// Сетки доски; без отметки `grid` это всё поле.
  List<List<int>> _frames() {
    final marks = [..._of('grid')];
    return [
      if (marks.isEmpty) inner.toList(),
      for (final (_, c) in marks)
        [
          for (var y = 0; y < c.n; y++)
            for (var x = 0; x < c.n; x++) c.at + y * w + x,
        ],
    ];
  }

  /// Клетки ряда по порядку, пустоты пропущены.
  List<List<int>> _lines(List<int> frame) {
    final rows = <int, List<int>>{}, cols = <int, List<int>>{};
    for (final c in frame) {
      if (b.blocked.contains(c)) continue;
      (rows[c ~/ w] ??= []).add(c);
      (cols[c % w] ??= []).add(c);
    }
    return [...rows.values, ...cols.values];
  }

  /// Луч от клетки по стрелке до края доски; пустоты пропущены.
  List<int> freeRay(int c, String way) {
    final (dx, dy) = sudokuWays[way]!;
    final out = <int>[];
    for (var k = 1; ; k++) {
      final x = c % w + dx * k, y = c ~/ w + dy * k;
      if (x < 0 || y < 0 || x >= w || y >= b.grid.h) return out;
      if (!b.blocked.contains(y * w + x)) out.add(y * w + x);
    }
  }

  static List<(int, int)> halves(String text) => [
    for (final s in text.split('.'))
      s.endsWith('a')
          ? (int.parse(s.substring(0, s.length - 1)), 0)
          : s.endsWith('b')
          ? (int.parse(s.substring(0, s.length - 1)), 1)
          : (int.parse(s), -1),
  ];

  /// Цифра в своей половине; 0 — пусто или занята другая половина.
  static int _in(List<int> v, (int, int) at) {
    final (c, half) = at;
    return half < 0 || v[c] == 0 || (v[c] > 10 ? 1 : 0) == half
        ? sudokuFace(v[c])
        : 0;
  }

  void _house(Iterable<int> cells) {
    final list = cells.toList();
    for (final (k, a) in list.indexed) {
      for (final z in list.skip(k + 1)) {
        if (a == z || twins[a].contains(z)) continue;
        peers[a].add(z);
        peers[z].add(a);
      }
    }
  }

  /// Все цифры ряда разные, но годятся не все сразу: лишняя цифра общая.
  void _spare() {
    _check(inner, (v) {
      var seen = 0;
      for (final c in inner) {
        if (v[c] != 0) seen |= 1 << v[c];
      }
      var n = 0;
      for (; seen != 0; seen &= seen - 1) {
        n++;
      }
      return n <= size;
    });
  }

  void _open({required bool plain}) {
    final frames = _frames();
    for (final (_, c) in _of('twin')) {
      twins[c.at].add(c.n);
      twins[c.n].add(c.at);
      _pair(c.at, c.n, (p, q) => p == q);
    }
    for (final f in frames) {
      _lines(f).forEach(_house);
    }
    final split = {
      for (final (_, c) in _of('half'))
        if (c.text.length > 1) c.at: c.text,
    };
    final owners = <String, List<(int, int)>>{};
    for (final c in inner) {
      final text = split[c];
      if (text != null) {
        (owners[text[1]] ??= []).add((c, 0));
        (owners[text[2]] ??= []).add((c, 1));
      } else if (b.regions[c] != '.') {
        (owners[b.regions[c]] ??= []).add((c, -1));
      }
    }
    for (final (_, c) in _of('half')) {
      allowed[c.at] |= allowed[c.at] << 10;
    }
    if (split.isNotEmpty) {
      for (final cells in owners.values) {
        _check([for (final (c, _) in cells) c], (v) => _full(cells, v));
      }
      for (final f in frames) {
        for (final line in _lines(f)) {
          _apart(line);
        }
      }
    } else {
      for (final cells in owners.values) {
        final own = [for (final (c, _) in cells) c];
        if (own.length > size) {
          _check(own, (v) => _missing(own, v) <= 0);
        } else {
          _house(own);
        }
      }
      if (_of('half').isNotEmpty) {
        for (final f in frames) {
          _lines(f).forEach(_apart);
        }
      }
    }
    if (rule == SudokuRule.layers) {
      for (final (k, (_, c)) in [..._of('grid')].indexed) {
        for (final x in frames[k]) {
          allowed[x] &= (1 << c.n + 1) - 2;
        }
      }
    }
    if (rule.spare) _spare();
    if (rule == SudokuRule.flower) {
      // В малом поле на одну цифру меньше, чем в большом.
      final small = frames[1], most = size - 1;
      _check(small, (v) {
        return {for (final x in small) v[x]}.difference({0}).length <= most;
      });
    }
    if (plain) return;
    _dress();
    _own(frames);
  }

  void _apart(List<int> line) {
    for (final (k, a) in line.indexed) {
      for (final z in line.skip(k + 1)) {
        _pair(a, z, (p, q) => sudokuFace(p) != sudokuFace(q));
      }
    }
  }

  /// Сколько цифр ещё не влезает в область больше обычной.
  int _missing(List<int> cells, List<int> v) {
    var seen = 0, free = 0;
    for (final c in cells) {
      v[c] == 0 ? free++ : seen |= 1 << v[c];
    }
    for (var d = 1; d <= size; d++) {
      if (seen >> d & 1 == 0) free--;
    }
    return -free;
  }

  /// В области с половинами стоят все цифры, каждая по разу.
  bool _full(List<(int, int)> cells, List<int> v) {
    var seen = 0, count = 0, free = 0;
    for (final at in cells) {
      if (v[at.$1] == 0) {
        free++;
        continue;
      }
      final d = _in(v, at);
      if (d == 0) continue;
      if (seen >> d & 1 == 1) return false;
      seen |= 1 << d;
      count++;
    }
    return count <= size && count + free >= size;
  }

  /// Знаки, одинаковые во всех режимах на свободной сетке.
  void _dress() {
    for (final (i, c) in b.clues.indexed) {
      switch (c.kind) {
        case 'less':
          final (a, z) = b.grid.ends(c.at);
          _pair(a, z, (p, q) => c.text == '<' ? p < q : p > q, i);
        case 'dot' when !rule.allMarked:
          final (a, z) = b.grid.ends(c.at);
          _pair(a, z, (p, q) => _dot(p, q, c.n), i);
        case 'evn' || 'odd':
          for (final d in digits) {
            if (d.isOdd != (c.kind == 'odd')) allowed[c.at] &= ~(1 << d);
          }
        case 'zone' when rule != SudokuRule.spotOne:
          _house(SudokuJudge.path(c.text));
        case 'therm':
          final p = halves(c.text);
          _check([for (final (x, _) in p) x], (v) {
            var last = 0, gap = 0;
            for (final at in p) {
              final d = _in(v, at);
              if (d == 0) {
                if (at.$2 < 0) gap++;
                continue;
              }
              if (d <= last + gap) return false;
              last = d;
              gap = 0;
            }
            return last + gap <= size;
          }, i);
        case 'cage' when c.n >= 0 && rule != SudokuRule.eightProducts:
          final p = halves(c.text);
          _check([for (final (x, _) in p) x], (v) {
            var seen = 0, sum = 0, low = 0, open = 0;
            for (final at in p) {
              if (v[at.$1] == 0) {
                open++;
                if (at.$2 < 0) low++;
                continue;
              }
              final d = _in(v, at);
              if (d == 0) continue;
              if (seen >> d & 1 == 1) return false;
              seen |= 1 << d;
              sum += d;
            }
            return sum + low <= c.n && sum + open * digits.last >= c.n;
          }, i);
        case 'op':
          final (a, z) = b.grid.ends(c.at);
          _pair(a, z, (p, q) => _result(p, q, c.n), i);
      }
    }
  }

  static bool _dot(int a, int z, int colour) {
    final p = a % 10, q = z % 10;
    return colour == 0
        ? (p - q).abs() == 1
        : p != 0 && q != 0 && (p == 2 * q || q == 2 * p);
  }

  bool _result(int p, int q, int n) {
    final hi = p > q ? p : q, lo = p + q - hi;
    if (rule == SudokuRule.eightQuotients) return hi == lo * n;
    return hi + lo == n || hi - lo == n || hi * lo == n || hi == lo * n;
  }

  /// Соседние пары внутри [cells].
  Iterable<(int, int, int)> _joints(Iterable<int> cells) sync* {
    final own = cells.toSet();
    for (final a in own) {
      for (final z in [
        if (a % w < w - 1) a + 1,
        if (a ~/ w < b.grid.h - 1) a + w,
      ]) {
        if (own.contains(z)) yield (a, z, b.grid.between(a, z));
      }
    }
  }

  /// Отмечены все пары: и пустая граница что-то говорит.
  void _allDots(Iterable<int> cells) {
    final marks = {for (final (i, c) in _of('dot')) c.at: (i, c.n)};
    for (final (a, z, edge) in _joints(cells)) {
      final mark = marks[edge];
      _pair(a, z, (p, q) {
        return mark == null
            ? !_dot(p, q, 0) && !_dot(p, q, 1)
            : _dot(p, q, mark.$2);
      }, mark?.$1 ?? -1);
    }
  }

  void _allSquares(Iterable<int> cells) {
    final marks = {for (final (i, c) in _of('squa')) c.at: i};
    for (final (a, z, edge) in _joints(cells)) {
      _pair(
        a,
        z,
        (p, q) => squareNumbers.contains(p * 10 + q) == marks.containsKey(edge),
        marks[edge] ?? -1,
      );
    }
  }

  /// Стрелка смотрит на следующую цифру: внутри [cells] или до края.
  void _nextArrow(int i, LoopClue c, [Set<int>? cells]) {
    final ray = [
      for (final x in freeRay(c.at, c.text))
        if (cells == null || cells.contains(x)) x,
    ];
    allowed[c.at] &= ~(1 << size);
    _check([c.at, ...ray], (v) {
      return v[c.at] == 0 || ray.any((x) => v[x] == 0 || v[x] == v[c.at] + 1);
    }, i);
  }

  void _own(List<List<int>> frames) {
    switch (rule) {
      case SudokuRule.parityLines:
        for (final (i, c) in _of('stick')) {
          final p = SudokuJudge.path(c.text);
          for (final x in p.skip(1)) {
            _pair(p.first, x, (a, z) => a.isOdd == z.isOdd, i);
          }
        }
      case SudokuRule.index258:
        for (var y = 0; y < 9; y++) {
          for (final d in const [2, 5, 8]) {
            for (var x = 1; x < 10; x++) {
              if (x == d) continue;
              _pair(
                y * w + d - 1,
                y * w + x - 1,
                (a, z) => (a == x) == (z == d),
              );
            }
          }
        }
      case SudokuRule.letterSpots:
        for (final (_, c) in _of('let')) {
          for (final d in digits) {
            if (!letterWords[d - 1].contains(c.text)) {
              allowed[c.at] &= ~(1 << d);
            }
          }
        }
      case SudokuRule.searchNine:
        for (final (i, c) in _of('arr')) {
          _distance(i, c, freeRay(c.at, c.text));
        }
      case SudokuRule.threeUp:
        for (final (i, c) in _of('arr')) {
          final t = [c.at, ...freeRay(c.at, c.text).take(2)];
          _pair(t[0], t[1], (a, z) => a < z, i);
          _pair(t[1], t[2], (a, z) => a < z, i);
          _pair(t[0], t[2], (a, z) => a + 1 < z, i);
        }
      case SudokuRule.pointingEvens:
        _evens();
      case SudokuRule.clocks:
        for (final (i, c) in _of('clock')) {
          final p = SudokuJudge.path(c.text);
          _check(p, (v) {
            final h = v[p[0]], m = v[p[2]], u = v[p[1]];
            return h <= 2 && (h < 2 || u <= 3) && m <= 5;
          }, i);
        }
      case SudokuRule.fractions:
        final all = fractionsOf(size);
        final marks = {for (final (i, c) in _of('frac')) c.at: (i, c.text)};
        for (final (a, z, edge) in _joints(inner)) {
          final mark = marks[edge];
          _pair(a, z, (p, q) {
            final (an, ad) = all[p - 1];
            final (zn, zd) = all[q - 1];
            return (an == zn
                    ? 'N'
                    : ad == zd
                    ? 'D'
                    : '') ==
                (mark?.$2 ?? '');
          }, mark?.$1 ?? -1);
        }
      case SudokuRule.names:
        for (final (i, c) in _of('word')) {
          final line = freeRay(c.at, c.at ~/ w < 2 ? 'd' : 'r');
          final word = [for (final s in c.text.split('')) int.parse(s)];
          for (final (k, d) in word.indexed) {
            for (final (at, x) in line.indexed) {
              if (at < k || at >= line.length - (word.length - 1 - k)) {
                allowed[x] &= ~(1 << d);
              }
            }
          }
          _check(line, (v) {
            var last = -1;
            for (final d in word) {
              final at = line.indexWhere((x) => v[x] == d);
              if (at < 0) continue;
              if (at < last) return false;
              last = at;
            }
            return true;
          }, i);
        }
      case SudokuRule.zeroDots || SudokuRule.pieceDots:
        frames.forEach(_allDots);
      case SudokuRule.pieceSquares || SudokuRule.eightSquares:
        frames.forEach(_allSquares);
      case SudokuRule.pieceNext:
        for (final (i, c) in _of('arr')) {
          _nextArrow(i, c);
        }
      case SudokuRule.zeroArrow:
        for (final (i, c) in _of('path')) {
          final p = SudokuJudge.path(c.text);
          _check(p, (v) {
            var sum = 0, open = 0;
            for (final x in p.skip(1)) {
              v[x] == 0 ? open++ : sum += v[x] % 10;
            }
            final head = v[p.first];
            if (head == 0) return sum <= size;
            return sum <= head % 10 && sum + open * size >= head % 10;
          }, i);
        }
      case SudokuRule.shapes:
        for (final (i, c) in _of('shape')) {
          final all = _places(c.text);
          _check(inner, (v) {
            return all.any((p) {
              return p.every((q) => v[q.$1] == 0 || v[q.$1] == q.$2);
            });
          }, i);
        }
      case SudokuRule.greySums:
        for (final (i, c) in _of('gsum')) {
          final cells = <int>[];
          for (
            var x = c.at;
            (x = b.grid.step(x, c.text == 'r' ? loopRight : loopDown)) >= 0 &&
                !b.blocked.contains(x);
          ) {
            cells.add(x);
          }
          _check(cells, (v) {
            var low = 0, high = 0;
            for (final x in cells) {
              low += v[x] == 0 ? 1 : v[x];
              high += v[x] == 0 ? size : v[x];
            }
            return low <= c.n && c.n <= high;
          }, i);
        }
      case SudokuRule.eightProducts:
        for (final (i, c) in _of('cage')) {
          final p = SudokuJudge.path(c.text);
          _house(p);
          _check(p, (v) {
            var all = 1, open = 0;
            for (final x in p) {
              v[x] == 0 ? open++ : all *= v[x];
            }
            return open == 0 ? all == c.n : c.n % all == 0;
          }, i);
        }
      case SudokuRule.pips:
        for (final (_, c) in _of('pip')) {
          for (final d in digits) {
            if (pipFaces[d] & c.n != c.n) allowed[c.at] &= ~(1 << d);
          }
        }
      case SudokuRule.halfOutside:
        for (final (i, c) in _of('head')) {
          final line = freeRay(c.at, c.text).take(size == 9 ? 3 : 2).toList();
          _check(line, (v) {
            return line.any((x) => v[x] == 0 || sudokuFace(v[x]) == c.n);
          }, i);
        }
      case SudokuRule.flower:
        final [(i, one), (_, two)] = [..._of('stem')];
        final small = frames[1];
        _check([one.at, one.n, two.at, two.n, ...small], (v) {
          bool way(LoopClue same, LoopClue gone) {
            final a = v[same.at], z = v[same.n], out = v[gone.at];
            return (a == 0 || z == 0 || a == z) &&
                (out == 0 || small.every((x) => v[x] != out));
          }

          return way(one, two) || way(two, one);
        }, i);
      case SudokuRule.mastermind || SudokuRule.diceLink:
        for (final (i, c) in _of('mid')) {
          final up = freeRay(c.at, 'u').take(3).toList();
          final down = freeRay(c.at, 'd').take(3).toList();
          _check([...up, ...down], (v) {
            var same = 0, open = 0;
            for (final x in up) {
              if (v[x] == 0) {
                open++;
              } else if (down.any((z) => v[z] == v[x])) {
                same++;
              } else if (down.any((z) => v[z] == 0)) {
                open++;
              }
            }
            return same <= c.n && same + open >= c.n;
          }, i);
        }
      case SudokuRule.spotOne:
        _spots();
      case SudokuRule.layers:
        for (final (_, c) in _of('over')) {
          final under = SudokuJudge.path(c.text);
          _check([c.at, ...under], (v) {
            return v[c.at] == 0 ||
                under.any((x) => v[x] == 0 || v[x] == v[c.at]);
          });
        }
      case SudokuRule.disjoint:
        for (final (k, f) in frames.indexed) {
          for (final z in frames.skip(k + 1)) {
            for (var x = 0; x < f.length; x++) {
              peers[f[x]].add(z[x]);
              peers[z[x]].add(f[x]);
            }
          }
        }
      case SudokuRule.chain:
        for (final (i, c) in _of('ref')) {
          final p = SudokuJudge.path(c.text);
          _house(p);
          _check([c.at, ...p], (v) {
            var sum = 0, open = 0;
            for (final x in p) {
              v[x] == 0 ? open++ : sum += v[x];
            }
            final want = v[c.at];
            return want == 0
                ? sum + open <= size
                : sum + open <= want && sum + open * size >= want;
          }, i);
        }
      case SudokuRule.ring:
        final above = frames[0].sublist(size * (size - 1));
        final below = frames[1].take(size).toList();
        _check([...above, ...below], (v) {
          for (var turn = 0; turn < size; turn++) {
            var fits = true;
            for (var k = 0; k < size && fits; k++) {
              final a = v[above[k]], z = v[below[(k + turn) % size]];
              fits = a == 0 || z == 0 || a == z;
            }
            if (fits) return true;
          }
          return false;
        });
      case SudokuRule.patchwork:
        for (final (i, c) in _of('kind')) {
          final own = b.regionCells[b.regions[c.at]]!;
          if (c.text == 'B') _allDots(own);
          if (c.text == 'E') _allSquares(own);
          if (c.text == 'F') {
            for (final (k, a) in _of('arr')) {
              if (own.contains(a.at)) _nextArrow(k, a, own.toSet());
            }
          }
          assert(i >= 0);
        }
      case SudokuRule.donor:
        _donor(frames);
      default:
        break;
    }
  }

  void _distance(int i, LoopClue c, List<int> ray) {
    for (final d in digits) {
      if (d > ray.length) allowed[c.at] &= ~(1 << d);
    }
    for (final (k, x) in ray.indexed) {
      _pair(c.at, x, (m, o) => (m == k + 1) == (o == size), i);
    }
  }

  void _evens() {
    final secret = <String, List<List<int>>>{};
    for (final (i, c) in _of('ray')) {
      final line = freeRay(c.at, c.text[0]);
      if (c.n < 0) {
        (secret[c.text[1]] ??= []).add(line);
        continue;
      }
      _check(line, (v) {
        var sum = 0, open = 0;
        for (final x in line) {
          v[x] == 0
              ? open++
              : v[x].isEven
              ? sum++
              : null;
        }
        return sum <= c.n && sum + open >= c.n;
      }, i);
    }
    if (secret.isEmpty) return;
    _check({for (final l in secret.values) ...l.expand((x) => x)}.toList(), (
      v,
    ) {
      final known = <String, int>{};
      for (final MapEntry(:key, :value) in secret.entries) {
        for (final line in value) {
          if (line.any((x) => v[x] == 0)) continue;
          final n = line.where((x) => v[x].isEven).length;
          if (known.putIfAbsent(key, () => n) != n) return false;
        }
      }
      return known.values.toSet().length == known.length;
    });
  }

  /// Все места фигуры: повороты без отражений. `2x2.3405`, ноль — дырка.
  List<List<(int, int)>> _places(String text) {
    final part = text.split('.');
    final wide = int.parse(part[0]);
    var cells = [
      for (final (k, s) in part[1].split('').indexed)
        if (s != '0') (k % wide, k ~/ wide, int.parse(s)),
    ];
    final out = <List<(int, int)>>[], own = inner.toSet();
    for (var turn = 0; turn < 4; turn++) {
      cells = [for (final (x, y, d) in cells) (-y, x, d)];
      final left = cells.map((c) => c.$1).reduce((a, z) => a < z ? a : z);
      final top = cells.map((c) => c.$2).reduce((a, z) => a < z ? a : z);
      for (var y = 0; y < b.grid.h; y++) {
        for (var x = 0; x < w; x++) {
          final p = [
            for (final (a, z, d) in cells)
              if (x + a - left < w && y + z - top < b.grid.h)
                ((y + z - top) * w + x + a - left, d),
          ];
          if (p.length == cells.length && p.every((q) => own.contains(q.$1))) {
            out.add(p);
          }
        }
      }
    }
    return out;
  }

  /// Четыре поля, у каждого три отмеченных блока, всего шесть разных блоков:
  /// у любых двух полей общий ровно один.
  void _spots() {
    final own = <int, List<List<int>>>{};
    final marks = [..._of('grid')];
    for (final (_, c) in _of('zone')) {
      final p = SudokuJudge.path(c.text);
      final f = marks.indexWhere((m) {
        final x = p.first % w - m.$2.at % w, y = p.first ~/ w - m.$2.at ~/ w;
        return x >= 0 && y >= 0 && x < m.$2.n && y < m.$2.n;
      });
      (own[f] ??= []).add(p);
    }
    final all = own.values.toList();
    _check([for (final f in all) ...f.expand((x) => x)], (v) {
      final met = <String, int>{};
      for (final (k, one) in all.indexed) {
        final here = <String>{};
        for (final a in one) {
          if (a.any((x) => v[x] == 0)) continue;
          if (!here.add(a.map((x) => v[x]).join())) return false;
        }
        for (final key in here) {
          met[key] = (met[key] ?? 0) + 1;
          if (met[key]! > 2) return false;
        }
        for (final two in all.skip(k + 1)) {
          var sure = 0, maybe = 0;
          for (final a in one) {
            for (final z in two) {
              var open = false, same = true;
              for (var x = 0; x < a.length && same; x++) {
                if (v[a[x]] == 0 || v[z[x]] == 0) {
                  open = true;
                } else {
                  same = v[a[x]] == v[z[x]];
                }
              }
              if (!same) continue;
              open ? maybe++ : sure++;
            }
          }
          if (sure > 1 || sure + maybe == 0) return false;
        }
      }
      return true;
    });
  }

  static const _signs = 3;

  /// Знак между соседями: 0 — сумма n + 1, 1 — подряд, 2 — вдвое.
  bool _sign(int kind, int p, int q) => switch (kind) {
    0 => p + q == size + 1,
    1 => (p - q).abs() == 1,
    _ => p == 2 * q || q == 2 * p,
  };

  /// Первое поле дарит каждому из остальных свой знак; чей — неизвестно.
  void _donor(List<List<int>> frames) {
    final first = frames.first;
    final index = {for (final (k, c) in first.indexed) c: k};
    final joints = [
      for (final (a, z, _) in _joints(first)) (index[a]!, index[z]!),
    ];
    final others = frames.skip(1).toList();
    final all = [for (final f in frames) ...f];
    _check(all, (v) {
      final can = [
        for (final f in others)
          [
            for (var kind = 0; kind < _signs; kind++)
              joints.every((j) {
                final (a, z) = j;
                final p = v[first[a]], q = v[first[z]];
                final r = v[f[a]], s = v[f[z]];
                if (p == 0 || q == 0 || r == 0 || s == 0) return true;
                return _sign(kind, p, q) == _sign(kind, r, s);
              }),
          ],
      ];
      return _matched(can);
    });
  }

  /// Можно ли раздать правила полям, каждому своё.
  static bool _matched(List<List<bool>> can, [int row = 0, int used = 0]) {
    if (row == can.length) return true;
    for (var k = 0; k < can[row].length; k++) {
      if (can[row][k] &&
          used >> k & 1 == 0 &&
          _matched(can, row + 1, used | 1 << k)) {
        return true;
      }
    }
    return false;
  }
}
