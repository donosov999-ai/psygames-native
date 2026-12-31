part of 'mix.dart';

bool _dark(int x) => x == 1;
bool _light(int x) => x == 2;

/// Группы тёмных клеток по кругу; у клетки свой вес. Ноль — любое значение.
bool ringHolds(List<int> want, List<int> ring, List<int> weights) {
  final at = ring.indexOf(0);
  if (at >= 0) {
    for (var x = 1; x < weights.length; x++) {
      ring[at] = x;
      final good = ringHolds(want, ring, weights);
      ring[at] = 0;
      if (good) return true;
    }
    return false;
  }
  final got = <int>[];
  final gap = ring.indexWhere((x) => weights[x] == 0);
  var run = 0, seen = false;
  for (var i = 0; i < ring.length; i++) {
    final x =
        ring[(gap < 0 ? 0 : gap) +
            i -
            (gap + i >= ring.length ? ring.length : 0)];
    if (weights[x] == 0) {
      if (seen) got.add(run);
      run = 0;
      seen = false;
    } else {
      run += weights[x];
      seen = true;
    }
  }
  if (seen) got.add(run);
  if (got.isEmpty) got.add(0);
  return (got..sort()).join('.') == ([...want]..sort()).join('.');
}

final _rings = <String, bool>{};

/// Форма куска без сдвига; с поворотами и отражениями — по запросу.
String mixShape(Iterable<(int, int)> at, {bool turn = true, bool flip = true}) {
  final all = <String>[];
  for (var t = 0; t < 8; t++) {
    if (t >= 4 && !flip || t % 4 > 0 && !turn) continue;
    final moved = [
      for (final (x, y) in at)
        switch (t) {
          0 => (x, y),
          1 => (-y, x),
          2 => (-x, -y),
          3 => (y, -x),
          4 => (-x, y),
          5 => (y, x),
          6 => (x, -y),
          _ => (-y, -x),
        },
    ];
    final left = moved.map((p) => p.$1).reduce((a, z) => a < z ? a : z);
    final top = moved.map((p) => p.$2).reduce((a, z) => a < z ? a : z);
    all.add(
      ([
        for (final (x, y) in moved) '${x - left}:${y - top}',
      ]..sort()).join(' '),
    );
  }
  return (all..sort()).first;
}

/// Фигуры «Силуэтов» на мелкой сетке 2×2.
const mixFigures = [
  [(0, 0), (1, 0)],
  [(0, 0), (0, 1)],
  [(0, 0), (1, 1)],
  [(0, 0), (1, 0), (0, 1)],
];
final _outlines = <int, Set<String>>{};

/// Все силуэты, которые складываются из набора фигур с наложением.
Set<String> mixOutlines(int set) => _outlines[set] ??= () {
  var all = <Set<(int, int)>>[{}];
  for (var i = 0; i < mixFigures.length; i++) {
    if (set >> i & 1 == 0) continue;
    all = [
      for (final was in all)
        for (var dx = 0; dx < 3; dx++)
          for (var dy = 0; dy < 3; dy++)
            {...was, for (final (x, y) in mixFigures[i]) (x + dx, y + dy)},
    ];
    final seen = <String>{};
    all = [
      for (final a in all)
        if (seen.add(mixShape(a, turn: false, flip: false))) a,
    ];
  }
  return {
    for (final a in all)
      if (a.isNotEmpty) mixShape(a, turn: false, flip: false),
  };
}();

extension MixLaws on MixJudge {
  List<List<int>> get _rows => [
    for (var y = 0; y < g.h; y++)
      [
        for (var x = 0; x < w; x++)
          if (inside[y * w + x]) y * w + x,
      ],
  ];
  List<List<int>> get _columns => [
    for (var x = 0; x < w; x++)
      [
        for (var y = 0; y < g.h; y++)
          if (inside[y * w + x]) y * w + x,
      ],
  ];

  /// Непрерывные ряды: стена или край их обрывают.
  List<List<int>> runs({bool hex = false}) => [
    for (final (back, way)
        in hex
            ? const [('l', 'r'), ('e', 'b'), ('a', 'c')]
            : const [('l', 'r'), ('u', 'd')])
      for (final c in cells)
        if (step(c, back) case final x when x < 0 || !inside[x])
          [c, ...ray(c, way)],
  ];

  // --- заготовки условий ---

  bool _whole(
    List<int> v,
    bool Function(int) own, {
    bool corners = false,
    Iterable<int>? among,
  }) {
    final open = parts(
      v,
      (x) => x == 0 || own(x),
      corners: corners,
      among: among,
    );
    var held = 0;
    for (final p in open) {
      if (p.any((c) => own(v[c])) && ++held > 1) return false;
    }
    return true;
  }

  void _joined(bool Function(int) own, {bool corners = false}) =>
      law(cells, (v) => _whole(v, own, corners: corners));

  void _noSquare(bool Function(int) own) {
    for (final q in squares) {
      law(q, (v) => !q.every((c) => own(v[c])));
    }
  }

  void _apart(bool Function(int) own, {bool corners = false}) {
    for (final c in cells) {
      for (final x in corners ? around[c] : near[c]) {
        if (x > c) law([c, x], (v) => !own(v[c]) || !own(v[x]));
      }
    }
  }

  void _count(
    List<int> group,
    bool Function(int) own,
    int least,
    int most, {
    int clue = -1,
    List<int>? show,
  }) => law(
    group,
    (v) {
      var low = 0, high = 0;
      for (final c in group) {
        if (v[c] == 0) {
          high++;
        } else if (own(v[c])) {
          low++;
          high++;
        }
      }
      return low <= most && high >= least;
    },
    clue: clue,
    show: show ?? group,
  );

  /// Ни одно значение не повторяется; [free] можно повторять.
  void _distinct(List<int> line, {int free = 0}) {
    for (var i = 0; i < line.length; i++) {
      for (var k = i + 1; k < line.length; k++) {
        final a = line[i], z = line[k];
        law([a, z], (v) => v[a] == 0 || v[a] != v[z] || v[a] == free);
      }
    }
  }

  /// Каждое значение от 1 до [top] стоит в ряду ровно раз.
  void _each(List<int> line, int top) {
    _distinct(line, free: top + 1);
    for (var k = 1; k <= top; k++) {
      law(line, (v) => line.any((c) => v[c] == k || v[c] == 0));
    }
    if (line.length > top) {
      final spare = line.length - top;
      law(line, (v) => line.where((c) => v[c] > top).length <= spare);
    }
  }

  void _ring(int i, List<int> want, List<int> weights) {
    final c = b.clues[i], ring = around[c.at];
    final tag = '${want.join('.')}/${weights.join()}/';
    final scope = [
      for (final x in ring)
        if (x >= 0) x,
    ];
    law(scope, (v) {
      final now = [for (final x in ring) x < 0 ? 2 : v[x]];
      return _rings['$tag${now.join()}'] ??= ringHolds(want, now, weights);
    }, clue: i);
  }

  List<int> _nums(String text) => text.split('.').map(int.parse).toList();

  void _wall() {
    _noSquare(_dark);
    _joined(_dark);
  }

  void _given(int c, int value) {
    fixed[c] = value;
    domain[c] = [value];
  }

  /// Клетки с подсказкой не закрашивают.
  void _clear(Iterable<String> kinds) {
    for (final c in b.clues) {
      if (kinds.contains(c.kind) && inside[c.at]) _given(c.at, 2);
    }
  }

  /// Точкой помечена каждая N-я тёмная клетка; N скрыто.
  (int, int) _dotted(List<int> v, int every, Set<int> among) {
    var low = 0, high = 0, a = 0, z = 0;
    for (final c in cells) {
      if (v[c] == 2) continue;
      final sure = v[c] == 1;
      if (among.contains(c)) {
        final from = a + 1, to = z + 1;
        if (to ~/ every * every >= from) {
          high++;
          if (sure && from == to) low++;
        }
      }
      if (sure) a++;
      z++;
    }
    return (low, high);
  }

  void _dots() {
    final step = hide(4);
    for (final (i, c) in b.clues.indexed) {
      final Set<int> among;
      final int want;
      if (c.kind == 'out') {
        among = (c.at < w ? _columns[c.at] : _rows[c.at ~/ w]).toSet();
        want = c.n;
      } else if (c.kind == 'two') {
        among = {
          for (final x in around[c.at])
            if (x >= 0) x,
        };
        want = int.parse(c.text);
      } else {
        continue;
      }
      law([...cells, step], (v) {
        for (final k in v[step] == 0 ? const [1, 2, 3, 4] : [v[step]]) {
          final (low, high) = _dotted(v, k + 1, among);
          if (low <= want && want <= high) return true;
        }
        return false;
      }, clue: i);
    }
  }

  /// В каждой строке и столбце одна клетка скрыта; номер столбца — скрытая
  /// величина строки.
  List<int> _veil(List<int> group) {
    final side = group.length;
    final hid = [for (var y = 0; y < side; y++) hide(side)];
    _distinct(hid);
    return hid;
  }

  /// Сколько домов видно; [skip] — невидимый, [sum] — сумма высот.
  static (int, int) _seen(
    List<int> v,
    List<int> line, {
    int skip = -1,
    bool sum = false,
    bool Function(int)? off,
  }) {
    var top = 0, seen = 0;
    for (final (i, c) in line.indexed) {
      if (i == skip || off != null && off(v[c])) continue;
      if (v[c] == 0) return (seen, 99);
      if (v[c] > top) {
        top = v[c];
        seen += sum ? v[c] : 1;
      }
    }
    return (seen, seen);
  }

