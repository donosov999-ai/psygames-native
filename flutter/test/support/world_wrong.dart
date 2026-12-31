import 'package:psygames_flutter/games/world_loops/knot.dart';
import 'package:psygames_flutter/games/world_loops/knot_rules.dart';
import 'package:psygames_flutter/games/world_loops/logic.dart';
import 'package:psygames_flutter/games/world_loops/mix.dart';
import 'package:psygames_flutter/games/world_loops/mode.dart';
import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/regions.dart';
import 'package:psygames_flutter/games/world_loops/sudoku_rules.dart';
import 'package:psygames_flutter/games/world_loops/trails.dart';

/// Правдоподобный неверный ответ: доска доведена до конца, а условие нарушено.
/// null — у этой доски короткой правкой такого не получить.
WorldState? worldWrong(WorldMode mode, LoopBoard b) {
  final answer = mode.answer(b);
  bool fits(WorldState s) => mode.isReady(b, s) && !mode.isSolved(b, s);
  return _tries(mode, b, answer).where(fits).firstOrNull;
}

Iterable<WorldState> _tries(
  WorldMode mode,
  LoopBoard b,
  WorldState answer,
) sync* {
  final g = b.grid;
  switch (mode.ink) {
    case WorldInk.line:
      // Обойти одну или две клетки с другой стороны.
      final faces = [
        for (var c = 0; c < g.size; c++)
          if (c % g.w + 1 < g.w && c + g.w < g.size)
            1 << g.rightEdge(c) |
                1 << g.rightEdge(c + g.w) |
                1 << g.downEdge(c) |
                1 << g.downEdge(c + 1),
      ];
      for (final f in faces) {
        yield WorldState(edges: answer.edges ^ f);
      }
      for (final f in faces) {
        for (final z in faces) {
          if (z > f) yield WorldState(edges: answer.edges ^ f ^ z);
        }
      }
      for (final f in faces) {
        yield WorldState(edges: f);
      }
      for (final f in faces) {
        for (final z in faces) {
          if (z > f) yield WorldState(edges: f | z);
        }
      }
    case WorldInk.regions:
      for (var c = 0; c < g.size; c++) {
        for (final n in g.neighbours(c)) {
          yield WorldState(edges: takeCell(g, answer.edges, c, n));
        }
      }
    case WorldInk.knot:
      yield* _knots(mode as KnotRule, b, answer);
    case WorldInk.trail:
      final rule = mode as TrailRule;
      // Кратчайший путь к флажку мимо условий.
      final from = <int, int>{rule.first(b): -1};
      final queue = [rule.first(b)];
      for (var i = 0; i < queue.length; i++) {
        for (final n in rule.near(g, queue[i])) {
          if (b.blocked.contains(n) || from.containsKey(n)) continue;
          from[n] = queue[i];
          queue.add(n);
        }
      }
      final path = <int>[];
      for (var c = rule.last(b); c >= 0; c = from[c]!) {
        path.insert(0, c);
      }
      yield WorldState(cells: path);
      yield WorldState(
        cells: [
          answer.cells.first,
          ...answer.cells.sublist(1).reversed,
          rule.last(b),
        ],
      );
    default:
      final v = answer.cells;
      final fixed = [
        for (final (c, x) in mode.start(b).cells.indexed)
          mode is LogicRule && mode.fixed(b, c) ||
                  mode is MixRule && mode.judge(b).fixed[c] > 0 ||
                  mode is SudokuRule && (c >= g.size || mode.fixed(b, c))
              ? 1
              : x,
      ];
      for (var a = 0; a < v.length; a++) {
        for (var z = a + 1; z < v.length; z++) {
          if (v[a] == v[z] || fixed[a] != 0 || fixed[z] != 0) continue;
          if (b.blocked.contains(a) || b.blocked.contains(z)) continue;
          yield WorldState(
            cells: [...v]
              ..[a] = v[z]
              ..[z] = v[a],
          );
        }
      }
      for (var c = 0; c < v.length; c++) {
        if (b.blocked.contains(c) || fixed[c] != 0) continue;
        for (final n in const [0, 1, 2]) {
          if (n != v[c]) yield answer.withCell(c, n);
        }
      }
      // Полностью чужая правильная форма: одна черта от края до края.
      if (mode.ink == WorldInk.slashes) {
        for (final c in [0, g.w - 1, g.size - g.w, g.size - 1]) {
          if (b.blocked.contains(c)) continue;
          for (final n in const [1, 2]) {
            yield mode.start(b).withCell(c, n);
          }
        }
      }
  }
}

