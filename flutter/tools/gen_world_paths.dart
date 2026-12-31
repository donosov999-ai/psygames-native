// Банк досок «чемпионатных дорожек»: dart run tools/gen_world_paths.dart <режим|all> [зерно]
//
// Каждая доска перебирается целиком: либо раскладкой участков по клеткам, либо
// точным покрытием поля готовыми фигурами. В банк идёт доска с одним решением.
// Поиск с потолком шагов: не уложился — доска отбрасывается, а не считается верной.
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/paths.dart';

typedef Piece = ({int cells, int edges});

class TooDeep implements Exception {}

class Gen {
  Gen(this.rule, int seed) : rng = Random(seed);
  final PathRule rule;
  final Random rng;
  int _budget = 0;

  T pick<T>(List<T> list) => list[rng.nextInt(list.length)];

  void _tick() {
    if (--_budget < 0) throw TooDeep();
  }

  /// Решения доски, не больше [cap].
  List<int> solutions(LoopBoard b, {int cap = 2, int budget = 3000000}) {
    _budget = budget;
    return switch (rule) {
      PathRule.mintonette ||
      PathRule.hungarianLink ||
      PathRule.ringring => _byNodes(b, cap),
      PathRule.persistence => _walks(b, cap),
      PathRule.golemGrad => _byNodes(b, cap),
      PathRule.doubleCountry || PathRule.permaculture => _pairs(b, cap),
      _ => _cover(b, _pieces(b), cap),
    };
  }

  // ---- Участки клетка за клеткой ----
  List<int> _byNodes(LoopBoard b, int cap) {
    final g = b.grid;
    final ends = {
      for (final c in b.clues)
        if (c.kind != 'num') c.at,
    };
    final mask = List.filled(g.size, 0);
    final found = <int>[];
    void go(int cell, int edges) {
      _tick();
      if (found.length >= cap) return;
      if (cell == g.size) {
        if (rule.solved(b, edges)) found.add(edges);
        return;
      }
      final have = sidesIn(mask[cell]);
      final right = g.step(cell, loopRight), down = g.step(cell, loopDown);
      for (var pickR = 0; pickR < 2; pickR++) {
        if (pickR == 1 &&
            (right < 0 ||
                b.blocked.contains(right) ||
                b.blocked.contains(cell))) {
          continue;
        }
        for (var pickD = 0; pickD < 2; pickD++) {
          if (pickD == 1 &&
              (down < 0 ||
                  b.blocked.contains(down) ||
                  b.blocked.contains(cell))) {
            continue;
          }
          final n = have + pickR + pickD;
          final fits = b.blocked.contains(cell)
              ? n == 0
              : rule == PathRule.golemGrad
              ? (ends.contains(cell)
                        ? n == 1
                        : n == 2 || n == 0 && !b.shaded.contains(cell)) &&
                    !_filled(g, mask, cell, n)
              : rule == PathRule.ringring
              ? n == 2 || n == 4
              : n == (ends.contains(cell) ? 1 : 2);
          if (!fits) continue;
          if (pickR == 1) mask[right] |= loopLeft;
          if (pickD == 1) mask[down] |= loopUp;
          go(
            cell + 1,
            edges |
                (pickR == 1 ? 1 << g.rightEdge(cell) : 0) |
                (pickD == 1 ? 1 << g.downEdge(cell) : 0),
          );
          if (pickR == 1) mask[right] &= ~loopLeft;
          if (pickD == 1) mask[down] &= ~loopUp;
        }
      }
    }

    go(0, 0);
    return found;
  }

  /// Квадрат 2×2 целиком под дорожками, если в [cell] будет [n] участков.
  bool _filled(LoopGrid g, List<int> mask, int cell, int n) =>
      n > 0 &&
      cell >= g.w &&
      cell % g.w > 0 &&
      mask[cell - 1] != 0 &&
      mask[cell - g.w] != 0 &&
      mask[cell - g.w - 1] != 0;

  // ---- Две петли на одном поле ----
  static final _loops = <String, List<Piece>>{};

