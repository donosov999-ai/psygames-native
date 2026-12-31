// Банк досок «чемпионатных областей»: dart run tools/gen_world_regions.dart <режим|all> [зерно]
//
// Для доски выписываются все области, которые правило допускает само по себе,
// и ими точно покрывается поле. Единственность — по полному перебору покрытий.
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/regions.dart';

class TooDeep implements Exception {}

class Gen {
  Gen(this.rule, int seed) : rng = Random(seed);
  final RegionRule rule;
  final Random rng;
  int _budget = 0;
  T pick<T>(List<T> list) => list[rng.nextInt(list.length)];
  void _tick() {
    if (--_budget < 0) throw TooDeep();
  }

  List<int> _cells(int mask) => [
    for (var m = mask; m != 0; m &= m - 1) (m & -m).bitLength - 1,
  ];

  int get _largest => switch (rule) {
    RegionRule.pentominousDeshon => 5,
    RegionRule.sashigane || RegionRule.sashiganeDeshon => 11,
    RegionRule.doubleChoco || RegionRule.doubleChocoDeshon => 12,
    RegionRule.geminiRegions => 8,
    _ => 36,
  };

  /// Все связные наборы клеток, у которых младшая клетка — [start].
  /// Обход Редельмайера: каждый набор встречается ровно один раз.
  void _connected(
    LoopGrid g,
    int start,
    int largest,
    void Function(int mask) visit, {
    bool Function(int mask)? grow,
  }) {
    void go(int shape, List<int> border, int seen, int size) {
      _tick();
      visit(shape);
      if (size == largest || grow != null && !grow(shape)) return;
      final open = [...border];
      while (open.isNotEmpty) {
        final c = open.removeLast();
        final fresh = [
          for (final n in g.neighbours(c))
            if (n > start && seen >> n & 1 == 0) n,
        ];
        var nextSeen = seen;
        for (final n in fresh) {
          nextSeen |= 1 << n;
        }
        go(shape | 1 << c, [...open, ...fresh], nextSeen, size + 1);
      }
    }

    final near = [
      for (final n in g.neighbours(start))
        if (n > start) n,
    ];
    var seen = (1 << start + 1) - 1;
    for (final n in near) {
      seen |= 1 << n;
    }
    go(1 << start, near, seen, 1);
  }

  Iterable<int> _corners(LoopGrid g, int start) sync* {
    // Уголки перечисляются от угла; берём те, где start — младшая клетка.
    for (var corner = 0; corner < g.size; corner++) {
      for (final v in const [loopUp, loopDown]) {
        for (final h in const [loopLeft, loopRight]) {
          var up = 1 << corner;
          for (final a in g.ray(corner, v)) {
            up |= 1 << a;
            var all = up;
            for (final b in g.ray(corner, h)) {
              all |= 1 << b;
              if ((all & -all).bitLength - 1 == start) yield all;
            }
          }
        }
      }
    }
  }

  List<List<int>> pieces(LoopBoard b) {
    final g = b.grid;
    final out = List.generate(g.size, (_) => <int>[]);
    for (var start = 0; start < g.size; start++) {
      void keep(int mask) {
        if (rule.regionOk(b, _cells(mask))) out[start].add(mask);
      }

      if (rule.corners) {
        _corners(g, start).forEach(keep);
      } else if (rule.compasses) {
        _connected(
          g,
          start,
          36,
          keep,
          grow: (mask) {
            // Два компаса или перебор по стороне уже не исправить.
            final r = _cells(mask);
            final at = {
              for (final c in b.clues)
                if (mask >> c.at & 1 == 1) c.at,
            };
            if (at.length > 1) return false;
            return at.isEmpty ||
                b.clues
                    .where((c) => c.at == at.single)
                    .every((c) => compassCount(g, r, c.at, c.text) <= c.n);
          },
        );
      } else {
        _connected(g, start, _largest, keep);
      }
    }
    return out;
  }

  List<int> solutions(LoopBoard b, {int cap = 2, int budget = 4000000}) {
    _budget = budget;
    final g = b.grid;
    final byCell = pieces(b);
    final all = (1 << g.size) - 1;
    final found = <int>[];
    final chosen = <int>[];
    void go(int cells) {
      _tick();
      if (found.length >= cap) return;
      if (cells == all) {
        final joins = chosen.fold(0, (j, m) => j | joinsOf(g, _cells(m)));
        if (rule.solved(b, joins)) found.add(joins);
        return;
      }
      final free = ~cells & all;
      for (final m in byCell[(free & -free).bitLength - 1]) {
        if (m & cells != 0) continue;
        chosen.add(m);
        go(cells | m);
        chosen.removeLast();
      }
    }

    go(0);
    return found;
  }

