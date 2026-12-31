// Банк досок «узлов»: dart run tools/gen_world_knot.dart <slug> [сек] [зерно] [файл]
//
// Ответ строится случайно, подсказки снимаются с него, а единственность
// доказывается полным перебором: петли — по списку всех петель поля, области —
// точным покрытием, пути, двери и прямоугольники — своим поиском. Условия
// проверяет тот же файл правил, что и игра.
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/world_loops/knot.dart';
import 'package:psygames_flutter/games/world_loops/knot_rules.dart';
import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/regions.dart'
    show epicentres, fixedShape, freeShape, pentominoNames;

import 'gen_world_loops.dart' show loops;

class TooDeep implements Exception {}

class Gen {
  Gen(this.rule, int seed) : rng = Random(seed);
  final KnotRule rule;
  final Random rng;
  int budget = 0;
  T pick<T>(List<T> list) => list[rng.nextInt(list.length)];
  void tick() {
    if (--budget < 0) throw TooDeep();
  }

  LoopBoard board(
    int w,
    int h, {
    String regions = '',
    Set<int> shaded = const {},
    Set<int> blocked = const {},
    List<LoopClue> clues = const [],
    List<int>? answer,
    List<String> bank = const [],
    int number = 0,
  }) => LoopBoard(
    w: w,
    h: h,
    regions: regions,
    shaded: shaded,
    blocked: blocked,
    clues: clues,
    words: [(answer ?? List.filled(w * h, 0)).join('.'), ...bank],
    number: number,
  );

  LoopBoard withClues(LoopBoard b, List<LoopClue> clues, [List<int>? answer]) =>
      LoopBoard(
        w: b.grid.w,
        h: b.grid.h,
        regions: b.regions,
        shaded: b.shaded,
        blocked: b.blocked,
        clues: [...clues]..sort((a, z) => a.at.compareTo(z.at)),
        words: [answer?.join('.') ?? b.words.first, ...b.words.skip(1)],
        number: b.number,
      );

  KnotCase see(LoopBoard b, List<int> v) => KnotCase(rule, b, v);

  /// Рёбра петли — в запись по клеткам.
  List<int> fromEdges(LoopGrid g, int edges) {
    final v = List.filled(g.size, 0);
    for (var rest = edges; rest != 0; rest &= rest - 1) {
      final (a, z) = g.ends((rest & -rest).bitLength - 1);
      v[a] |= z - a == 1 ? 1 : 2;
    }
    return v;
  }

  static int bits(int v) {
    var n = 0;
    for (; v != 0; v &= v - 1) {
      n++;
    }
    return n;
  }

  /// Все петли поля, которые не заходят в [blocked]; [need] — число клеток.
  List<int> loopPool(LoopGrid g, {Set<int> blocked = const {}, int need = 0}) {
    var barred = 0;
    for (final c in blocked) {
      for (final n in g.neighbours(c)) {
        barred |= 1 << g.between(c, n);
      }
    }
    return [
      for (final e in loops(g.w, g.h))
        if (e & barred == 0 && (need == 0 || bits(e) == need)) e,
    ];
  }

  /// Подсказки, при которых из [pool] остаётся один [answer]. Каждая новая
  /// снимает хотя бы один лишний ответ.
  List<LoopClue>? narrow(
    LoopBoard b,
    List<LoopClue> all,
    List<int> pool,
    int answer, {
    int most = 40,
    int least = 0,
  }) {
    final g = b.grid;
    final clues = [...all]..shuffle(rng);
    final kept = <LoopClue>[];
    var left = [
      for (final e in pool)
        if (e != answer) e,
    ];
    while (left.isNotEmpty || kept.length < least) {
      if (clues.isEmpty || kept.length >= most) return null;
      if (left.isEmpty) {
        kept.add(clues.removeLast());
        continue;
      }
      final probe = [
        for (var i = 0; i < 60; i++) see(b, fromEdges(g, pick(left))),
      ];
      LoopClue? best;
      var top = 0;
      for (final c in clues.take(14)) {
        final n = probe.where((k) => !k.clueOk(c)).length;
        if (n > top) (best, top) = (c, n);
      }
      if (best == null) {
        final k = see(b, fromEdges(g, left.first));
        best = clues.where((c) => !k.clueOk(c)).firstOrNull;
        if (best == null) return null;
      }
      final clue = best;
      clues.remove(clue);
      kept.add(clue);
      left = [
        for (final e in left)
          if (see(b, fromEdges(g, e)).clueOk(clue)) e,
      ];
    }
    return kept;
  }

  // ---- Области ----
  List<int> cellsOf(int mask) => [
    for (var m = mask; m != 0; m &= m - 1) (m & -m).bitLength - 1,
  ];

  /// Связные наборы с младшей клеткой [start] среди [open].
  void connected(
    KnotCase k,
    int start,
    Set<int> open,
    void Function(int mask, int size) visit,
    bool Function(int mask, int size) grow,
  ) {
    void go(int shape, List<int> border, int seen, int size) {
      tick();
      visit(shape, size);
      if (!grow(shape, size)) return;
      final rest = [...border];
      while (rest.isNotEmpty) {
        final c = rest.removeLast();
        final fresh = [
          for (final n in k.near(c))
            if (n > start && open.contains(n) && seen >> n & 1 == 0) n,
        ];
        var next = seen;
        for (final n in fresh) {
          next |= 1 << n;
        }
        go(shape | 1 << c, [...rest, ...fresh], next, size + 1);
      }
    }

    final near = [
      for (final n in k.near(start))
        if (n > start && open.contains(n)) n,
    ];
    var seen = (1 << start + 1) - 1;
    for (final n in near) {
      seen |= 1 << n;
    }
    go(1 << start, near, seen, 1);
  }

  /// Куски, из которых вообще можно сложить поле, по младшей клетке.
  List<List<int>> pieces(LoopBoard b, Set<int> open) {
    final k = see(b, List.filled(b.grid.size, 0));
    final at = {
      for (final c in b.clues)
        if (c.kind == 'num' || c.kind == 'card' || c.kind == 'let') c.at: c,
    };
    final out = List.generate(b.grid.size, (_) => <int>[]);
    for (final s in open) {
      connected(
        k,
        s,
        open,
        (mask, size) {
          final r = cellsOf(mask);
          if (switch (rule) {
            KnotRule.pentaStars => size == 5 && k.pieceOk(r),
            _ => k.pieceOk(r),
          }) {
            out[s].add(mask);
          }
        },
        (mask, size) {
          switch (rule) {
            case KnotRule.fiveCells ||
                KnotRule.fiveDeshon ||
                KnotRule.pentaStars:
              return size < 5;
            case KnotRule.signFour:
              return size < 4;
            default:
              var want = 0;
              for (final MapEntry(:key, :value) in at.entries) {
                if (mask >> key & 1 == 0) continue;
                if (want != 0 && want != value.n) return false;
                if (want != 0 && rule == KnotRule.heavyDots) return false;
                want = value.n;
              }
              if (rule == KnotRule.heavyDots) {
                final r = cellsOf(mask);
                if (r.any(
                  (c) =>
                      c % b.grid.w + 1 < b.grid.w &&
                      [c + 1, c + b.grid.w, c + b.grid.w + 1].every(r.contains),
                )) {
                  return false;
                }
              }
              return want == 0 || size < want;
          }
        },
      );
    }
    return out;
  }

  List<int> joinedCells(LoopBoard b, Iterable<List<int>> regions) {
    final v = List.filled(b.grid.size, 0);
    for (final r in regions) {
      final set = r.toSet();
      for (final c in r) {
        for (final way in const [0, 1]) {
          if (set.contains(knotStep(rule, b.grid, c, way))) {
            knotLink(rule, b.grid, v, c, way, true);
          }
        }
      }
    }
    return v;
  }

  /// Все покрытия клеток [open] кусками; [found] получает ответы, пока не
  /// вернёт false.
  void cover(
    LoopBoard b,
    Set<int> open,
    List<List<int>> byCell,
    bool Function(List<List<int>> regions) found, {
    bool random = false,
  }) {
    final g = b.grid;
    final owner = List.filled(g.size, -1);
    final chosen = <List<int>>[];
    final tags = <Object>[];
    final k = see(b, List.filled(g.size, 0));
    final corners = {
      for (final c in b.clues)
        if (c.kind == 'cor') c.at: c.n,
    };
    var full = 0;
    for (final c in open) {
      full |= 1 << c;
    }
    if (random) {
      for (final list in byCell) {
        list.shuffle(rng);
      }
    }
    int lines(int at) {
      final four = [
        owner[at],
        owner[at + 1],
        owner[at + g.w],
        owner[at + g.w + 1],
      ];
      if (four.contains(-1)) return -1;
      return (four[0] != four[1] ? 1 : 0) +
          (four[2] != four[3] ? 1 : 0) +
          (four[0] != four[2] ? 1 : 0) +
          (four[1] != four[3] ? 1 : 0);
    }

    bool fits(List<int> r, int id) {
      if (rule == KnotRule.ringFillomino ||
          rule == KnotRule.fillHitori ||
          rule == KnotRule.pentaStars) {
        for (final c in r) {
          for (final n in k.near(c)) {
            if (owner[n] >= 0 && owner[n] != id && tags[owner[n]] == tags[id]) {
              return false;
            }
          }
        }
      }
      if (rule == KnotRule.heavyDots) {
        for (final c in r) {
          final x = c % g.w, y = c ~/ g.w;
          for (var j = y - 1; j <= y; j++) {
            for (var i = x - 1; i <= x; i++) {
              if (i < 0 || j < 0 || i + 1 >= g.w || j + 1 >= g.h) continue;
              final at = j * g.w + i, n = lines(at);
              if (n < 0) continue;
              if (corners[at] case final want?) {
                if (n != want) return false;
              } else if (n > 2 &&
                  [
                    if (i > 0) at - 1,
                    if (i + 2 < g.w) at + 1,
                    if (j > 0) at - g.w,
                    if (j + 2 < g.h) at + g.w,
                  ].any(corners.containsKey)) {
                return false;
              }
            }
          }
        }
      }
      return true;
    }

    bool go(int done) {
      tick();
      if (done == full) return found([...chosen]);
      final free = ~done & full;
      for (final m in byCell[(free & -free).bitLength - 1]) {
        if (m & done != 0) continue;
        final r = cellsOf(m), id = chosen.length;
        for (final c in r) {
          owner[c] = id;
        }
        chosen.add(r);
        tags.add(rule == KnotRule.pentaStars ? freeShape(g, r) : r.length);
        final more = !fits(r, id) || go(done | m);
        chosen.removeLast();
        tags.removeLast();
        for (final c in r) {
          owner[c] = -1;
        }
        if (!more) return false;
      }
      return true;
    }

    go(0);
  }

  Set<int> everyCell(LoopBoard b) => {
    for (var c = 0; c < b.grid.size; c++)
      if (!b.blocked.contains(c)) c,
  };

  /// Ответы доски с областями, не больше [cap].
  List<List<int>> regionAnswers(LoopBoard b, {int cap = 2}) {
    final out = <List<int>>[];
    bool keep(List<List<int>> regions, [List<int> stars = const []]) {
      final v = joinedCells(b, regions);
      for (final s in stars) {
        v[s] |= 16;
      }
      final k = see(b, v);
      if (k.base && b.clues.every(k.clueOk)) out.add(v);
      return out.length < cap;
    }

    switch (rule) {
      case KnotRule.pentaStars:
        for (final stars in starSets(b.grid)) {
          if (stars.any((s) => b.clues.any((c) => c.at == s))) continue;
          final open = everyCell(b)..removeAll(stars);
          cover(
            b,
            open,
            pieces(b, open),
            (r) => keep([
              ...r,
              for (final s in stars) [s],
            ]),
          );
          if (out.length >= cap) break;
        }
      case KnotRule.starBuilder:
        final walls = {
          for (final c in b.clues)
            (c.at, knotStep(rule, b.grid, c.at, knotWayOf(c.text))),
        };
        final k = see(b, List.filled(b.grid.size, 0));
        final all = everyCell(b);
        for (final stars in starSets(b.grid)) {
          final byCell = List.generate(b.grid.size, (_) => <int>[]);
          for (final s in all) {
            bool sound(int mask) => !walls.any(
              (w) => mask >> w.$1 & 1 == 1 && mask >> w.$2 & 1 == 1,
            );
            connected(
              k,
              s,
              all,
              (mask, size) {
                if (stars.where((x) => mask >> x & 1 == 1).length == 1 &&
                    sound(mask)) {
                  byCell[s].add(mask);
                }
              },
              (mask, size) =>
                  stars.where((x) => mask >> x & 1 == 1).length < 2 &&
                  sound(mask),
            );
          }
          cover(b, all, byCell, (r) => keep(r, stars));
          if (out.length >= cap) break;
        }
      case KnotRule.fillHitori:
        final open = everyCell(b);
        final n = {for (final c in b.clues) c.at: c.n};
        final g = b.grid;
        final dark = <int>{};
        final k = see(b, List.filled(g.size, 0));
        bool clash(int c) {
          if (n[c] == null) return false;
          for (var x = 0; x < c; x++) {
            if (n[x] == n[c] &&
                !dark.contains(x) &&
                (x % g.w == c % g.w || x ~/ g.w == c ~/ g.w)) {
              return true;
            }
          }
          return false;
        }

        bool shade(int c) {
          tick();
          if (c == g.size) {
            final light = open.difference(dark);
            if (!k.together(light)) return true;
            var more = true;
            final shown = withClues(b, [
              for (final x in b.clues)
                if (!dark.contains(x.at)) x,
            ]);
            cover(
              shown,
              light,
              pieces(shown, light),
              (r) => more = keep([
                ...r,
                for (final d in dark) [d],
              ], dark.toList()),
            );
            return more;
          }
          if (!clash(c) && !shade(c + 1)) return false;
          if (!k.near(c).any(dark.contains)) {
            dark.add(c);
            final more = shade(c + 1);
            dark.remove(c);
            if (!more) return false;
          }
          return true;
        }

        shade(0);
      default:
        final open = everyCell(b);
        cover(b, open, pieces(b, open), keep);
    }
    return out;
  }