  /// Первая буква ряда; звёзды и пустые прозрачны. 0 — ещё не ясно.
  static int _first(List<int> v, List<int> line, int top) {
    for (final c in line) {
      if (v[c] == 0) return 0;
      if (v[c] <= top) return v[c];
    }
    return -1;
  }

  /// Ряд клеток от подсказки на краю поля.
  List<int> _from(int at) {
    final y = at ~/ w, x = at % w;
    if (y == 0) return ray(at, 'd');
    if (x == 0) return ray(at, 'r');
    return ray(at, y == g.h - 1 ? 'u' : 'l');
  }

  /// Стыки четырёх полей: ряды по обе стороны разделителя.
  Iterable<(int, List<int>, List<int>)> get _seams sync* {
    for (final c in b.blocked) {
      if (step(c, 'l') case final x when x >= 0 && inside[x]) {
        if (step(c, 'r') case final z when z >= 0 && inside[z]) {
          yield (c, ray(c, 'l'), ray(c, 'r'));
        }
      }
      if (step(c, 'u') case final x when x >= 0 && inside[x]) {
        if (step(c, 'd') case final z when z >= 0 && inside[z]) {
          yield (c, ray(c, 'u'), ray(c, 'd'));
        }
      }
    }
  }

  List<(int, int)> _at(Iterable<int> part) => [
    for (final c in part) (c % w, c ~/ w),
  ];

  /// Ровно четыре клетки фигуры в области, все фигуры вместе связаны.
  void _tetro() {
    _wall();
    for (final r in regions) {
      _count(r, _dark, 4, 4);
      law(r, (v) {
        final dark = [
          for (final c in r)
            if (v[c] == 1) c,
        ];
        if (dark.isEmpty) return true;
        final open = r.where((c) => v[c] < 2).toSet();
        final reach = flood(dark.first, open.contains);
        return reach.length > 3 && dark.every(reach.contains);
      }, show: r);
    }
    for (final c in cells) {
      for (final x in near[c]) {
        if (x < c || owner[x] == owner[c]) continue;
        final one = regions[owner[c]], two = regions[owner[x]];
        law([...one, ...two], (v) {
          if (v[c] != 1 || v[x] != 1) return true;
          final a = one.where((c) => v[c] == 1),
              z = two.where((c) => v[c] == 1);
          return a.length != 4 ||
              z.length != 4 ||
              mixShape(_at(a)) != mixShape(_at(z));
        }, show: [c, x]);
      }
    }
  }

  void _stars(bool Function(int) star, {List<List<int>>? among}) {
    for (final line in among ?? [..._rows, ..._columns, ...regions]) {
      if (line.isNotEmpty) _count(line, star, 1, 1);
    }
    _apart(star, corners: true);
  }

  /// Каждая область принадлежит одной из [kinds] задач; скрытый номер.
  /// Каждая задача — один кусок и выходит к краю поля.
  List<int> _division(int kinds) {
    final kind = [for (final _ in regions) hide(kinds)];
    final beside = <int, Set<int>>{};
    for (final c in cells) {
      for (final x in near[c]) {
        if (owner[x] != owner[c]) (beside[owner[c]] ??= {}).add(owner[x]);
      }
    }
    final rim = {
      for (final c in cells)
        if (near[c].length < 4) owner[c],
    };
    law(kind, (v) {
      for (var k = 1; k <= kinds; k++) {
        final own = [
          for (var i = 0; i < kind.length; i++)
            if (v[kind[i]] == k) i,
        ];
        bool may(int i) => v[kind[i]] == k || v[kind[i]] == 0;
        if (own.isEmpty) {
          if (!kind.any((x) => v[x] == 0)) return false;
          continue;
        }
        final seen = {own.first};
        final queue = [own.first];
        while (queue.isNotEmpty) {
          for (final x in beside[queue.removeLast()] ?? const <int>{}) {
            if (may(x) && seen.add(x)) queue.add(x);
          }
        }
        if (!own.every(seen.contains) || !seen.any(rim.contains)) return false;
      }
      return true;
    });
    return kind;
  }

  void _ripple(List<int>? kind) {
    for (final c in cells) {
      for (final way in const ['r', 'd']) {
        for (final (i, x) in ray(c, way, through: true).indexed) {
          final far = (x % w - c % w) + (x ~/ w - c ~/ w);
          if (i > 7) break;
          final a = kind == null ? -1 : kind[owner[c]];
          final z = kind == null ? -1 : kind[owner[x]];
          law([c, x, if (a >= 0) a, if (z >= 0 && z != a) z], (v) {
            if (v[c] == 0 || v[c] != v[x] || v[c] < far) return true;
            if (a < 0) return false;
            if (rule == MixRule.rippleSuguru) return v[a] != 1 || v[z] != 1;
            return v[a] == 0 || v[z] == 0 || v[a] != v[z];
          }, show: [c, x]);
        }
      }
    }
  }

  void _latin(int top) {
    for (final line in [..._rows, ..._columns]) {
      if (line.length > 1) _each(line, top);
    }
  }

  static bool _white(int a, int z) => (a - z).abs() == 1;
  static bool _black(int a, int z) => a == 2 * z || z == 2 * a;

  /// Кружки между соседями: «dot» стоит у клетки, text — сторона и цвет.
  Map<String, String> get _signs => {
    for (final c in b.clues)
      if (c.kind == 'dot') '${c.at}${c.text[0]}': c.text[1],
  };

  // --- правила ---