/// Связи ответа, переложенные на соседние клетки.
Iterable<WorldState> _knots(
  KnotRule mode,
  LoopBoard b,
  WorldState answer,
) sync* {
  final g = b.grid, v = answer.cells;
  int to(int c, int way) => knotStep(mode, g, c, way);
  WorldState with_(void Function(List<int> v) edit) {
    final next = [...v];
    edit(next);
    return WorldState(cells: next);
  }

  void flip(List<int> v, int a, int z) {
    final way = knotWay(mode, g, a, z);
    knotLink(mode, g, v, a, way, !knotLinked(mode, g, v, a, way));
  }

  // Пометка переехала на соседнюю клетку.
  for (var c = 0; c < g.size; c++) {
    for (var way = 0; way < 4; way++) {
      final n = to(c, way);
      if (n < 0 || v[c] & 16 == 0 || v[n] & 16 != 0) continue;
      yield with_((v) {
        v[c] ^= 16;
        v[n] ^= 16;
      });
    }
  }
  if (mode.fill == KnotFill.regions) {
    for (var c = 0; c < g.size; c++) {
      for (var way = 0; way < 4; way++) {
        final n = to(c, way);
        if (n < 0) continue;
        if (mode.drag(b, answer, c, n, null) case (final s, _)) yield s;
      }
    }
    return;
  }
  final links = [
    for (var c = 0; c < g.size; c++)
      for (final way in const [0, 1, 4, 5])
        if (to(c, way) >= 0 && knotLinked(mode, g, v, c, way)) (c, to(c, way)),
  ];
  bool near(int a, int z) {
    final way = knotWay(mode, g, a, z);
    return way >= 0 && (way < 4 || mode.slant);
  }

  // Четыре стороны одной клетки между узлами: петля обходит её иначе.
  final faces = [
    for (var c = 0; c < g.size; c++)
      if (c % g.w + 1 < g.w && c + g.w < g.size)
        [
          (c, c + 1),
          (c, c + g.w),
          (c + 1, c + g.w + 1),
          (c + g.w, c + g.w + 1),
        ],
  ];
  for (final f in faces) {
    yield with_((v) {
      for (final (a, z) in f) {
        flip(v, a, z);
      }
    });
  }
  for (final f in faces) {
    for (final x in faces) {
      yield with_((v) {
        for (final (a, z) in [...f, ...x]) {
          flip(v, a, z);
        }
      });
    }
  }
  // Две связи меняются концами.
  for (final (a, z) in links) {
    for (final (c, d) in links) {
      if ({a, z, c, d}.length < 4) continue;
      for (final (p, q, r, s) in [(a, c, z, d), (a, d, z, c)]) {
        if (!near(p, q) || !near(r, s)) continue;
        yield with_((v) {
          flip(v, a, z);
          flip(v, c, d);
          flip(v, p, q);
          flip(v, r, s);
        });
      }
    }
  }
  // Крайняя клетка пути перешла к другому соседу; дверь переехала.
  for (final (a, z) in links) {
    for (final c in [a, z]) {
      for (var way = 0; way < 4; way++) {
        final n = to(c, way);
        if (n < 0 || knotLinked(mode, g, v, c, way)) continue;
        yield with_((v) {
          flip(v, a, z);
          flip(v, c, n);
        });
      }
    }
  }
  // Все рамки сдвинуты на шаг.
  for (final step in const [1, -1]) {
    final next = List.filled(g.size, 0);
    var fits = true;
    for (final (a, z) in links) {
      final c = a + step, n = z + step;
      if (c < 0 ||
          n < 0 ||
          c >= g.size ||
          n >= g.size ||
          c ~/ g.w != a ~/ g.w ||
          n ~/ g.w != z ~/ g.w) {
        fits = false;
        break;
      }
      flip(next, c, n);
    }
    if (fits) yield WorldState(cells: next);
  }
  // Петля другого вида: по краю поля.
  for (var x = 0; x < g.w; x++) {
    for (var y = 0; y < g.h; y++) {
      for (var a = x + 1; a < g.w; a++) {
        for (var d = y + 1; d < g.h; d++) {
          final next = List.filled(g.size, 0);
          for (var i = x; i < a; i++) {
            next[y * g.w + i] |= 1;
            next[d * g.w + i] |= 1;
          }
          for (var j = y; j < d; j++) {
            next[j * g.w + x] |= 2;
            next[j * g.w + a] |= 2;
          }
          for (var c = 0; c < g.size; c++) {
            next[c] |= v[c] & 16;
          }
          yield WorldState(cells: next);
        }
      }
    }
  }
}