  /// Случайное разбиение на связные куски размером [low]…[high].
  List<List<int>>? carve(LoopGrid g, int low, int high) {
    final owner = List.filled(g.size, -1);
    final regions = <List<int>>[];
    for (final seed in List.generate(g.size, (i) => i)..shuffle(rng)) {
      if (owner[seed] >= 0) continue;
      final r = [seed];
      owner[seed] = regions.length;
      final want = low + rng.nextInt(high - low + 1);
      for (var tries = 0; tries < 40 && r.length < want; tries++) {
        final n = pick(g.neighbours(pick(r)).toList());
        if (owner[n] < 0) {
          owner[n] = regions.length;
          r.add(n);
        }
      }
      regions.add(r);
    }
    // Огрызки прирастают к соседу, если тот не переполнится.
    for (final (i, r) in regions.indexed) {
      if (r.isEmpty || r.length >= low) continue;
      final hosts = {
        for (final c in r)
          for (final n in g.neighbours(c))
            if (owner[n] != i &&
                regions[owner[n]].length + r.length <= high + 1)
              owner[n],
      }.toList();
      if (hosts.isEmpty) return null;
      final host = pick(hosts);
      for (final c in r) {
        owner[c] = host;
      }
      regions[host].addAll(r);
      r.clear();
    }
    return [
      for (final r in regions)
        if (r.isNotEmpty) r..sort(),
    ];
  }

  /// Разбиение поля готовыми кусками [byCell] в случайном порядке.
  List<int>? tile(LoopGrid g, List<List<int>> byCell) {
    for (final list in byCell) {
      list.shuffle(rng);
    }
    final all = (1 << g.size) - 1;
    final chosen = <int>[];
    bool go(int cells) {
      _tick();
      if (cells == all) return true;
      final free = ~cells & all;
      for (final m in byCell[(free & -free).bitLength - 1]) {
        if (m & cells != 0) continue;
        chosen.add(m);
        if (go(cells | m)) return true;
        chosen.removeLast();
      }
      return false;
    }

    return go(0) ? chosen : null;
  }

  List<LoopClue> deshon(LoopBoard b, List<List<int>> regions) {
    final g = b.grid;
    final clues = <LoopClue>[];
    for (final r in regions) {
      final centre = pick(r);
      for (final way in const ['u', 'd', 'l', 'r']) {
        for (var i = 0; i < (way == 'u' || way == 'd' ? g.w : g.h); i++) {
          if (!r.contains(edgeCell(g, LoopClue('edge', i, text: way)))) {
            continue;
          }
          final fits = [
            for (var n = 1; n <= r.length; n++)
              if (epicentres(
                LoopBoard(
                  w: g.w,
                  h: g.h,
                  clues: [LoopClue('edge', i, n: n, text: way)],
                ),
                r,
              ).contains(centre))
                n,
          ];
          if (fits.isNotEmpty) {
            clues.add(
              LoopClue(
                'edge',
                i,
                n: rule == RegionRule.deshon ? pick(fits) : fits.last,
                text: way,
              ),
            );
          }
        }
      }
    }
    return clues;
  }