  void _write() {
    switch (rule) {
      case MixRule.windows || MixRule.dottedWindows:
        _wall();
        _noSquare(_light);
        law(cells, (v) {
          for (final p in parts(v, (x) => x != 1)) {
            if (p.any((c) => v[c] == 2) && !p.any((c) => near[c].length < 4)) {
              return false;
            }
          }
          return true;
        });
        for (final r in regions) {
          _count(r, _dark, 2, 2);
          if (rule == MixRule.windows) {
            law(
              r,
              (v) =>
                  !(v[r[0]] != 2 &&
                      v[r[3]] != 2 &&
                      v[r[1]] == 2 &&
                      v[r[2]] == 2) &&
                  !(v[r[1]] != 2 &&
                      v[r[2]] != 2 &&
                      v[r[0]] == 2 &&
                      v[r[3]] == 2),
              show: r,
            );
          }
        }
        if (rule == MixRule.dottedWindows) _dots();
      case MixRule.dottedTapa ||
          MixRule.tapaPair ||
          MixRule.blackHoles ||
          MixRule.tapaChess ||
          MixRule.dottedWall:
        _clear(const ['tapa', 'two', 'man']);
        bool ink(int x) => x == 1 || x == 3;
        _noSquare(ink);
        if (rule == MixRule.tapaPair) {
          for (final half in [
            cells.where((c) => c < w * w).toList(),
            cells.where((c) => c >= w * w).toList(),
          ]) {
            law(cells, (v) => _whole(v, _dark, among: half));
          }
        } else {
          _joined(ink);
        }
        for (final (i, c) in b.clues.indexed) {
          if (c.kind == 'tapa') {
            _ring(
              i,
              _nums(c.text),
              rule == MixRule.blackHoles ? [0, 1, 0, 3] : [0, 1, 0],
            );
          }
          if (c.kind == 'two') {
            _count(
              [
                for (final x in around[c.at])
                  if (x >= 0) x,
              ],
              _dark,
              c.n,
              c.n,
              clue: i,
              show: const [],
            );
          }
          if (c.kind == 'gap') {
            final up = ray(c.at, 'u'), down = ray(c.at, 'd');
            final scope = [...up, ...down];
            law(scope, (v) {
              var low = 0, high = 0;
              for (var k = 0; k < w; k++) {
                // Поля стоят друг над другом: ряд совпадает с рядом.
                final a = v[c.at % w + k * w], z = v[c.at + (k + 1) * w];
                if (a == 1 && z == 1) low++;
                if (a != 2 && z != 2) high++;
              }
              return low <= c.n && c.n <= high;
            }, clue: i);
          }
        }
        if (rule == MixRule.blackHoles) {
          for (final line in [..._rows, ..._columns]) {
            _count(line, (x) => x == 3, 1, 1);
          }
        }
        if (rule == MixRule.tapaChess) {
          final same = hide(8);
          for (final (i, c) in b.clues.indexed) {
            if (c.kind != 'man') continue;
            final hit = <int>[
              for (final way in switch (c.text) {
                'R' => const ['u', 'r', 'd', 'l'],
                'B' => const ['a', 'b', 'c', 'e'],
                _ => const ['u', 'r', 'd', 'l', 'a', 'b', 'c', 'e'],
              })
                ...c.text == 'K' ? ray(c.at, way).take(1) : ray(c.at, way),
            ];
            law([...hit, same], (v) {
              var low = 0, high = 0;
              for (final x in hit) {
                if (v[x] == 1) low++;
                if (v[x] != 2) high++;
              }
              return v[same] == 0
                  ? high > 0
                  : low <= v[same] && v[same] <= high;
            }, clue: i);
          }
        }
        if (rule == MixRule.dottedTapa || rule == MixRule.dottedWall) _dots();
      case MixRule.hiddenTapa:
        _clear(const ['tapa']);
        _wall();
        final hid = _veil(_columns.first);
        for (var y = 0; y < w; y++) {
          for (var x = 0; x < w; x++) {
            law(
              [y * w + x, hid[y]],
              (v) => v[hid[y]] != x + 1 || v[y * w + x] != 2,
              show: const [],
            );
          }
        }
        for (final (i, c) in b.clues.indexed) {
          if (c.kind != 'tapa') continue;
          final ring = around[c.at], want = _nums(c.text);
          final scope = [
            for (final x in ring)
              if (x >= 0) x,
          ];
          final veil = {for (final x in scope) hid[x ~/ w]}.toList();
          law([...scope, ...veil], (v) {
            // Скрытая клетка для подсказки светлая; пока не ясно — любая.
            final now = [
              for (final x in ring)
                x < 0
                    ? 2
                    : v[x] == 1
                    ? (v[hid[x ~/ w]] == 0
                          ? 0
                          : v[hid[x ~/ w]] == x % w + 1
                          ? 2
                          : 1)
                    : v[x],
            ];
            return _rings['${c.text}/${now.join()}'] ??= ringHolds(
              want,
              now,
              const [0, 1, 0],
            );
          }, clue: i);
        }
      case MixRule.dottedChain:
        for (final c in b.clues) {
          if (c.kind == 'num') _given(c.at, 1);
        }
        law(cells, (v) {
          for (final p in parts(v, _dark)) {
            final own = p.where(
              (c) => clueAt[c] >= 0 && b.clues[clueAt[c]].kind == 'num',
            );
            if (own.length > 1) return false;
            final wide = flood(p.first, (x) => v[x] != 2);
            if (own.isEmpty) {
              if (!wide.any(
                (c) => clueAt[c] >= 0 && b.clues[clueAt[c]].kind == 'num',
              )) {
                return false;
              }
              continue;
            }
            final want = b.clues[clueAt[own.first]].n;
            if (want > 0 && (p.length > want || wide.length < want)) {
              return false;
            }
          }
          return true;
        });
        law(cells, (v) {
          final at = List.filled(n, -1);
          final all = parts(v, _dark);
          final done = <bool>[];
          for (final (i, p) in all.indexed) {
            for (final c in p) {
              at[c] = i;
            }
            done.add(!p.any((c) => near[c].any((x) => v[x] == 0)));
          }
          for (final net in parts(v, _dark, corners: true)) {
            final own = {for (final c in net) at[c]};
            final closed = !net.any(
              (c) => around[c].any((x) => x >= 0 && v[x] == 0),
            );
            if (closed && own.length < 2) return false;
            final forms = <String>{};
            for (final i in own) {
              if (done[i] && !forms.add(mixShape(_at(all[i])))) return false;
            }
          }
          return true;
        });
        _dots();
      case MixRule.dottedDominion:
        _clear(const ['let']);
        for (final c in cells) {
          law([c, ...near[c]], (v) {
            if (v[c] != 1) return true;
            var low = 0, high = 0;
            for (final x in near[c]) {
              if (v[x] == 1) low++;
              if (v[x] != 2) high++;
            }
            return low <= 1 && high >= 1;
          }, show: [c]);
        }
        String letter(int c) =>
            clueAt[c] < 0 || b.clues[clueAt[c]].kind != 'let'
            ? ''
            : b.clues[clueAt[c]].text;
        law(cells, (v) {
          for (final p in parts(v, _light)) {
            if ({for (final c in p) letter(c)}.length >
                (p.any((c) => letter(c).isEmpty) ? 2 : 1)) {
              return false;
            }
          }
          final home = <String, int>{};
          for (final (i, p) in parts(v, (x) => x != 1).indexed) {
            final own = {for (final c in p) letter(c)}..remove('');
            if (own.isEmpty && p.any((c) => v[c] == 2)) return false;
            for (final l in own) {
              if (home[l] != null && home[l] != i) return false;
              home[l] = i;
            }
          }
          return true;
        });
        _dots();
      case MixRule.tapaGuard || MixRule.clonedCanal || MixRule.codedPair:
        _coded();
      case MixRule.aqreStars:
        _stars((x) => x == 3);
        _joined(_dark);
        for (final line in runs()) {
          for (var i = 0; i + 4 <= line.length; i++) {
            final four = line.sublist(i, i + 4);
            law(four, (v) {
              if (four.any((c) => v[c] == 0)) return true;
              final dark = four.where((c) => v[c] == 1).length;
              return dark != 0 && dark != 4;
            });
          }
        }
        for (final (i, c) in b.clues.indexed) {
          if (c.kind == 'cnt') {
            _count(
              regions[owner[c.at]],
              _dark,
              c.n,
              c.n,
              clue: i,
              show: const [],
            );
          }
        }
      case MixRule.litsStars:
        _stars((x) => x == 3);
        _tetro();
      case MixRule.litsGuard:
        _guards();
      case MixRule.cloneWars:
        _clones();
      case MixRule.doubleYin:
        for (final k in const [1, 2, 3, 4]) {
          _joined((x) => x == k);
          _noSquare((x) => x == k);
        }
        for (final two in const [
          [1, 2],
          [3, 4],
        ]) {
          _joined(two.contains);
          law(
            cells,
            (v) => cells.any(
              (c) => near[c].length < 4 && (v[c] == 0 || two.contains(v[c])),
            ),
          );
          for (final k in two) {
            law(cells, (v) => cells.any((c) => v[c] == k || v[c] == 0));
          }
        }
        for (final (i, c) in b.clues.indexed) {
          if (c.kind != 'ball') continue;
          if (domain[c.at].length > 1) domain[c.at] = [c.n, c.n + 2];
          law(
            [c.at],
            (v) => v[c.at] == 0 || v[c.at].isOdd == c.n.isOdd,
            clue: i,
            show: [c.at],
          );
        }
      case MixRule.threeRules:
        _three();
      case MixRule.skyHitori || MixRule.hiddenHitori:
        int num(int c) => b.clues[clueAt[c]].n;
        _apart(_dark);
        _joined(_light);
        final hid = rule == MixRule.hiddenHitori
            ? _veil(_columns.first)
            : const <int>[];
        for (final line in [..._rows, ..._columns]) {
          for (var i = 0; i < line.length; i++) {
            for (var k = i + 1; k < line.length; k++) {
              final a = line[i], z = line[k];
              if (num(a) != num(z)) continue;
              if (hid.isEmpty) {
                law([a, z], (v) => v[a] != 2 || v[z] != 2);
              } else {
                final ha = hid[a ~/ w], hz = hid[z ~/ w];
                law(
                  {a, z, ha, hz}.toList(),
                  (v) =>
                      v[a] != 2 ||
                      v[z] != 2 ||
                      v[ha] == 0 ||
                      v[hz] == 0 ||
                      v[ha] == a % w + 1 ||
                      v[hz] == z % w + 1,
                  show: [a, z],
                );
              }
            }
          }
        }
        for (var i = 0; i < hid.length; i++) {
          for (var k = i + 1; k < hid.length; k++) {
            law(
              [hid[i], hid[k]],
              (v) =>
                  v[hid[i]] == 0 ||
                  v[hid[k]] == 0 ||
                  num(i * w + v[hid[i]] - 1) != num(k * w + v[hid[k]] - 1),
              show: const [],
            );
          }
        }
        for (final (i, c) in b.clues.indexed) {
          if (c.kind != 'out') continue;
          final line = _from(c.at);
          law(line, (v) {
            var top = 0, seen = 0;
            for (final x in line) {
              if (v[x] == 0) return seen <= c.n;
              if (v[x] == 2 && num(x) > top) {
                top = num(x);
                seen++;
              }
            }
            return seen == c.n;
          }, clue: i);
        }
      case MixRule.swords:
        _swords();
      case MixRule.tawamurenga:
        _clear(const ['num']);
        for (final (i, c) in b.clues.indexed) {
          if (c.kind == 'num') {
            _count(near[c.at], _dark, c.n, c.n, clue: i, show: const []);
          }
        }
        for (final c in cells) {
          final r = _on(c, 'r'), rr = r < 0 ? -1 : _on(r, 'r');
          if (rr >= 0) {
            law([c, r, rr], (v) => v[c] != 1 || v[r] != 1 || v[rr] != 1);
          }
          final under = [
            for (final way in const ['c', 'b'])
              if (_on(c, way) case final x when x >= 0) x,
          ];
          if (c ~/ w < g.h - 1) {
            law(
              [c, ...under],
              (v) => v[c] != 1 || under.any((x) => v[x] != 2),
              show: [c],
            );
          }
        }
      case MixRule.hexaHungary:
        _clear(const ['num', 'way']);
        for (final r in regions) {
          _count(r, _dark, b.number, b.number);
          law(r, (v) => _whole(v, _dark, among: r), show: r);
        }
        for (final c in cells) {
          for (final x in near[c]) {
            if (x > c && owner[x] != owner[c]) {
              law([c, x], (v) => v[c] != 1 || v[x] != 1);
            }
          }
        }
        for (final (i, c) in b.clues.indexed) {
          if (c.kind == 'num') {
            _count(near[c.at], _dark, c.n, c.n, clue: i, show: const []);
          }
          if (c.kind == 'way') _nearest(i, c);
        }
      case MixRule.hexaIslands:
        _isles();
      case MixRule.binaryStars:
        _stars(_dark, among: [..._rows, ..._columns]);
        for (final (i, c) in b.clues.indexed) {
          if (c.kind != 'mid') continue;
          final wide = 2 * w - 1, x = c.at % wide, y = c.at ~/ wide;
          law(cells, (v) {
            for (final a in cells) {
              final zx = x - a % w, zy = y - a ~/ w;
              if (zx < 0 || zy < 0 || zx >= w || zy >= g.h) continue;
              final z = zy * w + zx;
              if (z > a && v[a] != 2 && v[z] != 2) return true;
            }
            return false;
          }, clue: i);
        }
      case MixRule.quadTents:
        _clear(const ['tre']);
        final trees = [
          for (final c in b.clues)
            if (c.kind == 'tre') c.at,
        ];
        _apart(_dark, corners: true);
        _count(cells, _dark, trees.length, trees.length);
        for (final c in cells) {
          if (!trees.contains(c) && !near[c].any(trees.contains)) _given(c, 2);
        }
        // Каждому дереву своя палатка: паросочетание.
        law(cells, (v) {
          final tents = [
            for (final c in cells)
              if (v[c] == 1) c,
          ];
          final of = <int, int>{};
          bool take(
            int from,
            List<int> to,
            bool Function(int) may,
            Set<int> seen,
          ) {
            for (final x in to) {
              if (!may(x) || !seen.add(x)) continue;
              if (of[x] == null || take(of[x]!, near[of[x]!], may, seen)) {
                of[x] = from;
                return true;
              }
            }
            return false;
          }

          for (final t in tents) {
            if (!take(t, near[t], trees.contains, {})) return false;
          }
          of.clear();
          for (final t in trees) {
            if (!take(t, near[t], (x) => v[x] != 2 && !trees.contains(x), {})) {
              return false;
            }
          }
          return true;
        });
        for (final (c, one, two) in _seams) {
          final i = clueAt[c];
          law(
            [...one, ...two],
            (v) {
              (int, int) span(List<int> line) => (
                line.where((x) => v[x] == 1).length,
                line.where((x) => v[x] != 2).length,
              );
              final (a, az) = span(one);
              final (z, zz) = span(two);
              if (i >= 0) {
                final k = b.clues[i].n;
                return a <= k && k <= az && z <= k && k <= zz;
              }
              return a <= zz && z <= az;
            },
            clue: i,
            show: [...one, ...two],
          );
        }
      case MixRule.hiddenMagnets:
        final hid = _veil(_rows[1]);
        final from = _rows[1].first % w;
        for (final r in regions) {
          law(
            r,
            (v) =>
                v[r[0]] == 0 ||
                v[r[1]] == 0 ||
                (v[r[0]] == 3 ? v[r[1]] == 3 : v[r[1]] == 3 - v[r[0]]),
          );
        }
        for (final c in cells) {
          for (final x in near[c]) {
            if (x > c) {
              law([c, x], (v) => v[c] == 0 || v[c] == 3 || v[c] != v[x]);
            }
          }
          final h = hid[c ~/ w - 1];
          law(
            [c, h],
            (v) => v[h] != c % w - from + 1 || v[c] != 3,
            show: const [],
          );
        }
        for (final (i, c) in b.clues.indexed) {
          if (c.kind != 'out') continue;
          final top = c.at < w || c.at % w == 0, sign = top ? 1 : 2;
          final line = _from(c.at);
          final veil = {for (final x in line) hid[x ~/ w - 1]}.toList();
          law([...line, ...veil], (v) {
            var low = 0, high = 0;
            for (final x in line) {
              final h = v[hid[x ~/ w - 1]];
              if (h == x % w - from + 1) continue;
              if (v[x] == sign) {
                high++;
                if (h > 0) low++;
              } else if (v[x] == 0) {
                high++;
              }
            }
            return low <= c.n && c.n <= high;
          }, clue: i);
        }
      case MixRule.oneWall:
        _joined(_dark);
        _joined(_light);
        for (final (i, c) in b.clues.indexed) {
          if (c.kind != 'num') continue;
          final cross = [
            for (final way in const ['u', 'r', 'd', 'l']) ...ray(c.at, way),
          ];
          law([c.at, ...cross], (v) {
            if (v[c.at] == 0) return true;
            var low = 0, high = 0;
            for (final x in cross) {
              if (v[x] == 3 - v[c.at]) low++;
              if (v[x] != v[c.at]) high++;
            }
            return low <= c.n && c.n <= high;
          }, clue: i);
        }
      case MixRule.bars:
        for (final (i, c) in b.clues.indexed) {
          if (c.kind != 'num') continue;
          final arms = [
            for (final way in const ['u', 'r', 'd', 'l']) ray(c.at, way),
          ];
          law([for (final a in arms) ...a], (v) {
            var low = 0, high = 0;
            for (final (k, arm) in arms.indexed) {
              final want = k.isOdd ? 1 : 2;
              var sure = true;
              for (final x in arm) {
                if (v[x] != want && v[x] != 0) break;
                if (v[x] == 0) sure = false;
                high++;
                if (sure) low++;
              }
            }
            return low <= c.n && c.n <= high;
          }, clue: i);
        }
      case MixRule.snakesLand:
        _snakes();
      case MixRule.traitorShade ||
          MixRule.traitorFleet ||
          MixRule.traitorNumbers:
        _traitors();
      case MixRule.easy123 ||
          MixRule.easyStars ||
          MixRule.easyPool ||
          MixRule.quadAbc:
        _easy();
      case MixRule.quadTowers || MixRule.sumTowers:
        for (final line in runs()) {
          _each(line, w ~/ 2);
        }
        final sum = rule == MixRule.sumTowers;
        for (final (c, one, two) in _seams) {
          final i = clueAt[c];
          if (sum && i < 0) continue;
          law(
            [...one, ...two],
            (v) {
              final (a, az) = _seen(v, one, sum: sum);
              final (z, zz) = _seen(v, two, sum: sum);
              if (i >= 0) {
                final k = b.clues[i].n;
                return a <= k && k <= az && z <= k && k <= zz;
              }
              return a <= zz && z <= az;
            },
            clue: i,
            show: [...one, ...two],
          );
        }
      case MixRule.hiddenTowers || MixRule.hiddenKropki:
        final from = rule == MixRule.hiddenTowers ? 1 : 0, side = w - 2 * from;
        _latin(side);
        final hid = _veil([for (var i = 0; i < side; i++) i]);
        int cell(int y, int x) => (y + from) * w + x + from;
        // Скрытые числа все разные.
        for (var y = 0; y < side; y++) {
          for (var z = y + 1; z < side; z++) {
            for (var x = 0; x < side; x++) {
              for (var t = 0; t < side; t++) {
                final a = cell(y, x), c = cell(z, t);
                law(
                  [a, c, hid[y], hid[z]],
                  (v) =>
                      v[hid[y]] != x + 1 ||
                      v[hid[z]] != t + 1 ||
                      v[a] == 0 ||
                      v[a] != v[c],
                  show: const [],
                );
              }
            }
          }
        }
        if (from == 1) {
          for (final (i, c) in b.clues.indexed) {
            if (c.kind != 'out') continue;
            final line = _from(c.at);
            final veil = {for (final x in line) hid[x ~/ w - 1]}.toList();
            law([...line, ...veil], (v) {
              if (veil.any((h) => v[h] == 0)) return true;
              final skip = line.indexWhere((x) => v[hid[x ~/ w - 1]] == x % w);
              final (low, high) = _seen(v, line, skip: skip);
              return low <= c.n && c.n <= high;
            }, clue: i);
          }
        } else {
          _kropki(hid);
        }
      case MixRule.niagara:
        _falls();
      case MixRule.ringKropki:
        _latin(w);
        _kropki(const []);
      case MixRule.hexKropki:
        for (final line in runs(hex: true)) {
          _distinct(line);
        }
        _kropki(const []);
      case MixRule.figures:
        _figures();
      case MixRule.doubleRipple || MixRule.rippleSuguru:
        for (final r in regions) {
          _distinct(r);
        }
        final kind = _division(2);
        _ripple(kind);
        if (rule == MixRule.rippleSuguru) {
          for (final c in cells) {
            for (final x in around[c]) {
              if (x < c) continue;
              final a = kind[owner[c]], z = kind[owner[x]];
              law(
                {c, x, a, z}.toList(),
                (v) => v[c] == 0 || v[c] != v[x] || v[a] != 2 || v[z] != 2,
                show: [c, x],
              );
            }
          }
        } else {
          law([kind.first], (v) => v[kind.first] != 2, show: const []);
        }
      case MixRule.kakuroStars:
        bool star(int x) => x == 10;
        _stars(
          star,
          among: [
            for (final line in [..._rows, ..._columns])
              if (line.isNotEmpty) line,
          ],
        );
        for (final word in runs()) {
          if (word.length > 1) _distinct(word, free: 10);
        }
        for (final (i, c) in b.clues.indexed) {
          if (c.kind != 'sum') continue;
          for (final (way, want) in [('r', c.n), ('d', int.parse(c.text))]) {
            if (want <= 0) continue;
            final word = ray(c.at, way);
            law(word, (v) {
              var sum = 0, open = 0;
              for (final x in word) {
                if (v[x] == 0) open++;
                if (v[x] < 10) sum += v[x];
              }
              return open == 0
                  ? sum == want
                  : sum <= want && sum + 9 * open >= want;
            }, clue: i);
          }
        }
      case MixRule.orbits:
        _latin(w);
        for (final (i, c) in b.clues.indexed) {
          if (c.kind != 'orb') continue;
          final out = c.text.split('-').map(int.parse).toList();
          law(
            [c.at, ...out],
            (v) {
              var sum = 0, open = 0;
              for (final x in out) {
                v[x] == 0 ? open++ : sum += v[x] - 1;
              }
              if (v[c.at] == 0) return sum < w;
              return open == 0 ? sum == v[c.at] - 1 : sum <= v[c.at] - 1;
            },
            clue: i,
            show: [c.at, ...out],
          );
        }
      case MixRule.pairsInRow:
        final rest = rule.idle(b), side = rule.side(b);
        bool full(int x) => x > 0 && x != rest;
        for (final line in [..._rows, ..._columns]) {
          if (line.isNotEmpty) _count(line, full, 2, 2);
        }
        _apart(full, corners: true);
        for (var k = 1; k <= 2 * side; k++) {
          _count(cells, (x) => x == k, 1, 1);
        }
        for (final (i, c) in b.clues.indexed) {
          if (c.kind != 'out') continue;
          final line = _from(c.at);
          law(line, (v) {
            var sum = 0, open = false;
            var got = 0;
            for (final x in line) {
              if (v[x] == 0) open = true;
              if (v[x] > 0 && v[x] < rest) {
                sum += v[x];
                got++;
              }
            }
            if (got == 2) return sum == c.n;
            return !open || sum < c.n && sum + (2 - got) * (rest - 1) >= c.n;
          }, clue: i);
        }
      case MixRule.candy:
        _candies();
      case MixRule.snail:
        _spiral();
      case MixRule.starSudoku:
        regions.forEach(_distinct);
        for (final lane in triLanes(g)) {
          _distinct([
            for (final c in lane)
              if (inside[c]) c,
          ]);
        }
      case MixRule.crissCross:
        _crossword();
      case MixRule.doubleCross:
        _crosses();
      case MixRule.story:
        _distinct(cells);
        for (final (i, c) in b.clues.indexed) {
          if (c.kind != 'pic') continue;
          law(
            [c.at],
            (v) => v[c.at] == 0 || v[c.at] == c.n,
            clue: i,
            show: [c.at],
          );
        }
    }
  }