  /// Расстановки звёзд: по одной в ряду, без касаний.
  List<List<int>> starSets(LoopGrid g) {
    final out = <List<int>>[];
    final row = <int>[];
    void go() {
      if (row.length == g.h) {
        out.add([for (final (y, x) in row.indexed) y * g.w + x]);
        return;
      }
      for (var x = 0; x < g.w; x++) {
        if (row.contains(x) || row.isNotEmpty && (row.last - x).abs() < 2) {
          continue;
        }
        row.add(x);
        go();
        row.removeLast();
      }
    }

    go();
    return out;
  }

  /// Случайные связные куски размером [low]…[high] по всему полю.
  List<List<int>>? scatter(LoopBoard b, int low, int high) {
    final g = b.grid, k = see(b, List.filled(g.size, 0));
    final owner = List.filled(g.size, -1);
    final out = <List<int>>[];
    for (final seed in everyCell(b).toList()..shuffle(rng)) {
      if (owner[seed] >= 0) continue;
      final r = [seed];
      owner[seed] = out.length;
      final want = low + rng.nextInt(high - low + 1);
      for (var t = 0; t < 40 && r.length < want; t++) {
        final n = pick(k.near(pick(r)).toList());
        if (owner[n] < 0) {
          owner[n] = out.length;
          r.add(n);
        }
      }
      out.add(r);
    }
    for (final (i, r) in out.indexed) {
      if (r.length >= low) continue;
      final hosts = {
        for (final c in r)
          for (final n in k.near(c))
            if (owner[n] != i && out[owner[n]].length + r.length <= high + 1)
              owner[n],
      }.toList();
      if (hosts.isEmpty) return null;
      final host = pick(hosts);
      for (final c in r) {
        owner[c] = host;
      }
      out[host].addAll(r);
      r.clear();
    }
    return [
      for (final r in out)
        if (r.isNotEmpty) r..sort(),
    ];
  }

  String letters(LoopGrid g, List<List<int>> regions) {
    final out = List.filled(g.size, '.');
    for (final (i, r) in regions.indexed) {
      for (final c in r) {
        out[c] = String.fromCharCode(65 + i);
      }
    }
    return out.join();
  }

  /// Снять подсказки, пока ответ один.
  LoopBoard? thin(
    LoopBoard b,
    double keep,
    List<List<int>> Function(LoopBoard b) solve,
  ) {
    if (solve(b).length != 1) return null;
    var now = b;
    for (final clue in [...b.clues]..shuffle(rng)) {
      if (rng.nextDouble() < keep) continue;
      final less = withClues(now, [
        for (final c in now.clues)
          if (c != clue) c,
      ]);
      budget = 3000000;
      try {
        if (solve(less).length == 1) now = less;
      } on TooDeep {
        continue;
      }
    }
    return now;
  }

  // ---- Построение по режимам ----
  LoopBoard? attempt(int w, int h, int level) {
    budget = 6000000;
    final keep = max(0.0, .3 - level * .04);
    final plain = board(w, h), g = plain.grid;
    switch (rule) {
      case KnotRule.squareJam:
        return _jam(plain, [for (final d in _jams(w, h)) d]);
      case KnotRule.quadJam:
        return _quadJam(w, h);
      case KnotRule.fiveCells || KnotRule.fiveDeshon:
        final open = everyCell(plain);
        List<List<int>>? cut;
        final probe = board(w, h);
        final byCell = _pentominoes(probe, open);
        cover(probe, open, byCell, (r) {
          cut = r;
          return false;
        }, random: true);
        if (cut == null) return null;
        final v = joinedCells(plain, cut!);
        final clues = [
          for (final r in cut!)
            for (final c in r)
              LoopClue(
                'num',
                c,
                n: 4 - g.neighbours(c).where(r.contains).length,
              ),
        ];
        if (rule == KnotRule.fiveDeshon) {
          clues.shuffle(rng);
          clues.removeRange(clues.length ~/ 3, clues.length);
          clues.addAll(_deshon(plain, cut!));
        }
        final full = withClues(plain, clues, v);
        final b = thin(full, keep, regionAnswers);
        if (b == null) return null;
        if (rule == KnotRule.fiveDeshon &&
            b.clues.where((c) => c.kind == 'edge').length < 3) {
          return null;
        }
        return b;
      case KnotRule.signFour:
        List<List<int>>? cut;
        final open = everyCell(plain);
        cover(plain, open, _anySize(plain, open, 4), (r) {
          cut = r;
          return false;
        }, random: true);
        if (cut == null) return null;
        final clues = <LoopClue>[];
        for (final r in cut!) {
          final suit = ['A', 'B', 'C', 'D']..shuffle(rng);
          for (final (i, c) in ([...r]..shuffle(rng)).indexed) {
            clues.add(LoopClue('card', c, n: i + 1, text: suit[i]));
          }
        }
        final b = withClues(plain, clues, joinedCells(plain, cut!));
        return regionAnswers(b).length == 1 ? b : null;
      case KnotRule.heavyDots:
        final cut = scatter(plain, 1, 5);
        if (cut == null) return null;
        final v = joinedCells(plain, cut), k = see(plain, v);
        if (cut.any((r) => !k.pieceOk(r))) return null;
        final heavy = {
          for (var y = 0; y + 1 < h; y++)
            for (var x = 0; x + 1 < w; x++)
              if (k.cornerLines(y * w + x) > 2)
                y * w + x: k.cornerLines(y * w + x),
        };
        final dots = <LoopClue>[];
        for (final at in heavy.keys.toList()..shuffle(rng)) {
          // Знак ставится, когда рядом нет другого тяжёлого узла.
          final x = at % w, y = at ~/ w;
          final near = [
            if (x > 0) at - 1,
            if (x + 2 < w) at + 1,
            if (y > 0) at - w,
            if (y + 2 < h) at + w,
          ];
          if (near.any(heavy.containsKey)) continue;
          dots.add(LoopClue('cor', at, n: heavy[at]!));
        }
        if (dots.length < 2) return null;
        final b = withClues(plain, [
          ...dots,
          for (final r in cut) LoopClue('num', pick(r), n: r.length),
        ], v);
        return thin(b, keep, regionAnswers);
      case KnotRule.boxBlob:
        return _boxBlob(plain);
      case KnotRule.ringFillomino || KnotRule.doubleFillomino:
        final cut = scatter(plain, 1, 6);
        if (cut == null) return null;
        final v = joinedCells(plain, cut);
        if (!see(plain, v).base) return null;
        // Одной задачей это поле быть не должно: разделение обязано работать.
        if (rule == KnotRule.doubleFillomino &&
            KnotCase(KnotRule.ringFillomino, board(w + 2, h), [
              for (var y = 0; y < h; y++) ...[
                ...v.sublist(y * w, y * w + w),
                0,
                0,
              ],
            ]).pieceOk(const []) &&
            _oneFillomino(plain, cut)) {
          return null;
        }
        final b = withClues(plain, [
          for (final r in cut)
            for (final c in r) LoopClue('num', c, n: r.length),
        ], v);
        return thin(b, keep, regionAnswers);
      case KnotRule.fillHitori:
        return _fillHitori(plain, keep);
      case KnotRule.flipShikaku:
        return _flip(plain, keep);
      case KnotRule.doubleGalaxies:
        return _galaxies(plain);
      case KnotRule.pentaStars:
        final stars = pick(starSets(g));
        final open = everyCell(plain)..removeAll(stars);
        List<List<int>>? cut;
        cover(plain, open, _pentominoes(plain, open), (r) {
          cut = r;
          return false;
        }, random: true);
        if (cut == null) return null;
        final v = joinedCells(plain, cut!);
        final names = {for (final e in pentominoNames.entries) e.value: e.key};
        final b = withClues(plain, [
          for (final r in cut!)
            for (final c in ([...r]..shuffle(rng)).take(2))
              LoopClue('let', c, text: names[freeShape(g, r)]!),
        ], v);
        if (!see(b, v).base) return null;
        return thin(b, keep, regionAnswers);
      case KnotRule.starBuilder:
        return _starBuilder(plain);
      case KnotRule.itsYours:
        return _yours(plain);
      case KnotRule.doors:
        return _doors(plain, keep);
      case KnotRule.boxesSquare || KnotRule.boxesAny:
        return _boxes(plain, level, keep);
      case KnotRule.fourWinds || KnotRule.ringWinds || KnotRule.starWinds:
        return _winds(plain, keep);
      case KnotRule.doubleRassi:
        return _rassi(plain);
      case KnotRule.yinLink:
        return _yin(plain);
      case KnotRule.anglers:
        return _anglers(plain, level);
      case KnotRule.achtel:
        return _achtel(plain, keep);
      default:
        return _loop(plain, level);
    }
  }

  List<List<int>> _anySize(LoopBoard b, Set<int> open, int size) {
    final k = see(b, List.filled(b.grid.size, 0));
    final out = List.generate(b.grid.size, (_) => <int>[]);
    for (final s in open) {
      connected(k, s, open, (m, n) {
        if (n == size) out[s].add(m);
      }, (m, n) => n < size);
    }
    return out;
  }

  final _five = <String, List<List<int>>>{};
  List<List<int>> _pentominoes(LoopBoard b, Set<int> open) =>
      open.length == b.grid.size
      ? _five['${b.grid.w} ${b.grid.h}'] ??= _anySize(b, open, 5)
      : _anySize(b, open, 5);

  List<LoopClue> _deshon(LoopBoard b, List<List<int>> regions) {
    final g = b.grid, clues = <LoopClue>[];
    for (final r in regions) {
      final centre = pick(r);
      for (final way in const ['u', 'd', 'l', 'r']) {
        final side = way == 'u' || way == 'd' ? g.w : g.h;
        for (var i = 0; i < side; i++) {
          final cell = switch (way) {
            'u' => i,
            'd' => (g.h - 1) * g.w + i,
            'l' => i * g.w,
            _ => i * g.w + g.w - 1,
          };
          if (!r.contains(cell)) continue;
          final fits = [
            for (var n = 1; n <= 5; n++)
              if (epicentres(
                board(
                  g.w,
                  g.h,
                  clues: [LoopClue('edge', i, n: n, text: way)],
                ),
                r,
              ).contains(centre))
                n,
          ];
          if (fits.isNotEmpty) {
            clues.add(LoopClue('edge', i, n: pick(fits), text: way));
          }
        }
      }
    }
    return clues;
  }