  LoopBoard? attempt(int w, int h, double keep) {
    _budget = 4000000;
    final g = LoopGrid(w, h);
    final plain = LoopBoard(w: w, h: h);
    List<List<int>> regions;
    var shaded = <int>{};
    final clues = <LoopClue>[];
    var number = 0;
    switch (rule) {
      case RegionRule.doubleChoco || RegionRule.doubleChocoDeshon:
        // Кладём области по одной и сразу красим половины; соседние половины
        // одного цвета могут слиться — это и создаёт загадку.
        final cut = _chocoTiling(g);
        if (cut == null) return null;
        (regions, shaded) = cut;
        final b = LoopBoard(w: w, h: h, shaded: shaded);
        for (final r in regions) {
          clues.add(LoopClue('size', pick(r), n: r.length ~/ 2));
        }
        if (rule == RegionRule.doubleChocoDeshon) {
          clues.shuffle(rng);
          clues.removeRange(clues.length ~/ 2, clues.length);
          clues.addAll(deshon(b, regions));
        }
      case RegionRule.compass || RegionRule.singularCompass:
        final cut = carve(g, 3, 8);
        if (cut == null) return null;
        regions = cut;
        number = 1 + rng.nextInt(3);
        for (final r in regions) {
          final at = pick(r);
          final counts = {
            for (final way in const ['u', 'r', 'd', 'l'])
              way: compassCount(g, r, at, way),
          };
          if (rule == RegionRule.singularCompass) {
            final said = counts.entries
                .where((e) => e.value == number)
                .toList();
            if (said.isEmpty) return null;
            for (final e in said) {
              clues.add(LoopClue('way', at, n: number, text: e.key));
            }
          } else {
            counts.forEach(
              (way, n) => clues.add(LoopClue('way', at, n: n, text: way)),
            );
          }
        }
      case RegionRule.sashigane || RegionRule.sashiganeDeshon:
        final all = [
          for (var s = 0; s < g.size; s++)
            _corners(g, s).where((m) => _cells(m).length <= 8).toList(),
        ];
        final cut = tile(g, all);
        if (cut == null) return null;
        regions = [for (final m in cut) _cells(m)];
        for (final r in regions) {
          final corner = cornerOf(g, r)!;
          clues.add(
            LoopClue('round', corner, n: rng.nextDouble() < .7 ? r.length : -1),
          );
          final set = r.toSet();
          for (final c in r) {
            final near = g.neighbours(c).where(set.contains).toList();
            if (near.length != 1) continue;
            final way = const {
              'u': loopUp,
              'r': loopRight,
              'd': loopDown,
              'l': loopLeft,
            }.entries.firstWhere((e) => g.step(c, e.value) == near.single).key;
            clues.add(LoopClue('arrow', c, text: way));
          }
        }
        if (rule == RegionRule.sashiganeDeshon) {
          clues.shuffle(rng);
          clues.removeRange(clues.length ~/ 3, clues.length);
          clues.addAll(deshon(plain, regions));
        }
      case RegionRule.geminiRegions:
        final cut = carve(g, 2, 5);
        if (cut == null) return null;
        regions = cut;
        final forms = <String, String>{};
        for (final r in regions) {
          final shape = fixedShape(g, r);
          // Одинаковой форме стараемся дать одну букву на одном месте.
          final known = forms.keys
              .where((k) => k.startsWith('$shape@'))
              .firstOrNull;
          final int index;
          if (known != null && rng.nextDouble() < .8) {
            index = int.parse(known.split('@')[1]);
          } else {
            index = rng.nextInt(r.length);
          }
          final letter = forms['$shape@$index'] ??= String.fromCharCode(
            65 + forms.length,
          );
          clues.add(LoopClue('let', r[index], text: letter));
        }
        if (forms.length == regions.length) return null;
      case RegionRule.pentominousDeshon:
        if (g.size % 5 != 0) return null;
        final all = [
          for (var s = 0; s < g.size; s++)
            () {
              final list = <int>[];
              _connected(g, s, 5, (m) {
                if (_cells(m).length == 5) list.add(m);
              });
              return list;
            }(),
        ];
        final cut = tile(g, all);
        if (cut == null) return null;
        regions = [for (final m in cut) _cells(m)];
        for (final r in regions) {
          final shape = freeShape(g, r);
          final name = pentominoNames.entries
              .firstWhere((e) => e.value == shape)
              .key;
          clues.add(LoopClue('let', pick(r), text: name));
        }
        clues.shuffle(rng);
        clues.removeRange(clues.length ~/ 2 + 1, clues.length);
        clues.addAll(deshon(plain, regions));
      case RegionRule.recto || RegionRule.araf:
        return null; // Их доски строит gen_world_logic.dart.
      case RegionRule.deshon:
        final cut = carve(g, 3, g.size > 12 ? 7 : 5);
        if (cut == null) return null;
        regions = cut;
        number = regions.length;
        clues.addAll(deshon(plain, regions));
    }
    final joins = regions.fold(0, (j, r) => j | joinsOf(g, r));
    var board = LoopBoard(
      w: w,
      h: h,
      shaded: shaded,
      clues: clues,
      number: number,
      solution: joins,
    );
    if (!rule.solved(board, joins)) return null;
    if (solutions(board).length != 1) return null;
    if (rule == RegionRule.singularCompass || rule == RegionRule.geminiRegions) {
      return _sorted(board);
    }
    for (final clue in [...clues]..shuffle(rng)) {
      if (rng.nextDouble() < keep) continue;
      // Последний луч компаса снимать нельзя: пропадёт сам компас.
      if (rule.compasses &&
          board.clues.where((c) => c.at == clue.at).length == 1) {
        continue;
      }
      final less = board.copyWith(
        clues: board.clues.where((c) => c != clue).toList(),
      );
      if (solutions(less).length == 1) board = less;
    }
    if (rule.outside && board.clues.where((c) => c.kind == 'edge').length < 3) {
      return null;
    }
    return _sorted(board);
  }