  /// Каждый ряд клеток — одно число из списка, и каждое стоит один раз.
  void _crossword() {
    final words = [
      for (final w in b.words.skip(1))
        [for (final d in w.split('')) int.parse(d)],
    ];
    final lines = [
      for (final r in runs())
        if (r.length > 1) r,
    ];
    for (final (i, r) in lines.indexed) {
      final fit = [
        for (final w in words)
          if (w.length == r.length) w,
      ];
      bool may(List<int> v, List<int> w) {
        for (var k = 0; k < r.length; k++) {
          if (v[r[k]] != 0 && v[r[k]] != w[k]) return false;
        }
        return true;
      }

      law(r, (v) => fit.any((w) => may(v, w)));
      for (final z in lines.skip(i + 1)) {
        if (z.length != r.length) continue;
        law({...r, ...z}.toList(), (v) {
          for (var k = 0; k < r.length; k++) {
            if (v[r[k]] == 0 || v[r[k]] != v[z[k]]) return true;
          }
          return false;
        });
      }
    }
  }

  /// Пары чисел крест-накрест: общая цифра — на отмеченной клетке, чужие пары
  /// не касаются даже углом. Какая пара где стоит — скрытые величины.
  void _crosses() {
    final marks = [
      for (final c in b.clues)
        if (c.kind == 'cro') c.at,
    ];
    final pairs = [
      for (final p in b.words.skip(1))
        [
          for (final w in p.split('x'))
            [for (final d in w.split('')) int.parse(d)],
        ],
    ];
    final hidden = <int>[];
    final spots = <List<(int, Map<int, int>)>>[];
    for (final m in marks) {
      final own = <(int, Map<int, int>)>[];
      for (final (k, p) in pairs.indexed) {
        for (var i = 0; i < p[0].length; i++) {
          for (var q = 0; q < p[1].length; q++) {
            if (p[0][i] != p[1][q]) continue;
            final x = m % w - i, y = m ~/ w - q;
            if (x < 0 || y < 0) continue;
            if (x + p[0].length > w || y + p[1].length > g.h) continue;
            own.add((
              k,
              {
                for (final (e, d) in p[0].indexed) m - i + e: d,
                for (final (e, d) in p[1].indexed) m + (e - q) * w: d,
              },
            ));
          }
        }
      }
      spots.add(own);
      hidden.add(hide(own.length));
    }
    final rest = rule.idle(b);
    for (final (i, h) in hidden.indexed) {
      for (final (j, z) in hidden.indexed.skip(i + 1)) {
        final meet = [
          for (final a in spots[i])
            [
              for (final c in spots[j])
                a.$1 != c.$1 &&
                    !a.$2.keys.any(
                      (x) =>
                          c.$2.containsKey(x) ||
                          around[x].any(c.$2.containsKey),
                    ),
            ],
        ];
        law([h, z], (v) => v[h] == 0 || v[z] == 0 || meet[v[h] - 1][v[z] - 1]);
      }
      for (final c in cells) {
        final want = [for (final s in spots[i]) s.$2[c] ?? 0];
        if (want.every((d) => d == 0)) continue;
        law([c, h], (v) {
          if (v[c] == 0) return true;
          if (v[h] != 0) return want[v[h] - 1] == 0 || want[v[h] - 1] == v[c];
          return true;
        });
      }
    }
    for (final c in cells) {
      law([c, ...hidden], (v) {
        if (v[c] == 0 || v[c] == rest) {
          if (v[c] == 0) return true;
          // Пустая клетка не может лежать под числом.
          for (final (i, h) in hidden.indexed) {
            if (v[h] != 0 && spots[i][v[h] - 1].$2.containsKey(c)) return false;
          }
          return true;
        }
        for (final (i, h) in hidden.indexed) {
          if (v[h] == 0) {
            if (spots[i].any((s) => s.$2[c] == v[c])) return true;
          } else if (spots[i][v[h] - 1].$2[c] == v[c]) {
            return true;
          }
        }
        return false;
      });
    }
  }