  // Квадраты без перекрёстков: разбиений немного, хранится весь список.
  final _jamPool = <String, List<List<List<int>>>>{};
  List<List<List<int>>> _jams(int w, int h) => _jamPool['$w $h'] ??= () {
    final own = List.filled(w * h, -1);
    final cut = <List<int>>[];
    final out = <List<List<int>>>[];
    void go() {
      final at = own.indexOf(-1);
      if (at < 0) {
        out.add([
          for (final r in cut) [...r]..sort(),
        ]);
        return;
      }
      final x = at % w, y = at ~/ w;
      for (var s = 1; x + s <= w && y + s <= h; s++) {
        if ([for (var i = 0; i < s; i++) i].any((i) => own[at + i] >= 0)) break;
        final r = [
          for (var j = 0; j < s; j++)
            for (var i = 0; i < s; i++) at + j * w + i,
        ];
        for (final c in r) {
          own[c] = cut.length;
        }
        cut.add(r);
        var ok = true;
        for (var j = max(0, y - 1); ok && j < min(h - 1, y + s); j++) {
          for (var i = max(0, x - 1); ok && i < min(w - 1, x + s); i++) {
            final c = j * w + i;
            final four = {own[c], own[c + 1], own[c + w], own[c + w + 1]};
            if (four.length == 4 && !four.contains(-1)) ok = false;
          }
        }
        if (ok) go();
        cut.removeLast();
        for (final c in r) {
          own[c] = -1;
        }
      }
    }

    go();
    return out;
  }();

  LoopBoard? _fromPool(
    LoopBoard b,
    List<List<int>> pool,
    List<int> answer,
    List<LoopClue> all, {
    int most = 40,
  }) {
    final clues = [...all]..shuffle(rng);
    final same = answer.join('.');
    var left = [
      for (final v in pool)
        if (v.join('.') != same) see(b, v),
    ];
    final kept = <LoopClue>[];
    while (left.isNotEmpty) {
      if (kept.length >= most) return null;
      LoopClue? best;
      var top = 0;
      for (final c in clues) {
        final n = left.where((k) => !k.clueOk(c)).length;
        if (n > top) (best, top) = (c, n);
      }
      if (best == null) return null;
      kept.add(best);
      clues.remove(best);
      left = [
        for (final k in left)
          if (k.clueOk(best)) k,
      ];
    }
    return withClues(b, [...b.clues, ...kept], answer);
  }

  LoopBoard? _jam(LoopBoard b, List<List<List<int>>> cuts) {
    final good = [
      for (final c in cuts)
        if (c.map((r) => r.length).toSet().length > 1) c,
    ];
    final cut = pick(good);
    return _fromPool(
      b,
      [for (final c in cuts) joinedCells(b, c)],
      joinedCells(b, cut),
      [
        for (final r in cut)
          LoopClue('num', pick(r), n: sqrt(r.length).round()),
      ],
    );
  }

  LoopBoard? _quadJam(int w, int h) {
    final a = w ~/ 2, c = h ~/ 2;
    final cuts = _jams(a, c);
    final gap = {
      for (var i = 0; i < w * h; i++)
        if (i % w == a || i ~/ w == c) i,
    };
    final plain = board(w, h, blocked: gap);
    List<List<int>> place(int part, List<List<int>> cut) {
      final dx = part.isOdd ? a + 1 : 0, dy = part > 1 ? c + 1 : 0;
      return [
        for (final r in cut)
          [for (final x in r) (x ~/ a + dy) * w + x % a + dx],
      ];
    }

    final parts = [
      for (var p = 0; p < 4; p++) [for (final cut in cuts) place(p, cut)],
    ];
    final want = [for (final p in parts) pick(p)];
    List<LoopClue> twins(KnotCase k) => [
      for (final x in gap)
        for (final (p, q) in const [(2, 0), (3, 1)])
          if (k.step(x, p) case final l when l >= 0 && !gap.contains(l))
            if (k.step(x, q) case final r when r >= 0 && !gap.contains(r))
              if (k.regionOf(l).length == k.regionOf(r).length)
                LoopClue('eq', x),
    ];
    final answer = joinedCells(plain, want.expand((r) => r));
    final eq = twins(see(plain, answer));
    if (eq.length < 4) return null;
    final marked = withClues(plain, eq);
    final pool = <List<int>>[];
    for (final p in parts[0]) {
      for (final q in parts[1]) {
        for (final r in parts[2]) {
          for (final s in parts[3]) {
            final v = joinedCells(plain, [...p, ...q, ...r, ...s]);
            if (see(marked, v).base) pool.add(v);
          }
        }
      }
    }
    return _fromPool(marked, pool, answer, [
      for (final r in want.expand((r) => r))
        LoopClue('num', pick(r), n: sqrt(r.length).round()),
    ]);
  }

  LoopBoard? _boxBlob(LoopBoard b) {
    final g = b.grid;
    final outline = scatter(b, 5, 9);
    if (outline == null) return null;
    final k = see(b, List.filled(g.size, 0));
    final splits = <List<List<int>>>[];
    for (final r in outline) {
      final own = <List<int>>[];
      for (final a in r) {
        for (final z in r) {
          if (z % g.w < a % g.w || z ~/ g.w < a ~/ g.w) continue;
          final box = [
            for (final c in r)
              if (c % g.w >= a % g.w &&
                  c % g.w <= z % g.w &&
                  c ~/ g.w >= a ~/ g.w &&
                  c ~/ g.w <= z ~/ g.w)
                c,
          ];
          if (box.length !=
              (z % g.w - a % g.w + 1) * (z ~/ g.w - a ~/ g.w + 1)) {
            continue;
          }
          final rest = [
            for (final c in r)
              if (!box.contains(c)) c,
          ];
          if (rest.isEmpty || !k.together(rest) || k.isBox(rest)) continue;
          own.add(box);
        }
      }
      if (own.length < 2) return null;
      splits.add(own);
    }
    final shell = board(g.w, g.h, regions: letters(g, outline));
    final want = [for (final s in splits) pick(s)];
    final inBox = {for (final x in want) ...x};
    List<List<int>> regionsOf(List<List<int>> boxes) => [
      for (final (i, r) in outline.indexed) ...[
        boxes[i],
        [
          for (final c in r)
            if (!boxes[i].contains(c)) c,
        ],
      ],
    ];
    final answer = joinedCells(shell, regionsOf(want));
    final goal = see(shell, answer);
    final clues = <LoopClue>[];
    for (var c = 0; c < g.size; c++) {
      for (final (way, name) in const [(0, 'r'), (1, 'd')]) {
        final n = knotStep(rule, g, c, way);
        if (n < 0) continue;
        final circle = LoopClue('circ', c, text: name);
        if (inBox.contains(c) != inBox.contains(n) && goal.clueOk(circle)) {
          clues.add(circle);
        } else if (shell.regions[c] == shell.regions[n]) {
          final cross = LoopClue('cross', c, text: name);
          if (goal.clueOk(cross)) clues.add(cross);
        }
      }
    }
    // Каждая подсказка видит не больше двух областей: перебор идёт по ним.
    List<List<int>> solve(LoopBoard b) {
      final chosen = <List<int>>[];
      final at = [
        for (var c = 0; c < g.size; c++) b.regions.codeUnitAt(c) - 65,
      ];
      final out = <List<int>>[];
      bool holds(LoopClue c) {
        final n = knotStep(rule, g, c.at, knotWayOf(c.text));
        if (at[c.at] >= chosen.length || at[n] >= chosen.length) return true;
        final a = chosen[at[c.at]].contains(c.at),
            z = chosen[at[n]].contains(n);
        if (c.kind == 'cross') return a == z;
        if (at[c.at] == at[n]) return a || z;
        return a != z;
      }

      bool go() {
        tick();
        if (chosen.length == outline.length) {
          out.add(joinedCells(b, regionsOf(chosen)));
          return out.length < 2;
        }
        for (final box in splits[chosen.length]) {
          chosen.add(box);
          final more = !b.clues.every(holds) || go();
          chosen.removeLast();
          if (!more) return false;
        }
        return true;
      }

      go();
      return out;
    }

    final chosen = (clues..shuffle(rng)).take(26).toList();
    return thin(withClues(shell, chosen, answer), 0, solve);
  }

  bool _oneFillomino(LoopBoard b, List<List<int>> cut) {
    final k = see(b, joinedCells(b, cut));
    for (var c = 0; c < b.grid.size; c++) {
      for (final n in k.near(c)) {
        if (k.owner[c] != k.owner[n] &&
            k.regionOf(c).length == k.regionOf(n).length) {
          return false;
        }
      }
    }
    return true;
  }

  LoopBoard? _fillHitori(LoopBoard b, double keep) {
    final g = b.grid, k = see(b, List.filled(g.size, 0));
    final dark = <int>{};
    for (final c in everyCell(b).toList()..shuffle(rng)) {
      if (dark.length > g.size ~/ 5) break;
      if (k.near(c).any(dark.contains)) continue;
      dark.add(c);
      if (!k.together(everyCell(b).difference(dark))) dark.remove(c);
    }
    final light = everyCell(b).difference(dark);
    final part = scatter(board(g.w, g.h, blocked: dark), 1, 5);
    if (part == null) return null;
    final size = <int, int>{
      for (final r in part)
        for (final c in r) c: r.length,
    };
    final clues = <LoopClue>[];
    final used = <String>{};
    for (final c in light.toList()..shuffle(rng)) {
      final n = size[c]!;
      if (used.contains('r${c ~/ g.w} $n') || used.contains('c${c % g.w} $n')) {
        continue;
      }
      used.addAll(['r${c ~/ g.w} $n', 'c${c % g.w} $n']);
      clues.add(LoopClue('num', c, n: n));
    }
    // Закрашенное число повторяет чужое в своём ряду: иначе причины нет.
    for (final c in dark) {
      final twins = {
        for (final x in clues)
          if (light.contains(x.at) &&
              (x.at % g.w == c % g.w || x.at ~/ g.w == c ~/ g.w))
            x.n,
      }.toList();
      if (twins.isEmpty) return null;
      clues.add(LoopClue('num', c, n: pick(twins)));
    }
    final v = joinedCells(b, part);
    for (final c in dark) {
      v[c] |= 16;
    }
    final full = withClues(b, clues, v);
    final goal = see(full, v);
    if (!goal.base || !full.clues.every(goal.clueOk)) return null;
    return thin(full, keep, regionAnswers);
  }

  /// Две связные половины областей, обе у края.
  List<int>? _halves(LoopBoard b, List<List<int>> regions) {
    final k = see(b, List.filled(b.grid.size, 0));
    final n = regions.length;
    for (var t = 0; t < 60; t++) {
      final kind = [for (var i = 0; i < n; i++) rng.nextInt(2)];
      final sides = [<int>[], <int>[]];
      for (final (i, r) in regions.indexed) {
        sides[kind[i]].addAll(r);
      }
      if (sides.every(
        (s) => s.length * 4 > b.grid.size && k.together(s) && k.atRim(s),
      )) {
        return kind;
      }
    }
    return null;
  }

  LoopBoard? _flip(LoopBoard b, double keep) {
    final g = b.grid;
    final all = List.generate(g.size, (_) => <int>[]);
    for (var c = 0; c < g.size; c++) {
      for (var w = 1; c % g.w + w <= g.w; w++) {
        for (var h = 1; c ~/ g.w + h <= g.h; h++) {
          if (w * h < 2 || w * h > 10) continue;
          var m = 0;
          for (var j = 0; j < h; j++) {
            for (var i = 0; i < w; i++) {
              m |= 1 << c + j * g.w + i;
            }
          }
          all[c].add(m);
        }
      }
    }
    List<List<int>>? cut;
    cover(
      b,
      everyCell(b),
      [
        for (final l in all) [...l],
      ],
      (r) {
        cut = r;
        return false;
      },
      random: true,
    );
    if (cut == null || cut!.length < 5) return null;
    final kind = _halves(b, cut!);
    if (kind == null) return null;
    final v = joinedCells(b, cut!);
    final full = withClues(b, [
      for (final (i, r) in cut!.indexed)
        LoopClue('num', pick(r), n: r.length, text: kind[i] == 0 ? 'w' : 'b'),
    ], v);
    final answers = regionAnswersBoxed(full);
    if (answers.length != 1) return null;
    // Без деления на две задачи ответов больше: иначе режим — просто обычный.
    return full;
  }

  List<List<int>> regionAnswersBoxed(LoopBoard b) {
    final g = b.grid, k = see(b, List.filled(b.grid.size, 0));
    final byCell = List.generate(g.size, (_) => <int>[]);
    for (var c = 0; c < g.size; c++) {
      for (var w = 1; c % g.w + w <= g.w; w++) {
        for (var h = 1; c ~/ g.w + h <= g.h; h++) {
          var m = 0;
          for (var j = 0; j < h; j++) {
            for (var i = 0; i < w; i++) {
              m |= 1 << c + j * g.w + i;
            }
          }
          if (k.pieceOk(cellsOf(m))) byCell[c].add(m);
        }
      }
    }
    final out = <List<int>>[];
    cover(b, everyCell(b), byCell, (r) {
      final v = joinedCells(b, r);
      if (see(b, v).base) out.add(v);
      return out.length < 2;
    });
    return out;
  }