  LoopBoard _sorted(LoopBoard b) =>
      b.copyWith(clues: [...b.clues]..sort((a, z) => a.at.compareTo(z.at)));

  (List<List<int>>, Set<int>)? _chocoTiling(LoopGrid g) {
    final free = {for (var c = 0; c < g.size; c++) c};
    final regions = <List<int>>[];
    final shaded = <int>{};
    while (free.isNotEmpty) {
      final start = free.reduce(min);
      List<int>? made;
      Set<int>? dark;
      for (var tries = 0; tries < 60 && made == null; tries++) {
        final want = 1 + rng.nextInt(4);
        final half = [start];
        while (half.length < want) {
          final open = [for (final c in half) ...g.neighbours(c)]
              .where((n) => free.contains(n) && !half.contains(n))
              .toList();
          if (open.isEmpty) break;
          half.add(pick(open));
        }
        // Вторая половина: копия, повёрнутая или отражённая, вплотную к первой.
        final shape = freeShape(g, half);
        final options = <List<int>>[];
        for (var k = 0; k < 8; k++) {
          for (var dy = -g.h; dy <= g.h; dy++) {
            for (var dx = -g.w; dx <= g.w; dx++) {
              final copy = <int>[];
              for (final c in half) {
                var x = c % g.w, y = c ~/ g.w;
                if (k >= 4) x = -x;
                for (var t = 0; t < k % 4; t++) {
                  (x, y) = (-y, x);
                }
                x += dx;
                y += dy;
                if (x < 0 || y < 0 || x >= g.w || y >= g.h) break;
                final at = y * g.w + x;
                if (!free.contains(at) || half.contains(at)) break;
                copy.add(at);
              }
              if (copy.length != half.length) continue;
              if (!copy.any((c) => g.neighbours(c).any(half.contains))) {
                continue;
              }
              assert(freeShape(g, copy) == shape);
              options.add(copy);
            }
          }
        }
        if (options.isEmpty) continue;
        final other = pick(options);
        made = [...half, ...other]..sort();
        dark = (rng.nextBool() ? half : other).toSet();
      }
      if (made == null) return null;
      free.removeAll(made);
      regions.add(made);
      shaded.addAll(dark!);
    }
    return regions.length < 3 ? null : (regions, shaded);
  }
}

void main(List<String> args) {
  final seed = args.length > 1 ? int.parse(args[1]) : 20261230;
  final rules = args.first == 'all'
      ? RegionRule.values
      : [
          for (final name in args.first.split(','))
            RegionRule.values.byName(name),
        ];
  final out = Directory('tools/world_loops')..createSync(recursive: true);
  for (final rule in rules) {
    final clock = Stopwatch()..start();
    final sizes = switch (rule) {
      RegionRule.pentominousDeshon => const [
        (5, 4),
        (5, 4),
        (5, 4),
        (5, 4),
        (5, 5),
        (5, 5),
        (5, 5),
        (5, 6),
        (5, 6),
        (6, 5),
        (6, 5),
      ],
      // Дешон перебирает все связные куски поля, поэтому доски небольшие.
      RegionRule.deshon => const [
        (4, 3),
        (4, 3),
        (4, 3),
        (4, 4),
        (4, 4),
        (4, 4),
        (4, 4),
        (5, 4),
        (5, 4),
        (5, 4),
        (5, 4),
      ],
      RegionRule.compass || RegionRule.singularCompass => const [
        (4, 4),
        (4, 4),
        (4, 4),
        (4, 4),
        (5, 4),
        (5, 4),
        (5, 4),
        (5, 5),
        (5, 5),
        (5, 5),
        (5, 5),
      ],
      _ => const [
        (4, 4),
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
    final gen = Gen(rule, seed + rule.index);
    final rows = <String>[];
    for (final (level, (w0, h0)) in sizes.indexed) {
      // Площади половин чётны: нечётное поле на них не делится.
      final (w, h) = rule.choco && (w0 * h0).isOdd ? (6, 4) : (w0, h0);
      final keep = max(0.0, .4 - level * .05);
      LoopBoard? best;
      for (
        var tries = 0;
        tries < 300000 && clock.elapsed.inSeconds < 12 * (level + 1);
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