  List<Piece> loops(LoopGrid g) => _loops['${g.w} ${g.h}'] ??= () {
    // Петля — граница связного набора граней; одиночность проверяет обход.
    final faces = (g.w - 1) * (g.h - 1);
    final borders = [
      for (var f = 0; f < faces; f++)
        () {
          final c = f ~/ (g.w - 1) * g.w + f % (g.w - 1);
          return 1 << g.rightEdge(c) |
              1 << g.rightEdge(c + g.w) |
              1 << g.downEdge(c) |
              1 << g.downEdge(c + 1);
        }(),
    ];
    final out = <Piece>[];
    var edges = 0;
    for (var i = 1; i < 1 << faces; i++) {
      edges ^= borders[(i & -i).bitLength - 1];
      final t = LoopTrace.read(g, edges);
      if (t != null) {
        out.add((cells: t.order.fold(0, (m, c) => m | 1 << c), edges: edges));
      }
    }
    return out;
  }();

  List<int> _pairs(LoopBoard b, int cap) {
    final g = b.grid;
    final country = rule == PathRule.doubleCountry;
    bool alone(Piece p, {bool full = false}) {
      final own = [
        for (final c in b.clues)
          if (p.cells >> c.at & 1 == 1) c,
      ];
      final set = {
        for (var c = 0; c < g.size; c++)
          if (p.cells >> c & 1 == 1) c,
      };
      if (!country) {
        return own.every((c) => circleOk(b, p.edges, set, c, full: full));
      }
      // Вошла в область — ровно один проход; число области совпадает.
      final crossed = <String, int>{};
      for (final e in _bits(p.edges)) {
        final (a, z) = g.ends(e);
        if (b.regions[a] == b.regions[z]) continue;
        crossed[b.regions[a]] = (crossed[b.regions[a]] ?? 0) + 1;
        crossed[b.regions[z]] = (crossed[b.regions[z]] ?? 0) + 1;
      }
      if (crossed.isEmpty || crossed.values.any((n) => n != 2)) return false;
      return b.clues.every((c) {
        final cells = b.regionCells[b.regions[c.at]]!;
        final n = cells.where(set.contains).length;
        return n == 0 || n == c.n;
      });
    }

    final first = [
      for (final p in loops(g))
        if (alone(p, full: true)) p,
    ];
    final second = country
        ? first
        : [
            for (final p in loops(g))
              if (alone(p)) p,
          ];
    final must = country ? 0 : b.clues.fold(0, (m, c) => m | 1 << c.at);
    final found = <int>{};
    for (final (i, p) in first.indexed) {
      for (final q in country ? first.skip(i + 1) : second) {
        _tick();
        if (p.cells & q.cells != 0 || (p.cells | q.cells) & must != must) {
          continue;
        }
        if (rule.solved(b, p.edges | q.edges)) found.add(p.edges | q.edges);
        if (found.length >= cap) return found.toList();
      }
    }
    return found.toList();
  }

  Iterable<int> _bits(int m) sync* {
    for (; m != 0; m &= m - 1) {
      yield (m & -m).bitLength - 1;
    }
  }

  // ---- Змея между двумя точками ----
  List<int> _walks(LoopBoard b, int cap) {
    final g = b.grid;
    final ends = [
      for (final c in b.clues)
        if (c.kind == 'end') c.at,
    ];
    final found = <int>[];
    snakes(g, ends.first, (path, edges) {
      if (path.last == ends.last && rule.solved(b, edges)) found.add(edges);
      return found.length < cap;
    });
    return found;
  }

  /// Все змеи из клетки, которые не касаются себя даже углом.
  void snakes(
    LoopGrid g,
    int start,
    bool Function(List<int> path, int edges) visit,
  ) {
    final path = [start];
    var open = true;
    void go(int edges) {
      _tick();
      if (path.length > 1) open = visit(path, edges);
      if (!open) return;
      for (final next in g.neighbours(path.last)) {
        var clear = true;
        for (var i = 0; clear && i + 1 < path.length; i++) {
          final dx = (path[i] % g.w - next % g.w).abs();
          final dy = (path[i] ~/ g.w - next ~/ g.w).abs();
          if (dx > 1 || dy > 1) continue;
          clear = i == path.length - 2 && dx + dy == 2;
        }
        if (!clear) continue;
        final edge = g.between(path.last, next);
        path.add(next);
        go(edges | 1 << edge);
        path.removeLast();
        if (!open) return;
      }
    }

    go(0);
  }

