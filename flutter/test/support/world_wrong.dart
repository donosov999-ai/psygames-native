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