  LoopBoard? _galaxies(LoopBoard b) {
    final g = b.grid, wide = 2 * g.w - 1;
    final k = see(b, List.filled(g.size, 0));
    int? mirror(int at, int c) {
      final x = at % wide - c % g.w, y = at ~/ wide - c ~/ g.w;
      return x < 0 || y < 0 || x >= g.w || y >= g.h ? null : y * g.w + x;
    }

    final owner = List.filled(g.size, -1);
    final centres = <int>[], cut = <List<int>>[];
    for (final at in List.generate(
      wide * (2 * g.h - 1),
      (i) => i,
    )..shuffle(rng)) {
      final heart = k.aroundPoint(at).toSet().toList();
      if (heart.any((c) => owner[c] >= 0)) continue;
      final want = 1 + rng.nextInt(9), r = [...heart];
      for (final c in heart) {
        owner[c] = cut.length;
      }
      for (var t = 0; t < 40 && r.length < want; t++) {
        final n = pick(k.near(pick(r)).toList()), m = mirror(at, n);
        if (owner[n] >= 0 || m == null || owner[m] >= 0) continue;
        owner[n] = owner[m] = cut.length;
        r.addAll({n, m});
      }
      centres.add(at);
      cut.add(r..sort());
    }
    if (owner.contains(-1) || cut.length < 4) return null;
    if (cut.where((r) => r.length < 3).length > cut.length ~/ 2) return null;
    final kind = _halves(b, cut);
    if (kind == null) return null;
    final v = joinedCells(b, cut);
    final full = withClues(b, [
      for (final (i, at) in centres.indexed)
        LoopClue('gal', at, text: kind[i] == 0 ? 'w' : 'b'),
    ], v);
    // Куски каждой галактики: растут парами, чужих центров не трогают.
    final byCell = List.generate(g.size, (_) => <int>[]);
    final hearts = [for (final at in centres) k.aroundPoint(at).toSet()];
    for (final (i, at) in centres.indexed) {
      final banned = {
        for (final (j, h) in hearts.indexed)
          if (i != j && h.length == 1) h.single,
      };
      final start = hearts[i].fold(0, (m, c) => m | 1 << c);
      final seen = {start};
      final queue = [start];
      while (queue.isNotEmpty) {
        tick();
        final m = queue.removeLast(), r = cellsOf(m);
        if (see(full, List.filled(g.size, 0)).pieceOk(r)) {
          byCell[r.first].add(m);
        }
        for (final c in r) {
          for (final n in k.near(c)) {
            final z = mirror(at, n);
            if (m >> n & 1 == 1 || z == null) continue;
            if (banned.contains(n) || banned.contains(z)) continue;
            final next = m | 1 << n | 1 << z;
            if (seen.add(next)) queue.add(next);
          }
        }
        if (seen.length > 60000) throw TooDeep();
      }
    }
    final out = <List<int>>[];
    cover(full, everyCell(full), byCell, (r) {
      final v = joinedCells(full, r);
      if (see(full, v).base) out.add(v);
      return out.length < 2;
    });
    return out.length == 1 ? full : null;
  }

  LoopBoard? _starBuilder(LoopBoard b) {
    final g = b.grid, k = see(b, List.filled(g.size, 0));
    final stars = pick(starSets(g));
    final owner = List.filled(g.size, -1);
    for (final (i, s) in stars.indexed) {
      owner[s] = i;
    }
    while (owner.contains(-1)) {
      final c = rng.nextInt(g.size);
      if (owner[c] < 0) continue;
      final n = pick(k.near(c).toList());
      if (owner[n] < 0) owner[n] = owner[c];
    }
    final cut = [
      for (var i = 0; i < stars.length; i++)
        [
          for (var c = 0; c < g.size; c++)
            if (owner[c] == i) c,
        ],
    ];
    final v = joinedCells(b, cut);
    for (final s in stars) {
      v[s] |= 16;
    }
    final walls = [
      for (var c = 0; c < g.size; c++)
        for (final (way, name) in const [(0, 'r'), (1, 'd')])
          if (knotStep(rule, g, c, way) case final n
              when n >= 0 && owner[n] != owner[c])
            LoopClue('wall', c, text: name),
    ];
    return thin(withClues(b, walls, v), 0, regionAnswers);
  }

  LoopBoard? _yours(LoopBoard b) {
    final g = b.grid, k = see(b, List.filled(g.size, 0));
    final taken = List.filled(g.size, -1);
    final shapes = <List<int>>[];
    bool free(int c, int id) =>
        taken[c] < 0 &&
        k.near(c).every((n) => taken[n] < 0 || taken[n] ~/ 2 == id ~/ 2);
    List<int>? grow(int id, int from) {
      if (!free(from, id)) return null;
      final r = [from];
      taken[from] = id;
      final want = 2 + rng.nextInt(4);
      for (var t = 0; t < 30 && r.length < want; t++) {
        final n = pick(k.near(pick(r)).toList());
        if (!free(n, id)) continue;
        taken[n] = id;
        r.add(n);
      }
      if (r.length > 1) return r..sort();
      taken[from] = -1;
      return null;
    }

    final pairs = max(2, g.size ~/ 13);
    for (var t = 0; t < 200 && shapes.length < 2 * pairs; t++) {
      final id = shapes.length;
      final a = grow(id, rng.nextInt(g.size));
      if (a == null) continue;
      List<int>? z;
      for (var u = 0; u < 12 && z == null; u++) {
        final edge = [
          for (final c in a)
            for (final n in k.near(c))
              if (taken[n] < 0) n,
        ];
        if (edge.isEmpty) break;
        z = grow(id + 1, pick(edge));
      }
      if (z == null) {
        for (final c in a) {
          taken[c] = -1;
        }
        continue;
      }
      shapes.addAll([a, z]);
    }
    if (shapes.length < 2 * pairs) return null;
    final v = joinedCells(b, shapes);
    final full = withClues(b, [
      for (final (i, r) in shapes.indexed)
        LoopClue('form', pick(r), text: fixedShape(g, shapes[i ^ 1])),
    ], v);
    if (!see(full, v).base) return null;
    return _yoursAnswers(full).length == 1 ? full : null;
  }

  List<List<int>> _yoursAnswers(LoopBoard b) {
    final g = b.grid, k = see(b, List.filled(g.size, 0));
    final clues = b.clues, at = {for (final c in clues) c.at};
    final taken = List.filled(g.size, -1), out = <List<int>>[];
    final shapes = <List<int>>[];
    List<List<int>> spots(String form, int cell) {
      final cells = [
        for (final p in form.split('.').map(int.parse)) (p % 16, p ~/ 16),
      ];
      return [
        for (final (hx, hy) in cells)
          if ([
                for (final (x, y) in cells)
                  (cell % g.w + x - hx, cell ~/ g.w + y - hy),
              ]
              case final moved
              when moved.every(
                (p) => p.$1 >= 0 && p.$2 >= 0 && p.$1 < g.w && p.$2 < g.h,
              ))
            [for (final (x, y) in moved) y * g.w + x],
      ];
    }

    bool lay(List<int> r, int id) {
      if (r.any((c) => taken[c] >= 0 || at.contains(c) && c != clues[id].at)) {
        return false;
      }
      return true;
    }

    bool go(Set<int> left) {
      tick();
      if (left.isEmpty) {
        final v = joinedCells(b, shapes);
        if (see(b, v).base) out.add(v);
        return out.length < 2;
      }
      final a = left.first;
      for (final z in left.skip(1).toList()) {
        // Форма каждой — та, что нарисована у соседки.
        for (final p in spots(clues[z].text, clues[a].at)) {
          if (!lay(p, a)) continue;
          for (final c in p) {
            taken[c] = a;
          }
          for (final q in spots(clues[a].text, clues[z].at)) {
            if (!lay(q, z) || !q.any((c) => k.near(c).any(p.contains))) {
              continue;
            }
            for (final c in q) {
              taken[c] = z;
            }
            shapes.addAll([p, q]);
            final more = go({...left}..removeAll({a, z}));
            shapes.length -= 2;
            for (final c in q) {
              taken[c] = -1;
            }
            if (!more) return false;
          }
          for (final c in p) {
            taken[c] = -1;
          }
        }
      }
      return true;
    }

    go({for (var i = 0; i < clues.length; i++) i});
    // Один ответ мог прийти разными парами.
    final seen = <String>{};
    return [
      for (final v in out)
        if (seen.add(v.join('.'))) v,
    ];
  }

  // ---- Двери ----
  LoopBoard? _doors(LoopBoard b, double keep) {
    final g = b.grid;
    final v = List.filled(g.size, 0);
    final all = [
      for (var c = 0; c < g.size; c++)
        for (final way in const [0, 1])
          if (knotStep(rule, g, c, way) >= 0) (c, way),
    ]..shuffle(rng);
    final part = .3 + rng.nextDouble() * .25;
    for (final (c, way) in all) {
      if (rng.nextDouble() > part) continue;
      knotLink(rule, g, v, c, way, true);
      if (!see(b, v).base) knotLink(rule, g, v, c, way, false);
    }
    final k = see(b, v);
    final full = withClues(b, [
      for (var c = 0; c < g.size; c++) LoopClue('num', c, n: k.seen(c)),
    ], v);
    return thin(full, keep, _doorAnswers);
  }

  List<List<int>> _doorAnswers(LoopBoard b) {
    final g = b.grid, out = <List<int>>[];
    // Стена: 0 — неизвестно, 1 — проход, 2 — дверь.
    final edge = List.generate(2, (_) => List.filled(g.size, 0));
    (int, int) slot(int c, int way) => switch (way) {
      0 => (0, c),
      1 => (1, c),
      2 => (0, c - 1),
      _ => (1, c - g.w),
    };
    int state(int c, int way) {
      if (knotStep(rule, g, c, way) < 0) return 2;
      final (k, at) = slot(c, way);
      return edge[k][at];
    }

    final log = <(int, int)>[];
    void set(int c, int way, int s) {
      final (k, at) = slot(c, way);
      edge[k][at] = s;
      log.add((k, at));
    }

    // Наименьшая и наибольшая длина взгляда по каждой стороне.
    (int, int) span(int c, int way) {
      var low = 0, high = 0, at = c, sure = true;
      while (state(at, way) != 2) {
        if (state(at, way) == 0) sure = false;
        at = knotStep(rule, g, at, way);
        high++;
        if (sure) low++;
      }
      return (low, high);
    }

    bool settle() {
      for (var again = true; again;) {
        again = false;
        for (final c in b.clues) {
          final s = [for (var way = 0; way < 4; way++) span(c.at, way)];
          final low = s.fold(0, (n, x) => n + x.$1);
          final high = s.fold(0, (n, x) => n + x.$2);
          if (low > c.n || high < c.n) return false;
          for (var way = 0; way < 4; way++) {
            final least = c.n - (high - s[way].$2);
            final most = c.n - (low - s[way].$1);
            var at = c.at;
            for (var i = 0; i < least; i++) {
              if (state(at, way) == 0) {
                set(at, way, 1);
                again = true;
              }
              at = knotStep(rule, g, at, way);
            }
            // Дальше наибольшего идти нельзя: там дверь, если путь известен.
            if (s[way].$1 == most) {
              at = c.at;
              for (var i = 0; i < most; i++) {
                at = knotStep(rule, g, at, way);
              }
              if (state(at, way) == 0) {
                set(at, way, 2);
                again = true;
              }
            }
          }
        }
      }
      return true;
    }

    bool linked() {
      final seen = {0}, queue = [0];
      while (queue.isNotEmpty) {
        final c = queue.removeLast();
        for (var way = 0; way < 4; way++) {
          if (state(c, way) == 2) continue;
          final n = knotStep(rule, g, c, way);
          if (seen.add(n)) queue.add(n);
        }
      }
      return seen.length == g.size;
    }

    bool go() {
      tick();
      final mark = log.length;
      bool back(bool r) {
        while (log.length > mark) {
          final (k, at) = log.removeLast();
          edge[k][at] = 0;
        }
        return r;
      }

      if (!settle() || !linked()) return back(true);
      (int, int)? open;
      find:
      for (final c in b.clues) {
        for (var way = 0; way < 4; way++) {
          var at = c.at;
          while (state(at, way) == 1) {
            at = knotStep(rule, g, at, way);
          }
          if (state(at, way) == 0) {
            open = (at, way);
            break find;
          }
        }
      }
      if (open == null) {
        for (var c = 0; c < g.size && open == null; c++) {
          for (final way in const [0, 1]) {
            if (state(c, way) == 0) open = (c, way);
          }
        }
      }
      if (open == null) {
        final v = [
          for (var c = 0; c < g.size; c++)
            (knotStep(rule, g, c, 0) >= 0 && edge[0][c] == 2 ? 1 : 0) |
                (knotStep(rule, g, c, 1) >= 0 && edge[1][c] == 2 ? 2 : 0),
        ];
        out.add(v);
        return back(out.length < 2);
      }
      for (final s in const [1, 2]) {
        final here = log.length;
        set(open.$1, open.$2, s);
        final more = go();
        while (log.length > here) {
          final (k, at) = log.removeLast();
          edge[k][at] = 0;
        }
        if (!more) return back(false);
      }
      return back(true);
    }

    go();
    return out;
  }