  /// Стрелки: в какие стороны ближайшая тёмная клетка ближе всего.
  void _nearest(int i, LoopClue c) {
    final rays = {
      for (final way in mixHexWays) way: ray(c.at, way, through: true),
    };
    law({for (final r in rays.values) ...r}.toList(), (v) {
      var best = 99;
      for (final way in c.text.split('')) {
        final k = rays[way]!.indexWhere((x) => v[x] != 2);
        if (k < 0) return false;
      }
      for (final r in rays.values) {
        final k = r.indexWhere((x) => v[x] != 2);
        if (k >= 0 && v[r[k]] == 1 && k < best) best = k;
      }
      for (final MapEntry(key: way, value: r) in rays.entries) {
        final k = r.indexWhere((x) => v[x] != 2);
        if (c.text.contains(way)) {
          if (k > best) return false;
        } else if (k >= 0 && v[r[k]] == 1) {
          // Чужая сторона не ближе и не вровень с названными.
          if (c.text.split('').any((z) {
            final m = rays[z]!.indexWhere((x) => v[x] == 1);
            return m >= k &&
                rays[z]!.take(k + 1).every((x) => v[x] == 2 || v[x] == 1);
          })) {
            return false;
          }
        }
      }
      return true;
    }, clue: i);
  }

  void _kropki(List<int> hid) {
    final signs = _signs;
    final clue = {
      for (final (i, c) in b.clues.indexed)
        if (c.kind == 'dot') '${c.at}${c.text[0]}': i,
    };
    for (final c in cells) {
      for (final way in rule.hex ? const ['r', 'b', 'c'] : const ['r', 'd']) {
        final x = _on(c, way);
        if (x < 0 || x == c) continue;
        final sign = signs['$c$way'];
        final veil = hid.isEmpty
            ? const <int>[]
            : {hid[c ~/ w], hid[x ~/ w]}.toList();
        law(
          [c, x, ...veil],
          (v) {
            final a = v[c], z = v[x];
            if (hid.isNotEmpty) {
              if (veil.any((h) => v[h] == 0)) {
                return true;
              }
              if (v[hid[c ~/ w]] == c % w + 1 || v[hid[x ~/ w]] == x % w + 1) {
                return sign == null;
              }
            }
            if (a == 0 || z == 0) return true;
            return switch (sign) {
              'w' => MixLaws._white(a, z),
              'b' => MixLaws._black(a, z),
              _ =>
                b.number == 0 ||
                    rule.hex ||
                    !MixLaws._white(a, z) && !MixLaws._black(a, z),
            };
          },
          clue: clue['$c$way'] ?? -1,
          show: [c, x],
        );
      }
    }
  }

  void _easy() {
    final stars = rule == MixRule.easyStars;
    final lines = rule == MixRule.quadAbc
        ? runs()
        : [
            for (final line in [..._rows, ..._columns])
              if (line.isNotEmpty) line,
            if (stars) ...regions,
          ];
    if (stars) _stars((x) => x == 4, among: lines);
    for (final line in lines) {
      for (var k = 1; k <= 3; k++) {
        _count(line, (x) => x == k, 1, 1);
      }
    }
    if (rule == MixRule.quadAbc) {
      for (final (c, one, two) in _seams) {
        final i = clueAt[c];
        law(
          [...one, ...two],
          (v) {
            final a = _first(v, one, 3), z = _first(v, two, 3);
            if (i >= 0) {
              final k = b.clues[i].n;
              return (a == 0 || a == k) && (z == 0 || z == k);
            }
            return a == 0 || z == 0 || a == z;
          },
          clue: i,
          show: [...one, ...two],
        );
      }
      return;
    }
    for (final (i, c) in b.clues.indexed) {
      if (c.kind == 'out') {
        final line = _from(c.at);
        law(line, (v) {
          final a = _first(v, line, 3);
          return a == 0 || a == c.n;
        }, clue: i);
      }
      if (c.kind == 'pool') {
        final arms = [
          for (final way in const ['u', 'r', 'd', 'l'])
            ray(c.at, way, through: true),
        ];
        law({for (final a in arms) ...a}.toList(), (v) {
          final left = c.text.split('.').map(int.parse).toList();
          var open = 0;
          for (final a in arms) {
            final k = _first(v, a, 3);
            if (k == 0) open++;
            if (k > 0 && !left.remove(k)) return false;
          }
          return left.length <= open;
        }, clue: i);
      }
    }
  }