  // ---- Точное покрытие ----
  List<Piece> _pieces(LoopBoard b) {
    final g = b.grid;
    final out = <Piece>[];
    final clueAt = {for (final c in b.clues) c.at: c};
    switch (rule) {
      case PathRule.urumiSpirals:
        for (final clue in b.clues) {
          final walk = [clue.at];
          void grow(int edges, int cells) {
            _tick();
            if (walk.length > 1) {
              if (!spiralOk(g, walk)) return;
              if (clue.n < 0 || walk.length - 1 == clue.n) {
                out.add((cells: cells, edges: edges));
              }
              if (clue.n >= 0 && walk.length > clue.n) return;
            }
            for (final next in g.neighbours(walk.last)) {
              if (cells >> next & 1 == 1 || clueAt.containsKey(next)) continue;
              final e = g.between(walk.last, next);
              walk.add(next);
              grow(edges | 1 << e, cells | 1 << next);
              walk.removeLast();
            }
          }

          grow(0, 1 << clue.at);
        }
      case PathRule.snakePit:
        for (var start = 0; start < g.size; start++) {
          snakes(g, start, (path, edges) {
            if (path.last < start) return true;
            for (final c in path) {
              final clue = clueAt[c];
              if (clue == null) continue;
              final end = c == path.first || c == path.last;
              if (clue.kind == 'end' && !end || clue.kind == 'body' && end) {
                return true;
              }
              if (clue.kind == 'size' && path.length != clue.n) return true;
            }
            out.add((cells: path.fold(0, (m, c) => m | 1 << c), edges: edges));
            return true;
          });
        }
      case PathRule.curveData:
        for (final clue in b.clues) {
          out.addAll(_stretched(b, clue));
        }
      default:
        break;
    }
    return out;
  }

  /// Все растяжения схемы, накрывающие клетку подсказки.
  Iterable<Piece> _stretched(LoopBoard b, LoopClue clue) {
    final g = b.grid;
    final text = clue.text;
    // Схема: для каждого узла маска сторон и номера соседей по этим сторонам.
    final knots = <(int, Map<int, int>)>[];
    for (var i = 0; i < text.length;) {
      final m = int.parse(text[i++], radix: 16);
      final to = <int, int>{};
      for (final side in const [loopUp, loopRight, loopDown, loopLeft]) {
        if (m & side != 0) to[side] = text.codeUnitAt(i++) - 103;
      }
      knots.add((m, to));
    }
    final others = {
      for (final c in b.clues)
        if (c.at != clue.at) c.at,
    };
    final found = <int, Piece>{};
    final at = List.filled(knots.length, -1);
    // Рёбра дерева в порядке обхода от нулевого узла.
    final order = <(int, int, int)>[];
    final seen = {0};
    for (var i = 0; i < knots.length; i++) {
      knots[i].$2.forEach((side, to) {
        if (seen.add(to)) order.add((i, side, to));
      });
    }
    void lay(int k, int cells, int edges) {
      _tick();
      if (k == order.length) {
        if (cells >> clue.at & 1 == 1) {
          found[edges] = (cells: cells, edges: edges);
        }
        return;
      }
      final (from, side, to) = order[k];
      var here = at[from], c = cells, e = edges;
      while (true) {
        final next = g.step(here, side);
        if (next < 0 || c >> next & 1 == 1 || others.contains(next)) return;
        e |= 1 << g.between(here, next);
        c |= 1 << next;
        here = next;
        at[to] = here;
        lay(k + 1, c, e);
      }
    }

    for (var start = 0; start < g.size; start++) {
      if (others.contains(start)) continue;
      at[0] = start;
      lay(0, 1 << start, 0);
    }
    return found.values;
  }

  List<int> _cover(LoopBoard b, List<Piece> pieces, int cap) {
    final g = b.grid;
    final byCell = List.generate(g.size, (_) => <Piece>[]);
    final all = (1 << g.size) - 1;
    for (final p in pieces) {
      byCell[(p.cells & -p.cells).bitLength - 1].add(p);
    }
    // Кусок записан у младшей клетки: младшая свободная клетка обязана быть его началом.
    final found = <int>[];
    void go(int cells, int edges) {
      _tick();
      if (found.length >= cap) return;
      if (cells == all) {
        if (rule.solved(b, edges) && !found.contains(edges)) found.add(edges);
        return;
      }
      final free = (~cells & all);
      final cell = (free & -free).bitLength - 1;
      for (final p in byCell[cell]) {
        if (p.cells & cells == 0) go(cells | p.cells, edges | p.edges);
      }
    }

    go(0, 0);
    return found;
  }