  // ---- Прямоугольники ----
  List<int> _outline(LoopGrid g, List<(int, int, int, int)> all) {
    final v = List.filled(g.size, 0);
    for (final (x, y, w, h) in all) {
      for (var i = 0; i < w; i++) {
        v[y * g.w + x + i] |= 1;
        v[(y + h) * g.w + x + i] |= 1;
      }
      for (var j = 0; j < h; j++) {
        v[(y + j) * g.w + x] |= 2;
        v[(y + j) * g.w + x + w] |= 2;
      }
    }
    return v;
  }

  /// Стороны и углы не общие; пересекаться рамки вправе.
  bool _boxesMeet((int, int, int, int) a, (int, int, int, int) b) {
    Set<int> links((int, int, int, int) r) => {
      for (var i = 0; i < r.$3; i++) ...[
        (r.$2 * 100 + r.$1 + i) * 2,
        ((r.$2 + r.$4) * 100 + r.$1 + i) * 2,
      ],
      for (var j = 0; j < r.$4; j++) ...[
        ((r.$2 + j) * 100 + r.$1) * 2 + 1,
        ((r.$2 + j) * 100 + r.$1 + r.$3) * 2 + 1,
      ],
    };
    bool onLine((int, int, int, int) r, int x, int y) =>
        (x == r.$1 || x == r.$1 + r.$3) && y >= r.$2 && y <= r.$2 + r.$4 ||
        (y == r.$2 || y == r.$2 + r.$4) && x >= r.$1 && x <= r.$1 + r.$3;
    bool corner((int, int, int, int) p, (int, int, int, int) q) => [
      (p.$1, p.$2),
      (p.$1 + p.$3, p.$2),
      (p.$1, p.$2 + p.$4),
      (p.$1 + p.$3, p.$2 + p.$4),
    ].any((c) => onLine(q, c.$1, c.$2));
    return links(a).intersection(links(b)).isEmpty &&
        !corner(a, b) &&
        !corner(b, a);
  }

  final _frames = <String, (List<(int, int, int, int)>, List<List<bool>>)>{};
  (List<(int, int, int, int)>, List<List<bool>>) _framesOf(int w, int h) =>
      _frames['$w $h'] ??= () {
        final least = rule == KnotRule.boxesAny ? 2 : 1;
        final all = [
          for (var x = 0; x < w; x++)
            for (var y = 0; y < h; y++)
              for (var a = least; x + a < w; a++)
                for (var c = least; y + c < h; c++)
                  if (rule == KnotRule.boxesAny || a == c) (x, y, a, c),
        ];
        return (
          all,
          [
            for (final p in all) [for (final q in all) _boxesMeet(p, q)],
          ],
        );
      }();

  LoopBoard? _boxes(LoopBoard b, int level, double keep) {
    final g = b.grid, wide = g.w - 1;
    final (all, meet) = _framesOf(g.w, g.h);
    final want = 2 + level ~/ 3;
    final chosen = <int>[];
    for (var t = 0; t < 400 && chosen.length < want; t++) {
      final i = rng.nextInt(all.length);
      if (chosen.every((j) => meet[i][j])) chosen.add(i);
    }
    if (chosen.length < want) return null;
    final frames = [for (final i in chosen) all[i]];
    bool cross((int, int, int, int) a, (int, int, int, int) z) =>
        a.$1 < z.$1 + z.$3 &&
        z.$1 < a.$1 + a.$3 &&
        a.$2 < z.$2 + z.$4 &&
        z.$2 < a.$2 + a.$4;
    if (!frames.any((a) => frames.any((z) => a != z && cross(a, z)))) {
      return null;
    }
    int value((int, int, int, int) r) =>
        rule == KnotRule.boxesSquare ? r.$3 : r.$3 * r.$4;
    int sum(Iterable<(int, int, int, int)> list, int f) {
      final x = f % wide, y = f ~/ wide;
      return list
          .where(
            (r) => x >= r.$1 && y >= r.$2 && x < r.$1 + r.$3 && y < r.$2 + r.$4,
          )
          .fold(0, (n, r) => n + value(r));
    }

    final v = _outline(g, frames);
    final bank = [for (final r in frames) r.$3]..sort();
    final shell = board(
      g.w,
      g.h,
      answer: v,
      bank: rule == KnotRule.boxesSquare ? [for (final n in bank) '$n'] : [],
    );
    final full = withClues(shell, [
      for (var f = 0; f < wide * (g.h - 1); f++)
        LoopClue('num', f, n: sum(frames, f)),
    ], v);
    List<List<int>> solve(LoopBoard b) {
      final left = {for (final c in b.clues) c.at: c.n};
      final covers = [
        for (final r in all)
          [
            for (final f in left.keys)
              if (sum([r], f) > 0) f,
          ],
      ];
      final sizes = <int, int>{};
      for (final n in b.words.skip(1).map(int.parse)) {
        sizes[n] = (sizes[n] ?? 0) + 1;
      }
      final squares = rule == KnotRule.boxesSquare;
      final out = <List<int>>[];
      final picked = <int>[];
      final banned = List.filled(all.length, 0);
      bool go(int from) {
        tick();
        final f = left.entries.where((e) => e.value > 0).firstOrNull?.key;
        if (f == null) {
          final done = !squares || sizes.values.every((n) => n == 0);
          if (done) {
            out.add(_outline(g, [for (final i in picked) all[i]]));
            if (out.length > 1) return false;
          }
          // Рамка, не задевающая ни одного числа, тоже меняет ответ.
          for (var i = from; i < all.length; i++) {
            if (covers[i].any((x) => true) && covers[i].isNotEmpty) continue;
            if (squares && (sizes[all[i].$3] ?? 0) == 0) continue;
            if (!picked.every((j) => meet[i][j])) continue;
            picked.add(i);
            if (squares) sizes[all[i].$3] = sizes[all[i].$3]! - 1;
            final more = go(i + 1);
            picked.removeLast();
            if (squares) sizes[all[i].$3] = sizes[all[i].$3]! + 1;
            if (!more) return false;
          }
          return true;
        }
        final tried = <int>[];
        for (var i = 0; i < all.length; i++) {
          if (banned[i] > 0 || !covers[i].contains(f)) continue;
          final n = value(all[i]);
          if (covers[i].any((x) => left[x]! < n)) continue;
          if (squares && (sizes[n] ?? 0) == 0) continue;
          if (!picked.every((j) => meet[i][j])) continue;
          for (final x in covers[i]) {
            left[x] = left[x]! - n;
          }
          if (squares) sizes[n] = sizes[n]! - 1;
          picked.add(i);
          final more = go(from);
          picked.removeLast();
          if (squares) sizes[n] = sizes[n]! + 1;
          for (final x in covers[i]) {
            left[x] = left[x]! + n;
          }
          if (!more) return false;
          banned[i]++;
          tried.add(i);
        }
        for (final i in tried) {
          banned[i]--;
        }
        return true;
      }

      go(0);
      return out;
    }

    return thin(full, keep, solve);
  }

  // ---- Четыре ветра ----
  LoopBoard? _winds(LoopBoard b, double keep) {
    final g = b.grid;
    final stars = rule == KnotRule.starWinds ? pick(starSets(g)) : <int>[];
    final owner = List.filled(g.size, -1);
    for (final s in stars) {
      owner[s] = -2;
    }
    final v = List.filled(g.size, 0);
    final roots = <int>[];
    // Числа сажаются по одному и выпускают лучи случайной длины.
    while (owner.contains(-1)) {
      final open = [
        for (var c = 0; c < g.size; c++)
          if (owner[c] == -1) c,
      ];
      final c = pick(open);
      owner[c] = c;
      roots.add(c);
      for (final way in [0, 1, 2, 3]..shuffle(rng)) {
        final want = rng.nextInt(max(4, g.w - 1));
        var at = c;
        for (var i = 0; i < want; i++) {
          final n = knotStep(rule, g, at, way);
          if (n < 0 || owner[n] != -1) break;
          knotLink(rule, g, v, at, way, true);
          owner[n] = c;
          at = n;
        }
      }
    }
    if (roots.any((c) => see(b, v).mask[c] == 0)) return null;
    if (roots.length > g.size ~/ 3) return null;
    final shell = withClues(b, [for (final c in roots) LoopClue('num', c)], v);
    final k = see(shell, v);
    final full = withClues(shell, [
      for (final c in roots) LoopClue('num', c, n: k.wind(c)),
    ], v);
    return _windAnswers(full).length == 1 ? full : null;
  }

  List<List<int>> _windAnswers(LoopBoard b) {
    final g = b.grid, out = <List<int>>[];
    final roots = {for (final c in b.clues) c.at: c.n};
    for (final stars in rule == KnotRule.starWinds ? starSets(g) : [<int>[]]) {
      if (stars.any(roots.containsKey)) continue;
      if (roots.values.fold(0, (a, n) => a + n) + roots.length + stars.length !=
          g.size) {
        return out;
      }
      final taken = List.filled(g.size, false);
      for (final c in [...roots.keys, ...stars]) {
        taken[c] = true;
      }
      final v = List.filled(g.size, 0);
      // Всегда берётся клетка, до которой дотягивается меньше всего чисел.
      final left = {...roots};
      List<(int, int, List<int>)> reach(int cell) => [
        for (var way = 0; way < 4; way++)
          () {
            // Дальше своих клеток луч вправе идти по уже проложенной части.
            final path = [cell];
            var at = cell, laid = false;
            for (var i = 0; i < g.size; i++) {
              final from = at;
              at = knotStep(rule, g, at, way);
              if (at < 0 || at == cell) return null;
              if (laid && !knotLinked(rule, g, v, from, way)) return null;
              if (roots.containsKey(at)) {
                return left[at]! >= path.length ? (at, way, path) : null;
              }
              if (taken[at]) {
                laid = true;
              } else {
                path.add(at);
              }
            }
            return null;
          }(),
      ].nonNulls.toList();
      bool go() {
        tick();
        List<(int, int, List<int>)>? best;
        for (var c = 0; c < g.size; c++) {
          if (taken[c]) continue;
          final r = reach(c);
          if (r.isEmpty) return true;
          if (best == null || r.length < best.length) best = r;
          if (r.length == 1) break;
        }
        if (best == null) {
          out.add([...v]);
          return out.length < 2;
        }
        for (final (root, way, path) in best) {
          for (final c in path) {
            taken[c] = true;
            knotLink(rule, g, v, c, way, true);
          }
          left[root] = left[root]! - path.length;
          final more = go();
          left[root] = left[root]! + path.length;
          for (final c in path) {
            taken[c] = false;
            knotLink(rule, g, v, c, way, false);
          }
          if (!more) return false;
        }
        return true;
      }

      if (!go()) return out;
    }
    // Один луч мог набраться частями в разном порядке.
    final seen = <String>{};
    return [
      for (final v in out)
        if (seen.add(v.join('.'))) v,
    ];
  }

  // ---- Пути ----
  /// Все пути, проходящие каждую клетку [r] по разу.
  List<List<int>> _walks(KnotCase k, List<int> r) {
    final set = r.toSet(), out = <List<int>>[];
    final path = <int>[];
    void go(int c) {
      tick();
      path.add(c);
      if (path.length == r.length) {
        if (path.first < path.last) out.add([...path]);
      } else {
        for (final n in k.near(c)) {
          if (set.contains(n) && !path.contains(n)) go(n);
        }
      }
      path.removeLast();
    }

    r.forEach(go);
    return out;
  }

  void _lay(LoopGrid g, List<int> v, List<int> path) {
    for (var i = 0; i + 1 < path.length; i++) {
      knotLink(
        rule,
        g,
        v,
        path[i],
        knotWay(rule, g, path[i], path[i + 1]),
        true,
      );
    }
  }