  /// Буквы вместо чисел: значение буквы — скрытая величина.
  void _coded() {
    final letters = {
      for (final c in b.clues)
        for (final x in c.text.split(''))
          if ('ABCDEFGHJK'.contains(x)) x,
    }.toList()..sort();
    final code = {
      for (final l in letters) l: hide(rule == MixRule.codedPair ? 9 : 8),
    };
    _distinct(code.values.toList());
    _clear(const ['let', 'see', 'tapa']);
    final half = rule == MixRule.codedPair ? w * w : 0;
    if (half > 0) {
      final top = cells.where((c) => c < half).toList();
      final low = cells.where((c) => c > half).toList();
      for (final c in top) {
        for (final x in near[c]) {
          if (x > c) law([c, x], (v) => v[c] != 1 || v[x] != 1);
        }
      }
      law(cells, (v) => _whole(v, _light, among: top));
      law(cells, (v) => _whole(v, _dark, among: low));
      for (final q in squares) {
        if (q.first > half) law(q, (v) => q.any((c) => v[c] != 1));
      }
    } else {
      _wall();
    }
    for (final (i, c) in b.clues.indexed) {
      if (c.kind == 'see') {
        // Сколько клеток нужного цвета тянется от числа без разрыва.
        final want = half > 0 ? 2 : 1, own = half > 0 ? 1 : 0;
        final arms = [
          for (final way in const ['u', 'r', 'd', 'l']) ray(c.at, way),
        ];
        final h = code[c.text]!;
        law([for (final a in arms) ...a, h], (v) {
          var low = own, high = own;
          for (final a in arms) {
            var sure = true;
            for (final x in a) {
              if (v[x] != want && v[x] != 0) break;
              if (v[x] == 0) sure = false;
              high++;
              if (sure) low++;
            }
          }
          return v[h] == 0 ? high > 0 : low <= v[h] && v[h] <= high;
        }, clue: i);
      }
      if (c.kind == 'let') {
        // «Тапа» буквами; в «Стражах» буква ещё и смотрит в сторону.
        final parts = c.text.split('.');
        final hs = [for (final p in parts) code[p[0]]!];
        final ring = around[c.at];
        law(
          [
            for (final x in ring)
              if (x >= 0) x,
            ...hs.toSet(),
          ],
          (v) {
            if (hs.any((h) => v[h] == 0)) return true;
            final want = [for (final h in hs) v[h]];
            final now = [for (final x in ring) x < 0 ? 2 : v[x]];
            return _rings['${want.join('.')}/010/${now.join()}'] ??= ringHolds(
              want,
              now,
              const [0, 1, 0],
            );
          },
          clue: i,
        );
        if (rule != MixRule.tapaGuard) continue;
        for (final (k, p) in parts.indexed) {
          final ways = p.length > 1 ? [p[1]] : const ['u', 'r', 'd', 'l'];
          final rays = [for (final way in ways) ray(c.at, way)];
          law(
            [
              ...{for (final r in rays) ...r},
              hs[k],
            ],
            (v) {
              if (v[hs[k]] == 0) return true;
              return rays.any((r) {
                final low = r.where((x) => v[x] == 1).length;
                final high = r.where((x) => v[x] != 2).length;
                return low <= v[hs[k]] && v[hs[k]] <= high;
              });
            },
            clue: i,
          );
        }
      }
      if (c.kind == 'cln') {
        // Два поля в рамках закрашены одинаково.
        final two = c.text.split('-').map(int.parse).toList();
        law(
          two,
          (v) => v[two[0]] == 0 || v[two[1]] == 0 || v[two[0]] == v[two[1]],
        );
      }
    }
  }

  /// Не больше пяти клеток куска: дальше считать незачем.
  Set<int> _some(int from, bool Function(int) take) {
    final seen = {from}, queue = [from];
    while (queue.isNotEmpty && seen.length < 5) {
      for (final x in near[queue.removeLast()]) {
        if (take(x) && seen.add(x)) queue.add(x);
      }
    }
    return seen;
  }

  void _guards() {
    _clear(const ['gua']);
    _wall();
    final shape = [for (var c = 0; c < n; c++) inside[c] ? hide(5) : -1];
    // 1 L, 2 I, 3 T, 4 S, 5 — клетка светлая.
    final forms = {
      mixShape(const [(0, 0), (0, 1), (0, 2), (1, 2)]): 1,
      mixShape(const [(0, 0), (0, 1), (0, 2), (0, 3)]): 2,
      mixShape(const [(0, 0), (1, 0), (2, 0), (1, 1)]): 3,
      mixShape(const [(0, 0), (1, 0), (1, 1), (2, 1)]): 4,
    };
    for (final c in cells) {
      final h = shape[c];
      law(
        [c, h],
        (v) => v[c] == 0 || v[h] == 0 || (v[c] == 2) == (v[h] == 5),
        show: const [],
      );
      // Одинаковые буквы рядом — одна и та же фигура.
      final close = {c};
      for (var i = 0; i < 4; i++) {
        close.addAll([
          for (final x in [...close]) ...near[x],
        ]);
      }
      law([for (final x in close) shape[x]], (v) {
        final k = v[h];
        if (k == 0 || k == 5) return true;
        final own = _some(c, (x) => v[shape[x]] == k);
        if (own.length > 4) return false;
        if (own.length == 4) return forms[mixShape(_at(own))] == k;
        return _some(c, (x) => v[shape[x]] == k || v[shape[x]] == 0).length >=
            4;
      }, show: const []);
    }
    for (final (i, c) in b.clues.indexed) {
      if (c.kind != 'gua') continue;
      final arms = [
        for (final way in const ['u', 'r', 'd', 'l']) ray(c.at, way),
      ];
      law(
        [
          for (final a in arms) ...a,
          for (final a in arms)
            for (final x in a) shape[x],
        ],
        (v) {
          final left = [
            for (final x in c.text.split(''))
              if (x != '-') 'LITS'.indexOf(x) + 1,
          ];
          var open = 0;
          for (final a in arms) {
            var got = -1;
            for (final x in a) {
              if (v[x] == 2) continue;
              got = v[x] == 0 ? 0 : v[shape[x]];
              break;
            }
            if (got == 0) open++;
            if (got > 0 && !left.remove(got)) return false;
          }
          return left.length <= open;
        },
        clue: i,
      );
    }
  }

  void _clones() {
    _noSquare(_light);
    for (final (i, r) in regions.indexed) {
      law(r, (v) => r.any((c) => v[c] != 2), show: r);
      final rim = {for (final c in r) ...near[c].where((x) => owner[x] != i)};
      final far = {for (final c in rim) ...regions[owner[c]]};
      bool closed(List<int> v, Iterable<int> cells) =>
          cells.every((c) => v[c] != 0);
      final clue = [
        for (final (k, c) in b.clues.indexed)
          if (c.kind == 'grp' && owner[c.at] == i) k,
      ];
      law(
        r,
        (v) {
          if (!closed(v, r)) return true;
          final own = parts(v, _dark, among: r);
          if ({for (final p in own) mixShape(_at(p))}.length > 1) return false;
          if (clue.isEmpty) return true;
          final want = _nums(b.clues[clue.first].text);
          return (own.map((p) => p.length).toList()..sort()).join('.') ==
              (want..sort()).join('.');
        },
        clue: clue.firstOrNull ?? -1,
        show: r,
      );
      law({...r, ...far}.toList(), (v) {
        if (!closed(v, r)) return true;
        final own = parts(v, _dark, among: r);
        final touch = {
          for (final c in rim)
            if (v[c] == 1 && near[c].any((x) => owner[x] == i && v[x] == 1)) c,
        };
        if (own.length > 1) return touch.isEmpty;
        final others = <String>{};
        String? form;
        for (final c in touch) {
          final home = regions[owner[c]];
          final p = parts(
            v,
            _dark,
            among: home,
          ).firstWhere((p) => p.contains(c));
          others.add('${owner[c]}/${p.reduce((a, z) => a < z ? a : z)}');
          if (closed(v, home)) form = mixShape(_at(p));
          if (form != null && form != mixShape(_at(own.first))) return false;
        }
        if (!closed(v, rim)) {
          return {for (final c in touch) owner[c]}.length <= 1;
        }
        if (!closed(v, far)) return touch.isNotEmpty;
        return others.length == 1;
      }, show: r);
    }
  }