  // ---- Сочинение досок ----
  /// Случайное разбиение поля на дорожки.
  List<List<int>>? partition(LoopGrid g, int atLeast, int atMost) {
    final order = [for (var e = 0; e < g.edgeCount; e++) e]..shuffle(rng);
    final degree = List.filled(g.size, 0),
        group = List.generate(g.size, (i) => i);
    final size = List.filled(g.size, 1);
    int root(int x) => group[x] == x ? x : group[x] = root(group[x]);
    var edges = 0;
    for (final e in order) {
      final (a, b) = g.ends(e);
      final ra = root(a), rb = root(b);
      if (degree[a] == 2 || degree[b] == 2 || ra == rb) continue;
      if (size[ra] + size[rb] > atMost) continue;
      degree[a]++;
      degree[b]++;
      group[ra] = rb;
      size[rb] += size[ra];
      edges |= 1 << e;
    }
    final paths = linePaths(g, edges);
    if (paths == null || degree.contains(0)) return null;
    return paths.any((p) => p.length < atLeast) ? null : paths;
  }

  int edgesOf(LoopGrid g, List<int> path) {
    var edges = 0;
    for (var i = 1; i < path.length; i++) {
      edges |= 1 << g.between(path[i - 1], path[i]);
    }
    return edges;
  }