  LoopBoard? _rassi(LoopBoard b) {
    final g = b.grid;
    final cut = scatter(b, 3, 7);
    if (cut == null || cut.length < 4) return null;
    final shell = board(g.w, g.h, regions: letters(g, cut));
    final k = see(shell, List.filled(g.size, 0));
    bool touch(int a, int z) => k.near(a, 8).contains(z);
    final walks = [
      for (final r in cut)
        [
          for (final p in _walks(k, r))
            if (!touch(p.first, p.last)) p,
        ],
    ];
    if (walks.any((w) => w.isEmpty)) return null;
    final out = <List<int>>[];
    final chosen = <List<int>>[];
    // Концы трёх попарно соседних областей по двум задачам не разложить.
    bool even() {
      final n = chosen.length, kind = List.filled(n, -1);
      bool meet(int a, int z) => [
        chosen[a].first,
        chosen[a].last,
      ].any((p) => touch(p, chosen[z].first) || touch(p, chosen[z].last));
      for (var s = 0; s < n; s++) {
        if (kind[s] >= 0) continue;
        kind[s] = 0;
        final queue = [s];
        while (queue.isNotEmpty) {
          final a = queue.removeLast();
          for (var z = 0; z < n; z++) {
            if (a == z || !meet(a, z)) continue;
            if (kind[z] == kind[a]) return false;
            if (kind[z] < 0) {
              kind[z] = 1 - kind[a];
              queue.add(z);
            }
          }
        }
      }
      return true;
    }

    bool go() {
      tick();
      if (chosen.length == cut.length) {
        final v = List.filled(g.size, 0);
        for (final p in chosen) {
          _lay(g, v, p);
        }
        if (see(shell, v).base) out.add(v);
        return out.length < 2;
      }
      for (final p in walks[chosen.length]) {
        chosen.add(p);
        final more = !even() || go();
        chosen.removeLast();
        if (!more) return false;
      }
      return true;
    }

    go();
    if (out.length != 1) return null;
    if (walks.where((w) => w.length > 1).length * 2 < walks.length) return null;
    return withClues(shell, const [], out.single);
  }

  final _yins = <String, List<int>>{};

  /// Все раскраски «инь-ян»: обе стороны связны, одноцветных квадратов нет.
  List<int> _yinPool(LoopBoard b) => _yins['${b.grid.w} ${b.grid.h}'] ??= () {
    final g = b.grid, k = see(b, List.filled(b.grid.size, 0));
    final out = <int>[];
    void go(int c, int light) {
      if (c == g.size) {
        final a = [
          for (var i = 0; i < c; i++)
            if (light >> i & 1 == 1) i,
        ];
        final z = [
          for (var i = 0; i < c; i++)
            if (light >> i & 1 == 0) i,
        ];
        if (a.isNotEmpty && z.isNotEmpty && k.together(a) && k.together(z)) {
          out.add(light);
        }
        return;
      }
      for (final v in const [0, 1]) {
        final now = light | v << c;
        if (c % g.w > 0 && c >= g.w) {
          final n =
              (now >> c & 1) +
              (now >> c - 1 & 1) +
              (now >> c - g.w & 1) +
              (now >> c - g.w - 1 & 1);
          if (n == 0 || n == 4) continue;
        }
        go(c + 1, now);
      }
    }

    go(0, 0);
    return out;
  }();

  LoopBoard? _yin(LoopBoard b) {
    final g = b.grid;
    final pool = _yinPool(b);
    final light = pick(pool), cells = cellsOf(light);
    if (cells.length * 3 < g.size) return null;
    // Белая область режется на пути, шагая по свободным соседям.
    final k = see(b, List.filled(g.size, 0));
    final left = cells.toSet(), paths = <List<int>>[];
    while (left.isNotEmpty) {
      final ends = [
        for (final c in left)
          if (k.near(c).where(left.contains).length < 2) c,
      ];
      final path = [pick(ends.isEmpty ? left.toList() : ends)];
      left.remove(path.first);
      while (true) {
        final next = [
          for (final n in k.near(path.last))
            if (left.contains(n)) n,
        ];
        if (next.isEmpty || path.length > 3 && rng.nextInt(5) == 0) break;
        // Сначала туда, откуда выходов меньше: меньше обрывков.
        next.shuffle(rng);
        next.sort(
          (a, z) => k
              .near(a)
              .where(left.contains)
              .length
              .compareTo(k.near(z).where(left.contains).length),
        );
        path.add(next.first);
        left.remove(next.first);
      }
      if (path.length < 2) return null;
      paths.add(path);
    }
    if (paths.length < 2 || paths.length > 6) return null;
    final v = List.filled(g.size, 0);
    for (final p in paths) {
      _lay(g, v, p);
    }
    final pairs = [
      for (final (i, p) in paths.indexed)
        for (final c in [p.first, p.last])
          LoopClue('let', c, text: String.fromCharCode(65 + i)),
    ];
    if (!see(withClues(b, pairs), v).base) return null;
    final black = [
      for (var c = 0; c < g.size; c++)
        if (light >> c & 1 == 0) c,
    ]..shuffle(rng);
    List<List<int>> solve(LoopBoard b) {
      final out = <List<int>>[];
      var must = 0, dark = 0;
      for (final c in b.clues) {
        c.kind == 'blk' ? dark |= 1 << c.at : must |= 1 << c.at;
      }
      final ends = <String, List<int>>{};
      for (final c in b.clues) {
        if (c.kind == 'let') (ends[c.text] ??= []).add(c.at);
      }
      final list = ends.values.toList();
      for (final m in _yinPool(b)) {
        if (m & must != must || m & dark != 0) continue;
        final v = List.filled(g.size, 0);
        bool walk(int i, int at, int open) {
          tick();
          if (at == list[i][1]) {
            if (i + 1 < list.length) {
              final s = list[i + 1][0];
              return walk(i + 1, s, open & ~(1 << s));
            }
            if (open == 0) out.add([...v]);
            return out.length < 2;
          }
          for (var way = 0; way < 4; way++) {
            final n = knotStep(rule, g, at, way);
            if (n < 0 || open >> n & 1 == 0) continue;
            if (must >> n & 1 == 1 && n != list[i][1]) continue;
            knotLink(rule, g, v, at, way, true);
            final more = walk(i, n, open & ~(1 << n));
            knotLink(rule, g, v, at, way, false);
            if (!more) return false;
          }
          return true;
        }

        if (!walk(0, list[0][0], m & ~(1 << list[0][0]))) break;
      }
      return out;
    }

    // Чёрные камни добавляются, только пока ответов больше одного.
    var clues = pairs;
    for (var i = 0; i <= 4; i++) {
      final now = withClues(b, clues, v);
      if (solve(now).length == 1) return now;
      if (i >= black.length) return null;
      clues = [...clues, LoopClue('blk', black[i])];
    }
    return null;
  }

  LoopBoard? _anglers(LoopBoard b, int level) {
    final g = b.grid;
    final want = 3 + level ~/ 2;
    final k = see(b, List.filled(g.size, 0));
    final used = <int>{}, paths = <List<int>>[];
    for (var t = 0; t < 200 && paths.length < want; t++) {
      final path = [rng.nextInt(g.size)];
      if (used.contains(path.first)) continue;
      final len = 3 + rng.nextInt(6);
      while (path.length <= len) {
        final next = [
          for (final n in k.near(path.last))
            if (!used.contains(n) && !path.contains(n)) n,
        ];
        if (next.isEmpty) break;
        path.add(pick(next));
      }
      if (path.length < 3) continue;
      used.addAll(path);
      paths.add(path);
    }
    if (paths.length < want) return null;
    final v = List.filled(g.size, 0);
    for (final p in paths) {
      _lay(g, v, p);
    }
    final full = withClues(b, [
      for (final p in paths) ...[
        LoopClue('ang', p.first, n: p.length - 1),
        LoopClue('fish', p.last),
      ],
    ], v);
    final fish = {for (final p in paths) p.last};
    final anglers = {for (final p in paths) p.first: p.length - 1};
    final out = <List<int>>[];
    // Все лески каждого рыбака, потом совместный выбор.
    final lines = <List<(int, List<int>)>>[];
    for (final MapEntry(:key, :value) in anglers.entries) {
      final own = <(int, List<int>)>[];
      void go(List<int> path, int mask) {
        tick();
        if (path.length == value + 1) {
          if (fish.contains(path.last)) own.add((mask, [...path]));
          return;
        }
        for (final n in k.near(path.last)) {
          if (mask >> n & 1 == 1 || anglers.containsKey(n)) continue;
          if (fish.contains(n) && path.length < value) continue;
          go([...path, n], mask | 1 << n);
        }
      }

      go([key], 1 << key);
      lines.add(own);
    }
    lines.sort((a, z) => a.length.compareTo(z.length));
    final chosen = <List<int>>[];
    bool go(int mask) {
      tick();
      if (chosen.length == lines.length) {
        final v = List.filled(g.size, 0);
        for (final p in chosen) {
          _lay(g, v, p);
        }
        out.add(v);
        return out.length < 2;
      }
      for (final (m, p) in lines[chosen.length]) {
        if (m & mask != 0) continue;
        chosen.add(p);
        final more = go(mask | m);
        chosen.removeLast();
        if (!more) return false;
      }
      return true;
    }

    go(0);
    if (out.length != 1) return null;
    if (lines.where((l) => l.length > 1).length < lines.length - 1) return null;
    return full;
  }

  // ---- Восьмые обороты ----
  LoopBoard? _achtel(LoopBoard b, double keep) {
    final g = b.grid;
    List<List<int>> solve(LoopBoard b, {int cap = 2, bool random = false}) {
      final want = {for (final c in b.clues) c.at: c.n};
      final out = <List<int>>[];
      final path = <int>[], ways = <int>[];
      var seen = 0;
      final from = want.keys.firstOrNull ?? 0;
      bool sound(int at) {
        // Каждой непройденной клетке нужны два выхода.
        for (var c = 0; c < g.size; c++) {
          if (seen >> c & 1 == 1) continue;
          var n = 0;
          for (var way = 0; way < 8 && n < 2; way++) {
            final x = knotStep(rule, g, c, way);
            if (x >= 0 && (seen >> x & 1 == 0 || x == at || x == from)) n++;
          }
          if (n < 2) return false;
        }
        return true;
      }

      bool go(int at) {
        tick();
        path.add(at);
        seen |= 1 << at;
        bool leave(bool r) {
          path.removeLast();
          seen &= ~(1 << at);
          return r;
        }

        if (path.length == g.size) {
          final way = knotWay(rule, g, at, from);
          if (way < 0) return leave(true);
          final back = const [2, 3, 0, 1, 6, 7, 4, 5];
          if (want[at] case final n?
              when knotAngle(back[ways.last], way) != n) {
            return leave(true);
          }
          if (want[from] case final n?
              when knotAngle(back[way], ways.first) != n) {
            return leave(true);
          }
          final v = List.filled(g.size, 0);
          for (final (i, c) in path.indexed) {
            knotLink(rule, g, v, c, i < ways.length ? ways[i] : way, true);
          }
          final row = v.join('.');
          if (!out.any((x) => x.join('.') == row)) out.add(v);
          return leave(out.length < cap);
        }
        if (!sound(at)) return leave(true);
        final order = [0, 1, 2, 3, 4, 5, 6, 7];
        if (random) order.shuffle(rng);
        for (final way in order) {
          final n = knotStep(rule, g, at, way);
          if (n < 0 || seen >> n & 1 == 1) continue;
          if (ways.isNotEmpty) {
            final came = const [2, 3, 0, 1, 6, 7, 4, 5][ways.last];
            if (want[at] case final a? when knotAngle(came, way) != a) continue;
          }
          ways.add(way);
          final more = go(n);
          ways.removeLast();
          if (!more) return leave(false);
        }
        return leave(true);
      }

      go(from);
      return out;
    }

    budget = 200000;
    final v = solve(b, cap: 1, random: true).firstOrNull;
    if (v == null) return null;
    final k = see(b, v);
    final full = withClues(b, [
      for (var c = 0; c < g.size; c++)
        LoopClue(
          'num',
          c,
          n: () {
            final two = [
              for (var w = 0; w < 8; w++)
                if (k.mask[c] >> w & 1 == 1) w,
            ];
            return knotAngle(two[0], two[1]);
          }(),
        ),
    ], v);
    budget = 6000000;
    return thin(full, keep, solve);
  }