  /// Три закраски на одном поле: чья область — скрыто.
  void _three() {
    final kind = _division(3);
    int of(int c) => kind[owner[c]];
    for (final (i, c) in b.clues.indexed) {
      if (c.kind == 'cnt') {
        _count(regions[owner[c.at]], _dark, c.n, c.n, clue: i, show: const []);
      }
    }
    (int, bool) size(List<int> v, int r) {
      final dark = regions[r].where((c) => v[c] == 1).length;
      return (dark, regions[r].every((c) => v[c] != 0));
    }

    for (final c in cells) {
      for (final x in near[c]) {
        if (x < c) continue;
        final a = owner[c], z = owner[x];
        law({c, x, ...regions[a], ...regions[z], of(c), of(x)}.toList(), (v) {
          if (v[c] != 1 || v[x] != 1 || v[of(c)] == 0 || v[of(c)] != v[of(x)]) {
            return true;
          }
          if (v[of(c)] == 1) return false;
          if (a == z) return true;
          if (v[of(c)] == 2) return false;
          final (one, ready) = size(v, a);
          final (two, done) = size(v, z);
          return !ready || !done || one != two;
        }, show: [c, x]);
      }
    }
    for (final (i, r) in regions.indexed) {
      final h = kind[i];
      law([...r, h], (v) {
        if (v[h] < 2) return true;
        return r.any((c) => v[c] != 2) && _whole(v, _dark, among: r);
      }, show: r);
      for (var k = i + 1; k < regions.length; k++) {
        if (!r.any((c) => near[c].any((x) => owner[x] == k))) continue;
        law([...r, ...regions[k], h, kind[k]], (v) {
          if (v[h] != 2 || v[kind[k]] != 2) return true;
          final (one, ready) = size(v, i);
          final (two, done) = size(v, k);
          return !ready || !done || one != two;
        }, show: [...r, ...regions[k]]);
      }
    }
    for (final q in squares) {
      law(
        {...q, for (final c in q) of(c)}.toList(),
        (v) => q.any((c) => v[c] != 1) || q.any((c) => v[of(c)] != 3),
        show: q,
      );
    }
    law([...cells, ...kind], (v) {
      if (kind.any((h) => v[h] == 0)) return true;
      final one = cells.where((c) => v[of(c)] == 1),
          three = cells.where((c) => v[of(c)] == 3);
      return _whole(v, _light, among: one) && _whole(v, _dark, among: three);
    });
    for (final line in runs()) {
      for (var i = 0; i < line.length; i++) {
        // Самый короткий отрезок через две границы.
        var walls = 0;
        for (var k = i + 1; k < line.length; k++) {
          if (owner[line[k]] != owner[line[k - 1]]) walls++;
          if (walls < 2) continue;
          final part = line.sublist(i, k + 1);
          if (owner[line[i]] != owner[line[i + 1]]) {
            law(
              {...part, for (final c in part) of(c)}.toList(),
              (v) =>
                  part.any((c) => v[c] != 2) || part.any((c) => v[of(c)] != 1),
              show: part,
            );
          }
          break;
        }
      }
    }
  }

  void _swords() {
    _clear(const ['swo']);
    for (final (i, c) in b.clues.indexed) {
      if (c.kind == 'out') {
        _count(_from(c.at), _dark, c.n, c.n, clue: i, show: const []);
      }
    }
    final ends = <(int, int, int)>[];
    for (final (i, c) in b.clues.indexed) {
      if (c.kind != 'swo') continue;
      final far = _on(c.at, c.text),
          close = _on(
            c.at,
            const {'u': 'd', 'd': 'u', 'l': 'r', 'r': 'l'}[c.text]!,
          );
      ends.add((i, far, close));
      _given(far, 1);
      _given(close, 1);
    }
    law(cells, (v) {
      final tips = <int, int>{};
      for (final (i, a, z) in ends) {
        for (final c in [a, z]) {
          if (tips[c] != null) return false; // На клетку смотрит один меч.
          tips[c] = i;
        }
      }
      for (final p in parts(v, _dark)) {
        final own = p.where(tips.containsKey).length;
        if (own > 1) return false;
        if (own == 0 && !flood(p.first, (x) => v[x] != 2).any(tips.containsKey)) {
          return false;
        }
      }
      return true;
    });
    for (final (i, a, z) in ends) {
      law(cells, (v) {
        final al = flood(a, (x) => v[x] == 1).length,
            ah = flood(a, (x) => v[x] != 2).length;
        final zl = flood(z, (x) => v[x] == 1).length,
            zh = flood(z, (x) => v[x] != 2).length;
        for (var k = zl; k <= zh; k++) {
          if (al <= 2 * k && 2 * k <= ah) return true;
        }
        return false;
      }, clue: i);
    }
  }

  void _isles() {
    final bank = b.words.skip(1).toList();
    for (final (i, c) in b.clues.indexed) {
      if (c.kind != 'way') continue;
      final rays = {
        for (final way in mixHexWays)
          if (_on(c.at, way) >= 0) way: ray(c.at, way),
      };
      law({for (final r in rays.values) ...r}.toList(), (v) {
        final span = {
          for (final e in rays.entries)
            e.key: (
              e.value.where((x) => v[x] == 1).length,
              e.value.where((x) => v[x] != 2).length,
            ),
        };
        for (final way in c.text.split('')) {
          final (_, high) = span[way]!;
          if (high < 1) return false;
          for (final e in span.entries) {
            final (low, _) = e.value;
            if (c.text.contains(e.key) ? low > high : low >= high) return false;
          }
        }
        return true;
      }, clue: i);
    }
    final total = bank.fold(0, (s, x) => s + x.split('.').length);
    _count(cells, _dark, total, total);
    law(cells, (v) {
      final left = [...bank];
      for (final p in parts(v, _dark)) {
        final open = p.any((c) => near[c].any((x) => v[x] == 0));
        if (open) {
          if (!left.any((x) => x.split('.').length >= p.length)) return false;
        } else if (!left.remove(hexShape(p, w))) {
          return false;
        }
      }
      return true;
    });
  }

  void _snakes() {
    _clear(const ['num']);
    _wall();
    for (final c in cells) {
      law(
        [c, ...near[c]],
        (v) => v[c] != 2 || near[c].where((x) => v[x] == 2).length <= 2,
        show: [c],
      );
      if (clueAt[c] >= 0 && b.clues[clueAt[c]].kind == 'num') {
        law(
          [c, ...near[c]],
          (v) => near[c].where((x) => v[x] == 2).length <= 1,
          clue: clueAt[c],
        );
      }
    }
    law(cells, (v) {
      for (final p in parts(v, _light)) {
        final heads = p
            .where((c) => clueAt[c] >= 0 && b.clues[clueAt[c]].kind == 'num')
            .toList();
        if (heads.length > 1) return false;
        final wide = flood(p.first, (x) => v[x] != 1);
        final all = wide.where(
          (c) => clueAt[c] >= 0 && b.clues[clueAt[c]].kind == 'num',
        );
        if (all.isEmpty) return false;
        final open = p.any((c) => near[c].any((x) => v[x] == 0));
        if (heads.length == 1) {
          final want = b.clues[clueAt[heads.single]].n;
          if (p.length > want ||
              wide.length < want ||
              !open && p.length != want) {
            return false;
          }
        }
        if (open) continue;
        // Готовая змея: дорожка, которая не касается себя даже углом.
        final ends = p.where((c) => near[c].where((x) => v[x] == 2).length < 2);
        if (p.length > 1 && ends.length != 2) return false;
        for (final c in p) {
          for (final x in around[c]) {
            if (x < 0 || v[x] != 2 || near[c].contains(x) || !p.contains(x)) {
              continue;
            }
            // Углом касаются только через общего соседа по дорожке.
            if (!near[c].any((z) => v[z] == 2 && near[x].contains(z))) {
              return false;
            }
          }
        }
      }
      return true;
    });
  }