  LoopBoard? attempt(int w, int h, double keep) {
    final g = LoopGrid(w, h);
    LoopBoard board(
      List<LoopClue> clues, {
      Set<int> blocked = const {},
      Set<int> shaded = const {},
    }) => LoopBoard(
      w: w,
      h: h,
      clues: clues..sort((a, z) => a.at.compareTo(z.at)),
      blocked: blocked,
      shaded: shaded,
    );
    LoopBoard? unique(LoopBoard b) {
      final s = solutions(b);
      return s.length == 1 ? b.copyWith(solution: s.single) : null;
    }

    switch (rule) {
      case PathRule.mintonette || PathRule.hungarianLink:
        final paths = partition(g, 3, g.size ~/ 2);
        if (paths == null || paths.length > 2 + g.size ~/ 7) return null;
        final clues = <LoopClue>[];
        for (final p in paths) {
          final turns = pathTurns(g, p), straight = p.length - 2 - turns;
          if (rule == PathRule.mintonette) {
            final told = rng.nextDouble() < .55 + keep ? turns : -1;
            clues
              ..add(LoopClue('ring', p.first, n: told))
              ..add(LoopClue('ring', p.last, n: told));
          } else {
            final flip = rng.nextBool();
            clues
              ..add(LoopClue('ring', p.first, n: flip ? turns : straight))
              ..add(LoopClue('ring', p.last, n: flip ? straight : turns));
          }
        }
        return unique(board(clues));
      case PathRule.urumiSpirals:
        // Спирали укладываются с угла: берём случайный кусок у первой свободной клетки.
        final clues = <LoopClue>[];
        var cells = 0;
        final all = (1 << g.size) - 1;
        while (cells != all) {
          final free = [
            for (var c = 0; c < g.size; c++)
              if (cells >> c & 1 == 0) c,
          ];
          final options = <List<int>>[];
          for (final start in free) {
            final walk = [start];
            void grow(int used) {
              if (walk.length > 1) {
                if (!spiralOk(g, walk)) return;
                if (walk.contains(free.first) && walk.length > 2) {
                  options.add([...walk]);
                }
              }
              if (walk.length > 9) return;
              for (final n in g.neighbours(walk.last)) {
                if (used >> n & 1 == 1) continue;
                walk.add(n);
                grow(used | 1 << n);
                walk.removeLast();
              }
            }

            grow(cells | 1 << start);
          }
          if (options.isEmpty) return null;
          options.shuffle(rng);
          final p = options
              .take(3)
              .reduce((a, z) => pathTurns(g, a) >= pathTurns(g, z) ? a : z);
          clues.add(
            LoopClue(
              'ring',
              p.first,
              n: rng.nextDouble() < .5 + keep ? p.length - 1 : -1,
            ),
          );
          for (final c in p) {
            cells |= 1 << c;
          }
        }
        return unique(board(clues));
      case PathRule.snakePit:
        final cells = <int, int>{};
        final found = <int>[];
        _budget = 400000;
        final pool = <Piece>[];
        for (var s = 0; s < g.size; s++) {
          snakes(g, s, (path, edges) {
            if (path.last > s && path.length <= 9) {
              pool.add((
                cells: path.fold(0, (m, c) => m | 1 << c),
                edges: edges,
              ));
            }
            return path.length < 9 || true;
          });
        }
        pool.shuffle(rng);
        found.addAll(_cover(board([]), pool, 1));
        if (found.isEmpty) return null;
        final paths = linePaths(g, found.single)!;
        final clues = <LoopClue>[];
        for (final p in paths) {
          for (final c in p) {
            cells[c] = p.length;
          }
          clues.add(LoopClue('size', pick(p), n: p.length));
          final end = rng.nextBool() ? p.first : p.last;
          if (clues.every((c) => c.at != end)) clues.add(LoopClue('end', end));
          if (p.length > 2) {
            final mid = p[1 + rng.nextInt(p.length - 2)];
            if (clues.every((c) => c.at != mid)) {
              clues.add(LoopClue('body', mid));
            }
          }
        }
        return _trim(board(clues), keep);
      case PathRule.curveData:
        final order = [for (var e = 0; e < g.edgeCount; e++) e]..shuffle(rng);
        final group = List.generate(g.size, (i) => i),
            size = List.filled(g.size, 1);
        int root(int x) => group[x] == x ? x : group[x] = root(group[x]);
        var edges = 0;
        final limit = 5 + rng.nextInt(4);
        for (final e in order) {
          final (a, b) = g.ends(e);
          final ra = root(a), rb = root(b);
          if (ra == rb || size[ra] + size[rb] > limit) continue;
          group[ra] = rb;
          size[rb] += size[ra];
          edges |= 1 << e;
        }
        final figures = lineFigures(g, edges);
        if (figures.fold(0, (n, f) => n + f.length) != g.size) return null;
        if (figures.any((f) => f.length < 3)) return null;
        return unique(
          board([
            for (final f in figures)
              LoopClue(
                'curve',
                pick(f.toList()),
                text: figureShape(g, edges, f),
              ),
          ]),
        );
      case PathRule.ringring:
        var edges = 0;
        final count = 2 + g.size ~/ 9;
        for (var tries = 0, placed = 0; tries < 60 && placed < count; tries++) {
          final x = rng.nextInt(w - 1), y = rng.nextInt(h - 1);
          final x2 = x + 1 + rng.nextInt(w - 1 - x),
              y2 = y + 1 + rng.nextInt(h - 1 - y);
          var ring = 0;
          for (var i = x; i < x2; i++) {
            ring |= 1 << g.rightEdge(y * w + i) | 1 << g.rightEdge(y2 * w + i);
          }
          for (var j = y; j < y2; j++) {
            ring |= 1 << g.downEdge(j * w + x) | 1 << g.downEdge(j * w + x2);
          }
          if (ring & edges != 0) continue;
          final next = edges | ring;
          final before = g.masks(edges), extra = g.masks(ring);
          var clean = true;
          for (var c = 0; c < g.size; c++) {
            if (before[c] != 0 &&
                extra[c] != 0 &&
                !(isStraight(before[c]) && isStraight(extra[c]))) {
              clean = false;
            }
          }
          if (!clean) continue;
          edges = next;
          placed++;
        }
        final mask = g.masks(edges);
        final blocked = {
          for (var c = 0; c < g.size; c++)
            if (mask[c] == 0) c,
        };
        if (blocked.length > g.size ~/ 4 || !mask.contains(15)) return null;
        return unique(board([], blocked: blocked));
      case PathRule.golemGrad:
        // Непересекающиеся дорожки, одна связная область, без квадратов.
        final used = <int>{};
        final paths = <List<int>>[];
        final want = 2 + rng.nextInt(2);
        for (var tries = 0; tries < 60 && paths.length < want; tries++) {
          final open = used.isEmpty
              ? [for (var c = 0; c < g.size; c++) c]
              : {for (final c in used) ...g.neighbours(c)}
                    .where((c) => !used.contains(c))
                    .toList();
          if (open.isEmpty) break;
          final p = [pick(open)];
          final length = 3 + rng.nextInt(5);
          while (p.length < length) {
            final next = [
              for (final n in g.neighbours(p.last))
                if (!used.contains(n) && !p.contains(n)) n,
            ];
            if (next.isEmpty) break;
            p.add(pick(next));
          }
          if (p.length < 3) continue;
          used.addAll(p);
          paths.add(p);
        }
        if (paths.length < 2) return null;
        final edges = paths.fold(0, (m, p) => m | edgesOf(g, p));
        final free = {
          for (var c = 0; c < g.size; c++)
            if (!used.contains(c)) c,
        };
        final clues = <LoopClue>[
          for (final p in paths) ...[
            LoopClue('ring', p.first),
            LoopClue('ring', p.last),
          ],
        ];
        while (free.isNotEmpty) {
          final area = [free.first];
          free.remove(area.first);
          for (var i = 0; i < area.length; i++) {
            for (final n in g.neighbours(area[i])) {
              if (free.remove(n)) area.add(n);
            }
          }
          clues.add(LoopClue('num', pick(area), n: area.length));
        }
        final inner = [for (final p in paths) ...p.sublist(1, p.length - 1)]
          ..shuffle(rng);
        final b = board(
          clues,
          blocked: {
            for (final c in clues)
              if (c.kind == 'num') c.at,
          },
          shaded: inner.take(2).toSet(),
        );
        if (!rule.solved(b, edges)) return null;
        return unique(b);
      case PathRule.doubleCountry:
        final pool = loops(g);
        final p = pick(pool), q = pick(pool);
        if (p.cells & q.cells != 0 ||
            _bits(p.cells).length + _bits(q.cells).length < g.size * 2 ~/ 3) {
          return null;
        }
        // Области нарезаются вдоль петель: каждая — один непрерывный кусок.
        final owner = List.filled(g.size, -1);
        var count = 0;
        final loopOf = <int>[];
        for (final (which, loop) in [p, q].indexed) {
          final t = LoopTrace.read(g, loop.edges)!;
          final cuts = <int>[];
          var at = rng.nextInt(t.length);
          final end = at + t.length;
          while (at < end) {
            cuts.add(at);
            at += 2 + rng.nextInt(3);
          }
          if (cuts.length < 2 || end - cuts.last < 2) return null;
          for (final (i, from) in cuts.indexed) {
            final to = i + 1 < cuts.length ? cuts[i + 1] : end;
            for (var k = from; k < to; k++) {
              owner[t.order[k % t.length]] = count;
            }
            loopOf.add(which);
            count++;
          }
        }
        for (var guard = 0; owner.contains(-1) && guard < 200; guard++) {
          final c = rng.nextInt(g.size);
          if (owner[c] >= 0) continue;
          final near = [
            for (final n in g.neighbours(c))
              if (owner[n] >= 0) owner[n],
          ];
          if (near.isNotEmpty) owner[c] = pick(near);
        }
        if (owner.contains(-1)) return null;
        final regions = owner.map((i) => String.fromCharCode(65 + i)).join();
        final full = LoopBoard(w: w, h: h, regions: regions);
        final clues = [
          for (final cells in full.regionCells.values)
            LoopClue(
              'cnt',
              cells.first,
              n: cells.where((c) => (p.cells | q.cells) >> c & 1 == 1).length,
            ),
        ];
        final b = LoopBoard(w: w, h: h, regions: regions, clues: clues);
        if (!rule.solved(b, p.edges | q.edges)) return null;
        return _trim(b, keep);
      case PathRule.permaculture:
        final pool = loops(g);
        final p = pick(pool), q = pick(pool);
        if (p.cells & q.cells != 0) return null;
        final edges = p.edges | q.edges;
        final plain = LoopBoard(w: w, h: h);
        if (permacultureSplit(plain, edges) == null) return null;
        final mask = g.masks(edges);
        final clues = <LoopClue>[];
        for (final (full, loop) in [(true, p), (false, q)]) {
          final cells = _bits(loop.cells).toList();
          for (final c in cells) {
            if (rng.nextDouble() < .45) continue;
            for (var n = 2; n <= 10; n++) {
              for (final kind in const ['bal', 'unb']) {
                final clue = LoopClue(kind, c, n: n);
                if (mask[c] != 0 &&
                    circleOk(plain, edges, cells.toSet(), clue, full: full)) {
                  clues.add(clue);
                }
              }
            }
          }
        }
        final b = board(clues);
        // Полной обязана быть первая петля; иначе часть кругов читается иначе.
        if (!rule.solved(b, edges)) return null;
        return _trim(b, keep);
      case PathRule.persistence:
        _budget = 4000000;
        final start = rng.nextInt(g.size);
        List<int>? walk;
        var seen = 0;
        snakes(g, start, (path, edges) {
          if (path.length >= g.size * 4 ~/ 10 && rng.nextInt(++seen) == 0) {
            walk = [...path];
          }
          return seen < 1500;
        });
        final path = walk;
        if (path == null) return null;
        final mask = g.masks(edgesOf(g, path));
        // Пары прямоугольных областей с одинаковым узором внутри.
        final pairs = <(List<int>, List<int>)>[];
        for (final (rw, rh) in const [
          (2, 1),
          (1, 2),
          (2, 2),
          (3, 1),
          (1, 3),
          (3, 2),
          (2, 3),
        ]) {
          final byDraw = <String, List<List<int>>>{};
          for (var y = 0; y + rh <= h; y++) {
            for (var x = 0; x + rw <= w; x++) {
              final cells = [
                for (var j = 0; j < rh; j++)
                  for (var i = 0; i < rw; i++) (y + j) * w + x + i,
              ];
              final draw = cells.map((c) => mask[c]).join(' ');
              if (cells.every((c) => mask[c] == 0)) continue;
              (byDraw[draw] ??= []).add(cells);
            }
          }
          for (final list in byDraw.values) {
            for (var i = 0; i < list.length; i++) {
              for (var j = i + 1; j < list.length; j++) {
                final near = {
                  for (final c in list[i]) ...[c, ...g.neighbours(c)],
                };
                if (!list[j].any(near.contains)) pairs.add((list[i], list[j]));
              }
            }
          }
        }
        pairs.shuffle(rng);
        final ends = [LoopClue('end', path.first), LoopClue('end', path.last)];
        for (final (i, first) in pairs.take(12).indexed) {
          final one = {...first.$1, ...first.$2};
          for (final second in pairs.skip(i + 1).take(8)) {
            final two = {...second.$1, ...second.$2};
            final near = {
              for (final c in one) ...[c, ...g.neighbours(c)],
            };
            if (two.any(near.contains)) continue;
            final made = unique(board([...ends], shaded: {...one, ...two}));
            if (made != null) return made;
          }
        }
        return null;
    }
  }