  // ---- Петли из общего списка ----
  LoopBoard? _loop(LoopBoard b, int level) {
    final g = b.grid, w = g.w, h = g.h;
    switch (rule) {
      case KnotRule.kurarin:
        final pool = loopPool(g);
        final answer = pick(pool), n = bits(answer);
        if (n * 10 < g.size * 6 || n == g.size) return null;
        final k = see(b, fromEdges(g, answer));
        final wide = 2 * w - 1;
        final dots = [
          for (var at = 0; at < wide * (2 * h - 1); at++)
            if (at % wide % 2 == 1 || at ~/ wide % 2 == 1)
              LoopClue('dot', at, text: k.dotKind(at)),
        ];
        final kept = narrow(b, dots, pool, answer, most: 30);
        return kept == null ? null : withClues(b, kept, k.v);
      case KnotRule.kurarinKurotto:
        final blocked = _apart(b, 2 + level ~/ 3);
        final pool = loopPool(g, blocked: blocked);
        final shell = board(w, h, blocked: blocked);
        final answer = pick(pool), n = bits(answer);
        if (n * 10 < g.size * 5) return null;
        final k = see(shell, fromEdges(g, answer));
        final numbers = [
          for (final c in blocked) LoopClue('num', c, n: k.kurotto(c)),
        ];
        final wide = 2 * w - 1;
        final dots = [
          for (var at = 0; at < wide * (2 * h - 1); at++)
            if (at % wide % 2 == 1 || at ~/ wide % 2 == 1)
              LoopClue('dot', at, text: k.dotKind(at)),
        ];
        final left = [
          for (final e in pool)
            if (() {
              final x = see(shell, fromEdges(g, e));
              return numbers.every(x.clueOk);
            }())
              e,
        ];
        final kept = narrow(shell, dots, left, answer, most: 26);
        return kept == null
            ? null
            : withClues(shell, [...numbers, ...kept], k.v);
      case KnotRule.bhaiBahan:
        final pool = loopPool(g);
        final answer = pick(pool);
        if (bits(answer) * 10 < g.size * 6) return null;
        final k = see(b, fromEdges(g, answer));
        final rings = <LoopClue>[];
        for (final c in [...k.loops.single]..shuffle(rng)) {
          if (rings.any(
            (o) => g.neighbours(c).contains(o.at) && k.turn(o.at) == k.turn(c),
          )) {
            continue;
          }
          rings.add(
            LoopClue('run', c, n: rng.nextInt(5) == 0 ? -1 : k.sameRun(c)),
          );
        }
        final kept = narrow(b, rings, pool, answer, most: 18);
        if (kept == null) return null;
        final done = withClues(b, kept, k.v);
        return see(done, k.v).base ? done : null;
      case KnotRule.landSea:
        final pool = loopPool(g, need: g.size);
        final order = {
          for (final e in pool) e: see(b, fromEdges(g, e)).loops.single,
        };
        final answer = pick(pool), path = order[answer]!;
        final land = <int>{};
        bool ok(List<int> p) {
          for (var i = 0; i < p.length; i++) {
            if ([0, 1, 2].every((k) => land.contains(p[(i + k) % p.length]))) {
              return false;
            }
          }
          return true;
        }

        for (final c in [...path]..shuffle(rng)) {
          land.add(c);
          if (!ok(path)) land.remove(c);
        }
        if (order.entries.where((e) => ok(e.value)).length != 1) return null;
        final sea = everyCell(b).difference(land);
        return board(w, h, shaded: sea, answer: fromEdges(g, answer));
      case KnotRule.mukonn:
        final pool = loopPool(g, need: g.size);
        final answer = pick(pool), k = see(b, fromEdges(g, answer));
        final all = <LoopClue>[];
        for (var c = 0; c < g.size; c++) {
          for (final (way, name) in const [
            (0, 'r'),
            (1, 'd'),
            (2, 'l'),
            (3, 'u'),
          ]) {
            final len = k.ray(c, way).length;
            if (len == 0) continue;
            if (k.mask[c] >> way & 1 == 1) {
              var n = 0;
              for (final x in k.ray(c, way)) {
                n++;
                if (k.turn(x)) break;
              }
              all.add(LoopClue('muk', c, n: n, text: name));
            } else {
              all.add(LoopClue('muk', c, n: 1 + rng.nextInt(len), text: name));
            }
          }
        }
        final kept = narrow(b, all, pool, answer, most: 24);
        return kept == null ? null : withClues(b, kept, k.v);
      case KnotRule.quadLoop:
        return _quadLoop(b);
      case KnotRule.happiness:
        return _happiness(b, level);
      case KnotRule.retsurin || KnotRule.sentinels:
        return _coded(b, level);
      case KnotRule.bosnian:
        final pool = _apartPool(b);
        final v = pick(pool), k = see(b, v);
        if (k.linkCount < g.size ~/ 3) return null;
        final n = 2 + rng.nextInt(4);
        final given = [
          for (var c = 0; c < g.size; c++)
            if (!k.visits(c) && k.around(c) == n) c,
        ];
        if (given.length < 2) return null;
        final shell = board(
          w,
          h,
          blocked: given.toSet(),
          number: n,
          clues: [for (final c in given) LoopClue('num', c, n: n)],
        );
        var same = 0;
        for (final x in pool) {
          final o = see(shell, x);
          if (given.any(o.visits)) continue;
          if (o.base && ++same > 1) return null;
        }
        return same == 1 ? withClues(shell, shell.clues, v) : null;
      case KnotRule.yajilinStars:
        final stars = pick(starSets(g));
        final k0 = see(b, List.filled(g.size, 0));
        final signs = <int>{};
        final spare = g.size - stars.length;
        final want = (spare.isOdd ? 1 : 2) + 2 + rng.nextInt(2) * 2;
        for (final c in everyCell(b).toList()..shuffle(rng)) {
          if (signs.length == want) break;
          if (!stars.contains(c)) signs.add(c);
        }
        final shell = board(w, h, blocked: signs);
        final pool = [
          for (final e in loopPool(g, blocked: signs, need: spare - want))
            if (see(shell, fromEdges(g, e)).base) e,
        ];
        final mine = [
          for (final e in pool)
            if (stars.every((s) => see(shell, fromEdges(g, e)).shade(s))) e,
        ];
        if (mine.isEmpty) return null;
        final answer = pick(mine), k = see(shell, fromEdges(g, answer));
        final clues = [
          for (final c in signs)
            () {
              final ways = [
                for (final (way, name) in const [
                  (0, 'r'),
                  (1, 'd'),
                  (2, 'l'),
                  (3, 'u'),
                ])
                  if (k0.ray(c, way).length > 1) name,
              ];
              final way = pick(ways);
              return LoopClue(
                'yaj',
                c,
                n: k.ray(c, knotWayOf(way)).where(k.shade).length,
                text: way,
              );
            }(),
        ];
        final n = pool.where((e) {
          final x = see(shell, fromEdges(g, e));
          return clues.every(x.clueOk);
        }).length;
        return n == 1 ? withClues(shell, clues, k.v) : null;
      case KnotRule.masyuStars:
        final sets = starSets(g);
        final stars = pick(sets);
        final cut = _starRegions(b, stars);
        final shell = board(w, h, regions: letters(g, cut));
        final fits = [
          for (final s in sets)
            if ({for (final c in s) shell.regions[c]}.length == w) s,
        ];
        if (fits.length > 6) return null;
        final all = loopPool(g);
        final free = loopPool(g, blocked: stars.toSet());
        final answer = pick(free);
        if (bits(answer) * 10 < g.size * 5) return null;
        final k = see(shell, fromEdges(g, answer));
        final pearls = [
          for (final c in k.loops.single)
            for (final kind in const ['mw', 'mb'])
              if (k.clueOk(LoopClue(kind, c))) LoopClue(kind, c),
        ];
        if (pearls.length < 3) return null;
        // Петля без оглядки на звёзды перебирается вся: звёзды сверяются после.
        final kept = narrow(shell, pearls, free, answer, most: 12);
        if (kept == null) return null;
        final done = withClues(shell, kept);
        var n = 0;
        for (final e in all) {
          final x = see(done, fromEdges(g, e));
          if (!kept.every(x.clueOk)) continue;
          n += fits.where((s) => !s.any(x.visits)).length;
          if (n > 1) return null;
        }
        if (n != 1) return null;
        final v = [...k.v];
        for (final s in stars) {
          v[s] |= 16;
        }
        return withClues(shell, kept, v);
      default:
        throw UnsupportedError(rule.slug);
    }
  }

  /// Несоседние клетки для подсказок.
  Set<int> _apart(LoopBoard b, int n) {
    final out = <int>{};
    for (final c in everyCell(b).toList()..shuffle(rng)) {
      if (out.length == n) break;
      if (!b.grid.neighbours(c).any(out.contains)) out.add(c);
    }
    return out;
  }

  List<List<int>> _starRegions(LoopBoard b, List<int> stars) {
    final g = b.grid, owner = List.filled(g.size, -1);
    for (final (i, s) in stars.indexed) {
      owner[s] = i;
    }
    while (owner.contains(-1)) {
      final c = rng.nextInt(g.size);
      if (owner[c] < 0) continue;
      final n = pick(g.neighbours(c).toList());
      if (owner[n] < 0) owner[n] = owner[c];
    }
    return [
      for (var i = 0; i < stars.length; i++)
        [
          for (var c = 0; c < g.size; c++)
            if (owner[c] == i) c,
        ],
    ];
  }

  final _thinLoops = <String, List<List<int>>>{};
  List<List<int>> _apartPool(LoopBoard b) =>
      _thinLoops['${b.grid.w} ${b.grid.h}'] ??= [
        for (final e in loops(b.grid.w, b.grid.h))
          if (fromEdges(b.grid, e) case final v when see(b, v).apart) v,
      ];

  LoopBoard? _quadLoop(LoopBoard b) {
    final g = b.grid, half = g.w ~/ 2;
    final small = LoopGrid(half, half);
    final pool = [for (final e in loops(half, half)) fromEdges(small, e)];
    List<int> place(int part, List<int> v) {
      final out = List.filled(g.size, 0);
      final dx = part.isOdd ? half : 0, dy = part > 1 ? half : 0;
      for (var c = 0; c < v.length; c++) {
        out[(c ~/ half + dy) * g.w + c % half + dx] = v[c];
      }
      return out;
    }

    // Зеркальный ряд у стыка: подпись стороны позволяет стыковать быстро.
    final probe = KnotCase(KnotRule.kurarin, board(half, half), const []);
    String side(List<int> v, int way) {
      final m = KnotCase(KnotRule.kurarin, probe.b, v).mask;
      return [
        for (var i = 0; i < half; i++)
          switch (way) {
            0 =>
              '${m[i * half + half - 1] & 10} ${m[i * half + half - 1] >> 2 & 1}',
            2 => '${m[i * half] & 10} ${m[i * half] & 1}',
            1 =>
              '${m[(half - 1) * half + i] & 5} ${m[(half - 1) * half + i] >> 3 & 1}',
            _ => '${m[i] & 5} ${m[i] >> 1 & 1}',
          },
      ].join('|');
    }

    final byLeft = <String, List<int>>{}, byTop = <String, List<int>>{};
    final right = <String>[],
        down = <String>[],
        left = <String>[],
        top = <String>[];
    for (final (i, v) in pool.indexed) {
      right.add(side(v, 0));
      down.add(side(v, 1));
      left.add(side(v, 2));
      top.add(side(v, 3));
      (byLeft[left[i]] ??= []).add(i);
      (byTop[top[i]] ??= []).add(i);
    }
    List<List<int>> join(
      List<Set<int>> can, {
      int cap = 2,
      bool random = false,
    }) {
      final out = <List<int>>[];
      List<int> mix(Iterable<int> l) =>
          random ? (l.toList()..shuffle(rng)) : l.toList();
      for (final a in mix(can[0])) {
        for (final z in mix(byLeft[right[a]] ?? const [])) {
          if (!can[1].contains(z)) continue;
          for (final c in mix(byTop[down[a]] ?? const [])) {
            if (!can[2].contains(c)) continue;
            for (final d in mix(byLeft[right[c]] ?? const [])) {
              if (!can[3].contains(d) || top[d] != down[z]) continue;
              tick();
              out.add([a, z, c, d]);
              if (out.length >= cap) return out;
            }
          }
        }
      }
      return out;
    }

    final every = {for (var i = 0; i < pool.length; i++) i};
    final made = join(List.filled(4, every), cap: 1, random: true);
    if (made.isEmpty) return null;
    final parts = [for (final (p, i) in made.single.indexed) place(p, pool[i])];
    final v = [
      for (var c = 0; c < g.size; c++) parts.fold(0, (n, x) => n | x[c]),
    ];
    if (made.single.toSet().length < 3) return null;
    final k = see(b, v);
    if (!k.base) return null;
    final idle = [
      for (var c = 0; c < g.size; c++)
        if (!k.visits(c)) c,
    ]..shuffle(rng);
    String text(int c) {
      final parts = k.visitsAround(c);
      return parts.isEmpty
          ? '0'
          : [for (final n in parts) rng.nextInt(6) == 0 ? '?' : '$n'].join('.');
    }

    final clues = [
      for (final c in idle)
        if (k.visitsAround(c).isNotEmpty) LoopClue('tap', c, text: text(c)),
    ];
    List<List<int>> solve(LoopBoard b) {
      final can = [
        for (var p = 0; p < 4; p++)
          () {
            final own = [
              for (final c in b.clues)
                if ((c.at % g.w < half ? 0 : 1) +
                        (c.at ~/ g.w < half ? 0 : 2) ==
                    p)
                  c,
            ];
            return {
              for (final (i, v) in pool.indexed)
                if (() {
                  final k = see(b, place(p, v));
                  return own.every((c) => !k.visits(c.at) && k.clueOk(c));
                }())
                  i,
            };
          }(),
      ];
      return join(can);
    }

    final full = withClues(b, clues, v);
    if (solve(full).length != 1) return null;
    final less = thin(full, .1, solve);
    if (less == null || less.clues.length < 3) return null;
    return LoopBoard(
      w: g.w,
      h: g.h,
      blocked: {for (final c in less.clues) c.at},
      clues: less.clues,
      words: less.words,
    );
  }