  void _traitors() {
    final liar = hide(4);
    final own = <int, List<bool Function(List<int>)>>{};
    void rule4(
      int k,
      List<int> scope,
      bool Function(List<int> v) holds, {
      int clue = -1,
      List<int>? show,
    }) {
      (own[k] ??= []).add(holds);
      law(
        [...scope, liar],
        (v) => v[liar] == 0 || v[liar] == k || holds(v),
        clue: clue,
        show: show,
      );
    }

    switch (rule) {
      case MixRule.traitorNumbers:
        _latin(w - 2);
        for (final (i, c) in b.clues.indexed) {
          switch (c.kind) {
            case 'less':
              final x = _on(c.at, c.text);
              law(
                [c.at, x],
                (v) => v[c.at] == 0 || v[x] == 0 || v[c.at] < v[x],
                clue: i,
                show: [c.at, x],
              );
            case 'out':
              final line = _from(c.at);
              rule4(2, line, (v) {
                final (low, high) = _seen(v, line);
                return low <= c.n && c.n <= high;
              }, clue: i);
              final two = line.take(2).toList();
              rule4(
                3,
                two,
                (v) => two.any((x) => v[x] == c.n || v[x] == 0),
                clue: i,
              );
            case 'cage':
              final x = _on(c.at, c.text);
              rule4(
                4,
                [c.at, x],
                (v) => v[c.at] == 0 || v[x] == 0 || (v[c.at] + v[x]).isOdd,
                clue: i,
                show: [c.at, x],
              );
          }
        }
        for (final line in runs()) {
          for (var i = 0; i + 3 <= line.length; i++) {
            final three = line.sublist(i, i + 3);
            rule4(1, three, (v) {
              if (three.any((c) => v[c] == 0)) return true;
              final odd = three.where((c) => v[c].isOdd).length;
              return odd != 0 && odd != 3;
            }, show: three);
          }
        }
      case MixRule.traitorShade:
        _clear(const ['ring']);
        _joined(_dark);
        for (final (i, c) in b.clues.indexed) {
          if (c.kind == 'cnt') {
            final r = regions[owner[c.at]];
            rule4(
              2,
              r,
              (v) =>
                  r.where((x) => v[x] == 1).length <= c.n &&
                  r.where((x) => v[x] != 2).length >= c.n,
              clue: i,
            );
          }
          if (c.kind != 'ring') continue;
          final ring = [
            for (final x in around[c.at])
              if (x >= 0) x,
          ];
          rule4(
            1,
            ring,
            (v) =>
                ring.where((x) => v[x] == 1).length <= c.n &&
                ring.where((x) => v[x] != 2).length >= c.n,
            clue: i,
          );
          final arms = [
            for (final way in const ['u', 'r', 'd', 'l']) ray(c.at, way),
          ];
          rule4(3, [for (final a in arms) ...a], (v) {
            var low = 0, high = 0;
            for (final a in arms) {
              low += a.takeWhile((x) => v[x] == 1).length;
              high += a.takeWhile((x) => v[x] != 2).length;
            }
            return low <= c.n && c.n <= high;
          }, clue: i);
        }
        for (final line in runs()) {
          for (var i = 0; i + 4 <= line.length; i++) {
            final four = line.sublist(i, i + 4);
            rule4(4, four, (v) => four.any((c) => v[c] != 1), show: four);
          }
        }
      default:
        _clear(const ['num']);
        for (final c in cells) {
          for (final way in const ['b', 'c']) {
            final x = _on(c, way);
            if (x < 0) continue;
            final (one, two) = way == 'b'
                ? (_on(c, 'r'), _on(c, 'd'))
                : (_on(c, 'l'), _on(c, 'd'));
            // Корабль прямой; наискосок касаться нельзя, пока не предал закон 3.
            for (final q in [one, two]) {
              if (q >= 0) {
                law([c, x, q], (v) => v[c] != 1 || v[x] != 1 || v[q] != 1);
              }
            }
            rule4(3, [c, x], (v) => v[c] != 1 || v[x] != 1, show: [c, x]);
          }
        }
        for (final (i, c) in b.clues.indexed) {
          if (c.kind == 'num') {
            final ring = [
              for (final x in around[c.at])
                if (x >= 0) x,
            ];
            rule4(
              1,
              ring,
              (v) =>
                  ring.where((x) => v[x] == 1).length <= c.n &&
                  ring.where((x) => v[x] != 2).length >= c.n,
              clue: i,
            );
          }
          if (c.kind == 'out') {
            final line = _from(c.at);
            rule4(
              2,
              line,
              (v) =>
                  line.where((x) => v[x] == 1).length <= c.n &&
                  line.where((x) => v[x] != 2).length >= c.n,
              clue: i,
            );
          }
        }
        final fleet = [for (final x in b.words.skip(1)) int.parse(x)];
        final total = fleet.fold(0, (s, x) => s + x);
        law([...cells, liar], (v) {
          final most = v[liar] == 4 || v[liar] == 0
              ? total + fleet.reduce((a, z) => a > z ? a : z)
              : total;
          final low = cells.where((c) => v[c] == 1).length,
              high = cells.where((c) => v[c] != 2).length;
          if (low > most || high < total) return false;
          if (cells.any((c) => v[c] == 0) || v[liar] == 0) return true;
          final left = [...fleet];
          final extra = <int>[];
          for (final p in parts(v, _dark)) {
            if (!left.remove(p.length)) extra.add(p.length);
          }
          if (left.isNotEmpty) return false;
          return v[liar] == 4
              ? extra.length == 1 && fleet.contains(extra.single)
              : extra.isEmpty;
        });
    }
    // Предатель действительно нарушен, иначе не ясно, кто он.
    law([...cells, liar], (v) {
      if (v[liar] == 0 || cells.any((c) => v[c] == 0)) return true;
      final list = own[v[liar]];
      // Правила, которого на поле нет, предателем не назвать.
      return list == null ? b.clues.isEmpty : !list.every((f) => f(v));
    });
  }

  void _falls() {
    final side = g.h, top = side - 1;
    for (final line in runs()) {
      // Поток посередине в ряды не входит.
      final own = line.where((c) => c % w != side).toList();
      for (final part in [
        own.where((c) => c % w < side).toList(),
        own.where((c) => c % w > side).toList(),
      ]) {
        if (part.length == side) _each(part, top);
      }
    }
    for (final (i, c) in b.clues.indexed) {
      if (c.kind != 'fall') continue;
      final left = [for (var x = side - 1; x >= 0; x--) c.at - side + x];
      final right = [for (var x = 1; x <= side; x++) c.at + x];
      law([c.at, ...left, ...right], (v) {
        if (v[c.at] == 0) return true;
        final (low, high) = _seen(
          v,
          v[c.at] == 1 ? left : right,
          off: (x) => x == side,
        );
        return low <= c.n && c.n <= high;
      }, clue: i);
    }
  }

  void _figures() {
    final side = w - 1, black = side - 1;
    for (final line in [..._rows, ..._columns]) {
      if (line.isEmpty) continue;
      _distinct(line, free: black);
      _count(line, (x) => x == black, 2, 2);
    }
    for (final (i, c) in b.clues.indexed) {
      if (c.kind != 'fig') continue;
      final line = _from(c.at);
      final want = c.text.replaceAll('_', ' ').replaceAll('x', ':');
      law(line, (v) {
        if (line.any((x) => v[x] == 0)) return true;
        final a = line.indexWhere((x) => v[x] == black);
        final z = line.lastIndexWhere((x) => v[x] == black);
        var set = 0;
        for (final x in line.sublist(a + 1, z < a + 1 ? a + 1 : z)) {
          set |= 1 << v[x] - 1;
        }
        return set == 0 ? want == '-' : mixOutlines(set).contains(want);
      }, clue: i);
    }
  }

  void _candies() {
    bool made(List<int> v, int a, int z, int goal) {
      // После обмена клетка [goal] стоит в тройке одинаковых.
      int at(int c) => c == a
          ? v[z]
          : c == z
          ? v[a]
          : v[c];
      for (final (p, q) in const [('l', 'r'), ('u', 'd')]) {
        var len = 1;
        for (final way in [p, q]) {
          for (
            var x = _on(goal, way);
            x >= 0 && at(x) == at(goal);
            x = _on(x, way)
          ) {
            len++;
          }
        }
        if (len > 2) return true;
      }
      return false;
    }

    for (final line in runs()) {
      for (var i = 0; i + 3 <= line.length; i++) {
        final three = line.sublist(i, i + 3);
        law(
          three,
          (v) =>
              v[three[0]] == 0 ||
              v[three[0]] != v[three[1]] ||
              v[three[1]] != v[three[2]],
        );
      }
    }
    for (final c in cells) {
      final close = <int>{c};
      for (var k = 0; k < 3; k++) {
        close.addAll([
          for (final x in [...close]) ...near[x],
        ]);
      }
      law(close.toList(), (v) {
        if (close.any((x) => v[x] == 0)) return true;
        for (final a in close) {
          for (final z in near[a]) {
            if (z < a || !close.contains(z) || v[a] == v[z]) continue;
            // Буква клетки либо остаётся на месте, либо переезжает сама.
            final goal = a == c
                ? z
                : z == c
                ? a
                : c;
            if (made(v, a, z, goal)) return true;
          }
        }
        return false;
      }, show: [c]);
    }
    for (final (i, c) in b.clues.indexed) {
      if (c.kind != 'out') continue;
      final line = (c.at < w ? _columns[c.at] : _rows[c.at ~/ w]);
      law(line, (v) {
        final have = {for (final x in line) v[x]}..remove(0);
        final open = line.where((x) => v[x] == 0).length;
        return have.length <= c.n && have.length + open >= c.n;
      }, clue: i);
    }
  }

  void _spiral() {
    final top = b.number, rest = top + 1;
    for (final line in [..._rows, ..._columns]) {
      _each(line, top);
    }
    final path = snailPath(w);
    law(path, (v) {
      // Какая буква может быть следующей после разобранной части пути.
      var can = {1};
      for (final c in path) {
        final next = <int>{};
        for (final k in can) {
          if (v[c] == 0 || v[c] == rest) next.add(k);
          if (v[c] == 0 || v[c] == k) next.add(k % top + 1);
        }
        if (next.isEmpty) return false;
        can = next;
      }
      return can.contains(1);
    }, show: const []);
  }
}

/// Дорога улитки: от левого верхнего угла по кругу внутрь.
List<int> snailPath(int w) {
  final out = <int>[];
  var x0 = 0, y0 = 0, x1 = w - 1, y1 = w - 1;
  while (x0 <= x1 && y0 <= y1) {
    for (var x = x0; x <= x1; x++) {
      out.add(y0 * w + x);
    }
    for (var y = y0 + 1; y <= y1; y++) {
      out.add(y * w + x1);
    }
    if (y1 > y0) {
      for (var x = x1 - 1; x >= x0; x--) {
        out.add(y1 * w + x);
      }
    }
    if (x1 > x0) {
      for (var y = y1 - 1; y > y0; y--) {
        out.add(y * w + x0);
      }
    }
    x0++;
    y0++;
    x1--;
    y1--;
  }
  return out;
}

/// Форма из шестиугольников: поворот можно, отражение нельзя.
String hexShape(Iterable<int> cells, int w) {
  // Сдвинутые ряды переводятся в косые оси.
  var at = [
    for (final c in cells) (c % w - (c ~/ w - (c ~/ w & 1)) ~/ 2, c ~/ w),
  ];
  final all = <String>[];
  for (var t = 0; t < 6; t++) {
    at = [for (final (q, r) in at) (-r, q + r)];
    final left = at.map((p) => p.$1).reduce((a, z) => a < z ? a : z);
    final top = at.map((p) => p.$2).reduce((a, z) => a < z ? a : z);
    all.add(
      ([for (final (q, r) in at) '${q - left}:${r - top}']..sort()).join('.'),
    );
  }
  return (all..sort()).first;
}