  LoopBoard? _trim(LoopBoard b, double keep) {
    var s = solutions(b);
    if (s.length != 1) return null;
    final answer = s.single;
    var clues = [...b.clues];
    for (final clue in [...clues]..shuffle(rng)) {
      if (rng.nextDouble() < keep) continue;
      final less = clues.where((c) => c != clue).toList();
      s = solutions(b.copyWith(clues: less));
      if (s.length == 1) clues = less;
    }
    return b.copyWith(clues: clues, solution: answer);
  }
}

void main(List<String> args) {
  final seed = args.length > 1 ? int.parse(args[1]) : 20261230;
  final rules = args.first == 'all'
      ? PathRule.values
      : [
          for (final name in args.first.split(','))
            PathRule.values.byName(name),
        ];
  final out = Directory('tools/world_loops')..createSync(recursive: true);
  for (final rule in rules) {
    final clock = Stopwatch()..start();
    const sizes = [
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
    ];
    final gen = Gen(rule, seed + rule.index);
    final rows = <String>[];
    for (final (level, (w0, h0)) in sizes.indexed) {
      final (w, h) = switch (rule) {
        PathRule.persistence when level < 5 => (5, 5),
        PathRule.doubleCountry ||
        PathRule.permaculture => level < 5 ? (5, 5) : (6, 5),
        PathRule.golemGrad || PathRule.snakePit when level > 7 => (6, 5),
        _ => (w0, h0),
      };
      final keep = max(0.0, .4 - level * .05);
      LoopBoard? best;
      for (
        var tries = 0;
        tries < 200000 && clock.elapsed.inSeconds < 12 * (level + 1);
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