  LoopBoard? _happiness(LoopBoard b, int level) {
    final g = b.grid;
    final blocked = _apart(b, 4 + rng.nextInt(3));
    final shell = board(g.w, g.h, blocked: blocked);
    final pool = [
      for (final e in loopPool(g, blocked: blocked))
        if (see(shell, fromEdges(g, e)).base) e,
    ];
    if (pool.length < 2) return null;
    final answer = pick(pool), k = see(shell, fromEdges(g, answer));
    final kinds = [
      'yaj',
      'wall',
      'tap',
      'kob',
      'yaj',
      'wall',
      'tap',
    ].take(blocked.length).toList()..shuffle(rng);
    final clues = <LoopClue>[];
    for (final (i, c) in blocked.indexed) {
      final ways = [
        for (final (way, name) in const [
          (0, 'r'),
          (1, 'd'),
          (2, 'l'),
          (3, 'u'),
        ])
          if (k.ray(c, way).length > 1) (way, name),
      ];
      final (way, name) = pick(ways);
      switch (kinds[i]) {
        case 'yaj':
          clues.add(
            LoopClue(
              'yaj',
              c,
              n: k.ray(c, way).where(k.shade).length,
              text: name,
            ),
          );
        case 'wall':
          clues.add(
            LoopClue(
              k.loopInside(c) ? 'in' : 'out',
              c,
              n: k.ray(c, way).where((x) => k.mask[x] >> way & 1 == 1).length,
              text: name,
            ),
          );
        case 'tap':
          final parts = k.visitsAround(c);
          if (parts.isEmpty) return null;
          clues.add(
            LoopClue(
              'tap',
              c,
              text: [for (final n in parts) rng.nextInt(6) == 0 ? '?' : '$n']
                  .join('.'),
            ),
          );
        default:
          clues.add(LoopClue('kob', c, n: k.near(c).where(k.shade).length));
      }
    }
    var n = 0;
    for (final e in pool) {
      final x = see(shell, fromEdges(g, e));
      if (clues.every(x.clueOk) && ++n > 1) return null;
    }
    return withClues(shell, clues, k.v);
  }

  LoopBoard? _coded(LoopBoard b, int level) {
    final g = b.grid;
    final blocked = _apart(b, 4 + rng.nextInt(3) + level ~/ 4);
    final shell = board(g.w, g.h, blocked: blocked);
    final barred = blocked;
    final pool = rule == KnotRule.sentinels
        ? [
            for (final v in _apartPool(b))
              if (KnotCase(KnotRule.bhaiBahan, shell, v) case final k
                  when !barred.any(k.visits))
                v,
          ]
        : [
            for (final e in loopPool(g, blocked: blocked))
              if (fromEdges(g, e) case final v
                  when KnotCase(KnotRule.happiness, shell, v).base)
                v,
          ];
    if (pool.length < 2) return null;
    final v = pick(pool), k = see(shell, v);
    if (rule == KnotRule.sentinels && k.linkCount < g.size ~/ 3) return null;
    final names = <int, String>{};
    final letters = ['A', 'B', 'C', 'D', 'E', 'F', 'G']..shuffle(rng);
    String name(int n) => names[n] ??= letters[names.length];
    final clues = <LoopClue>[];
    for (final c in blocked) {
      if (rule == KnotRule.sentinels) {
        var n = 0;
        for (var way = 0; way < 4; way++) {
          for (final x in k.ray(c, way)) {
            if (blocked.contains(x)) break;
            if (k.visits(x)) n++;
          }
        }
        if (n == 0) {
          clues.add(LoopClue('let', c, text: '0'));
        } else {
          clues.add(LoopClue('let', c, text: name(n)));
        }
      } else {
        var row = 0, column = 0;
        for (var x = 0; x < g.size; x++) {
          if (!k.shade(x)) continue;
          if (x ~/ g.w == c ~/ g.w) row++;
          if (x % g.w == c % g.w) column++;
        }
        if (row == column) return null;
        clues.add(
          LoopClue('let', c, text: name(rng.nextBool() ? row : column)),
        );
      }
      if (names.length > 6) return null;
    }
    // Шифр обязан что-то связывать: хотя бы одна буква повторяется.
    if (names.length == clues.length) return null;
    final done = withClues(shell, clues, v);
    var n = 0;
    for (final x in pool) {
      if (see(done, x).base && ++n > 1) return null;
    }
    return n == 1 ? done : null;
  }
}

List<(int, int)> sizesOf(KnotRule rule) {
  const five = [
    (4, 4), (5, 4), (5, 5), (5, 5), (5, 5), (6, 5), (6, 5), (6, 6), //
    (6, 6), (6, 6), (6, 6),
  ];
  return switch (rule) {
    KnotRule.squareJam => const [
      (5, 5), (6, 5), (6, 6), (6, 6), (7, 6), (7, 6), (7, 7), (7, 7), //
      (8, 7), (8, 8), (8, 8),
    ],
    KnotRule.quadJam => const [
      (9, 9), (9, 9), (9, 11), (9, 11), (9, 11), (9, 11), //
      (9, 11), (9, 11), (9, 11), (9, 11), (9, 11),
    ],
    KnotRule.fiveCells || KnotRule.fiveDeshon => const [
      (5, 4), (5, 4), (5, 5), (5, 5), (5, 5), (6, 5), (6, 5), (5, 6), //
      (7, 5), (7, 5), (5, 7),
    ],
    KnotRule.signFour => const [
      (4, 4), (4, 4), (5, 4), (5, 4), (6, 4), (6, 4), (4, 6), (6, 6), //
      (6, 6), (6, 6), (6, 6),
    ],
    KnotRule.ringFillomino => const [
      (4, 4), (5, 4), (5, 5), (5, 5), (6, 5), (6, 5), (6, 5), (6, 6), //
      (6, 6), (6, 6), (6, 6),
    ],
    KnotRule.fillHitori => const [
      (4, 4), (4, 4), (4, 4), (5, 4), (5, 4), (5, 5), (5, 5), (5, 5), //
      (5, 5), (5, 5), (5, 5),
    ],
    KnotRule.pentaStars || KnotRule.starBuilder => const [
      (5, 5), (5, 5), (5, 5), (5, 5), (5, 5), (5, 5), (6, 6), (6, 6), //
      (6, 6), (6, 6), (6, 6),
    ],
    KnotRule.starWinds ||
    KnotRule.yajilinStars ||
    KnotRule.masyuStars => const [
      (5, 5), (5, 5), (5, 5), (5, 5), (5, 5), (5, 5), (6, 6), (6, 6), //
      (6, 6), (6, 6), (6, 6),
    ],
    KnotRule.itsYours => const [
      (5, 5), (6, 5), (6, 6), (6, 6), (7, 6), (7, 6), (7, 7), (7, 7), //
      (7, 7), (7, 7), (7, 7),
    ],
    // Поле петли по точкам: узлов на один больше, чем клеток.
    KnotRule.boxesSquare || KnotRule.boxesAny => const [
      (6, 6), (6, 6), (7, 6), (7, 7), (7, 7), (7, 7), (8, 7), (8, 8), //
      (8, 8), (8, 8), (8, 8),
    ],
    KnotRule.quadLoop => const [
      (6, 6), (6, 6), (6, 6), (8, 8), (8, 8), (8, 8), (8, 8), (8, 8), //
      (8, 8), (8, 8), (8, 8),
    ],
    KnotRule.landSea => const [
      (4, 4), (5, 4), (6, 4), (6, 5), (6, 5), (5, 6), (6, 6), (6, 6), //
      (6, 6), (6, 6), (6, 6),
    ],
    KnotRule.mukonn => const [
      (4, 4), (5, 4), (6, 4), (6, 5), (6, 5), (5, 6), (6, 6), (6, 6), //
      (6, 6), (6, 6), (6, 6),
    ],
    KnotRule.achtel => const [
      (4, 3), (4, 4), (4, 4), (4, 4), (5, 4), (5, 4), (5, 4), (5, 5), //
      (5, 5), (5, 5), (5, 5),
    ],
    KnotRule.yinLink => const [
      (4, 4), (4, 4), (4, 4), (5, 4), (5, 4), (5, 4), (5, 5), (5, 5), //
      (5, 5), (5, 5), (5, 5),
    ],
    KnotRule.fourWinds || KnotRule.ringWinds => const [
      (5, 4), (5, 5), (6, 5), (6, 6), (6, 6), (7, 6), (7, 7), (7, 7), //
      (7, 7), (8, 8), (8, 8),
    ],
    KnotRule.anglers => const [
      (5, 5), (5, 5), (6, 5), (6, 6), (6, 6), (6, 6), (7, 6), (7, 7), //
      (7, 7), (7, 7), (7, 7),
    ],
    KnotRule.bosnian || KnotRule.sentinels => const [
      (5, 5), (5, 5), (5, 5), (6, 5), (6, 5), (6, 5), (6, 6), (6, 6), //
      (6, 6), (6, 6), (6, 6),
    ],
    KnotRule.boxBlob || KnotRule.doubleRassi => const [
      (5, 4), (5, 5), (5, 5), (6, 5), (6, 5), (6, 6), (6, 6), (6, 6), //
      (6, 6), (7, 6), (7, 6),
    ],
    KnotRule.doors => const [
      (3, 3), (4, 4), (4, 4), (5, 4), (5, 5), (5, 5), (5, 5), (6, 5), //
      (6, 6), (6, 6), (6, 6),
    ],
    KnotRule.kurarin ||
    KnotRule.kurarinKurotto ||
    KnotRule.bhaiBahan ||
    KnotRule.happiness ||
    KnotRule.retsurin => const [
      (4, 4), (5, 4), (5, 5), (5, 5), (5, 5), (6, 5), (6, 5), (6, 5), //
      (6, 6), (6, 6), (6, 6),
    ],
    _ => five,
  };
}

void main(List<String> args) {
  final rule = KnotRule.values.firstWhere((r) => r.slug == args.first);
  final seconds = args.length > 1 ? int.parse(args[1]) : 20;
  final gen = Gen(rule, args.length > 2 ? int.parse(args[2]) : 20261231);
  final path = args.length > 3 ? args[3] : 'tools/world_loops/${rule.slug}.txt';
  final clock = Stopwatch()..start();
  final rows = <String>[];
  final sizes = sizesOf(rule);
  for (final (level, (w, h)) in sizes.indexed) {
    final until = seconds * 1000 * (level + 1) ~/ sizes.length;
    LoopBoard? best;
    var tries = 0, deep = 0, made = 0;
    while (clock.elapsedMilliseconds < until || tries == 0) {
      tries++;
      LoopBoard? b;
      try {
        b = gen.attempt(w, h, level);
      } on TooDeep {
        deep++;
      }
      if (b == null) continue;
      final v = b.words.first.split('.').map(int.parse).toList();
      if (!rule.isSolved(b, rule.answer(b)) ||
          rule.isSolved(b, rule.start(b))) {
        stdout.writeln('СБОЙ ${rule.slug} ${b.encode()} ${v.length}');
        continue;
      }
      if (rows.contains(b.encode())) continue;
      made++;
      // Из найденных берётся доска, где подсказок меньше.
      if (best == null || b.clues.length < best.clues.length) best = b;
      if (made >= 12) break;
    }
    stdout.writeln(
      '${rule.name} $w×$h: попыток $tries, глубоких $deep, вышло $made',
    );
    if (best != null) rows.add(best.encode());
  }
  File(path).writeAsStringSync('${rows.join('\n')}\n');
  stdout.writeln('${rule.slug}: ${rows.length}');
}
