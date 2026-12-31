import 'dart:math' as math;

import 'mode.dart';
import 'model.dart';

/// Один путь от начала до конца по своей сетке: соты, треугольники или клетки
/// с диагональными шагами. Ход — список пройденных клеток в [WorldState.cells].
enum TrailRule implements WorldMode {
  hexPath('WW-132', 'hexa-path', 'HexPath'),
  triangleMaze('WW-285', 'triangle-maze', 'TriangleMaze'),
  nagastra('WW-194', 'nagastra', 'Nagastra');

  const TrailRule(this.ww, this.slug, this._key);
  @override
  final String ww, slug;
  final String _key;
  @override
  String get route => '/games/world-$slug';
  @override
  String get gameId => 'world_${slug.replaceAll('-', '_')}';
  @override
  String get titleKey => 'worldTrail$_key';
  @override
  String get ruleKey => 'worldTrail${_key}Rules';
  @override
  String get cueKey => 'worldTrailCue';
  @override
  WorldInk get ink => WorldInk.trail;
  @override
  bool get dots => false;

  /// Порядок знаков на пути «Гексапути»: повторяется по кругу.
  static const signs = 'ABAC';

  int first(LoopBoard b) => b.clues.firstWhere((c) => c.kind == 'start').at;
  int last(LoopBoard b) => b.clues.firstWhere((c) => c.kind == 'finish').at;

  @override
  WorldState start(LoopBoard b) => WorldState(cells: [first(b)]);
  @override
  WorldState answer(LoopBoard b) =>
      WorldState(cells: b.words.first.split('.').map(int.parse).toList());

  // ---- Сетка ----
  bool _inside(LoopGrid g, int x, int y) =>
      x >= 0 && y >= 0 && x < g.w && y < g.h;

  List<int> near(LoopGrid g, int cell) {
    final x = cell % g.w, y = cell ~/ g.w;
    final steps = switch (this) {
      hexPath => [
        (1, 0),
        (-1, 0),
        for (final dy in const [-1, 1]) ...[
          (y.isOdd ? 0 : -1, dy),
          (y.isOdd ? 1 : 0, dy),
        ],
      ],
      triangleMaze => [(1, 0), (-1, 0), (0, pointsUp(g, cell) ? 1 : -1)],
      nagastra => [
        for (var dy = -1; dy <= 1; dy++)
          for (var dx = -1; dx <= 1; dx++)
            if (dx != 0 || dy != 0) (dx, dy),
      ],
    };
    return [
      for (final (dx, dy) in steps)
        if (_inside(g, x + dx, y + dy)) (y + dy) * g.w + x + dx,
    ];
  }

  bool pointsUp(LoopGrid g, int cell) => (cell % g.w + cell ~/ g.w).isEven;

  static final _row = math.sqrt(3) / 2;

  /// Размер поля в долях ширины клетки.
  (double, double) extent(LoopGrid g) => switch (this) {
    hexPath => (g.w + (g.h > 1 ? .5 : 0), (g.h - 1) * _row + 2 / math.sqrt(3)),
    triangleMaze => ((g.w + 1) / 2, g.h * _row),
    nagastra => (g.w.toDouble(), g.h.toDouble()),
  };

  (double, double) centre(LoopGrid g, int cell) {
    final x = cell % g.w, y = cell ~/ g.w;
    return switch (this) {
      hexPath => (x + .5 + (y.isOdd ? .5 : 0), y * _row + 1 / math.sqrt(3)),
      triangleMaze => (
        (x + 1) / 2,
        (y + (pointsUp(g, cell) ? 2 / 3 : 1 / 3)) * _row,
      ),
      nagastra => (x + .5, y + .5),
    };
  }

  List<(double, double)> outline(LoopGrid g, int cell) {
    final (x, y) = centre(g, cell);
    final r = 1 / math.sqrt(3);
    return switch (this) {
      hexPath => [
        for (var k = 0; k < 6; k++)
          (
            x + r * math.sin(k * math.pi / 3),
            y - r * math.cos(k * math.pi / 3),
          ),
      ],
      triangleMaze => () {
        final up = pointsUp(g, cell) ? 1 : -1;
        return [
          (x, y - up * r),
          (x + .5, y + up * r / 2),
          (x - .5, y + up * r / 2),
        ];
      }(),
      nagastra => [
        (x - .5, y - .5),
        (x + .5, y - .5),
        (x + .5, y + .5),
        (x - .5, y + .5),
      ],
    };
  }

  // ---- Правила ----
  /// Можно ли продолжить путь клеткой [next]; условия, видные сразу.
  bool fits(LoopBoard b, List<int> path, int next) {
    final g = b.grid;
    if (path.contains(next) ||
        b.blocked.contains(next) ||
        !near(g, path.last).contains(next)) {
      return false;
    }
    if (this == nagastra && path.length > 1) {
      // Острый угол: разворот больше чем на прямой.
      final (ax, ay) = _vector(g, path[path.length - 2], path.last);
      final (bx, by) = _vector(g, path.last, next);
      if (ax * bx + ay * by < 0) return false;
    }
    return true;
  }

  (int, int) _vector(LoopGrid g, int a, int z) =>
      (z % g.w - a % g.w, z ~/ g.w - a ~/ g.w);

  /// Клетки, где путь касается сам себя.
  Set<int> touching(LoopBoard b, List<int> path) {
    if (this == triangleMaze) return const {};
    final g = b.grid;
    final bad = <int>{};
    for (var i = 0; i < path.length; i++) {
      final around = near(g, path[i]);
      for (var j = i + 2; j < path.length; j++) {
        if (!around.contains(path[j])) continue;
        // У «Нагастры» прямой поворот неизбежно касается углом через клетку.
        if (this == nagastra && j == i + 2) {
          final (dx, dy) = _vector(g, path[i], path[j]);
          final (sx, sy) = _vector(g, path[i], path[i + 1]);
          final (tx, ty) = _vector(g, path[i + 1], path[j]);
          final square = sx * tx + sy * ty == 0 && sx * sy == 0 && tx * ty == 0;
          if (square && dx.abs() == 1 && dy.abs() == 1) continue;
        }
        bad.addAll([path[i], path[j]]);
      }
    }
    return bad;
  }

  /// Шаги «Нагастры», сделанные без нужного оружия.
  Set<int> disarmed(LoopBoard b, List<int> path) {
    final g = b.grid;
    final weapon = {
      for (final c in b.clues)
        if (c.kind == 'mine' || c.kind == 'star') c.at: c.kind,
    };
    final bad = <int>{};
    String? held;
    for (var i = 0; i < path.length; i++) {
      if (i > 0) {
        final (dx, dy) = _vector(g, path[i - 1], path[i]);
        final need = dx != 0 && dy != 0
            ? 'star'
            : b.regions[path[i - 1]] != b.regions[path[i]]
            ? 'mine'
            : null;
        if (need != null) {
          if (held != need) bad.addAll([path[i - 1], path[i]]);
          held = null;
        }
      }
      if (weapon[path[i]] case final next?) {
        if (held != null) bad.add(path[i]);
        held = next;
      }
    }
    return bad;
  }

  @override
  bool isReady(LoopBoard b, WorldState s) => s.cells.last == last(b);
  @override
  bool isSolved(LoopBoard b, WorldState s) =>
      isReady(b, s) && brokenCells(b, s).isEmpty && brokenClues(b, s).isEmpty;

  @override
  List<int> brokenClues(LoopBoard b, WorldState s) {
    final path = s.cells;
    final signsAt = {
      for (final c in b.clues)
        if (c.kind == 'let') c.at: c.text,
    };
    final met = [
      for (final c in path)
        if (signsAt[c] != null) c,
    ];
    return [
      for (final (i, c) in b.clues.indexed)
        if (switch (c.kind) {
          'let' =>
            !met.contains(c.at) ||
                signs[met.indexOf(c.at) % signs.length] != c.text,
          'num' => near(b.grid, c.at).where(path.contains).length != c.n,
          _ => false,
        })
          i,
    ];
  }

  @override
  Set<int> brokenCells(LoopBoard b, WorldState s) => {
    ...touching(b, s.cells),
    if (this == nagastra) ...disarmed(b, s.cells),
  };

  // ---- Ходы ----
  @override
  (WorldState, bool)? drag(
    LoopBoard b,
    WorldState s,
    int from,
    int to,
    bool? draw,
  ) {
    final next = _go(b, s, to);
    return next == null ? null : (next, true);
  }

  @override
  (WorldState, int?)? tap(LoopBoard b, WorldState s, int cell, int? picked) =>
      (_go(b, s, cell) ?? s, null);

  /// Соседняя клетка продолжает путь, уже пройденная — возвращает к себе.
  WorldState? _go(LoopBoard b, WorldState s, int cell) {
    final at = s.cells.indexOf(cell);
    if (at >= 0) return WorldState(cells: s.cells.sublist(0, at + 1));
    return fits(b, s.cells, cell)
        ? WorldState(cells: [...s.cells, cell])
        : null;
  }

  @override
  List<WorldState Function(WorldState)> steps(LoopBoard b) => [
    for (final c in answer(b).cells.skip(1))
      (s) => WorldState(cells: [...s.cells, c]),
  ];

  @override
  WorldState hint(LoopBoard b, WorldState s) {
    final want = answer(b).cells;
    var same = 0;
    while (same < s.cells.length &&
        same < want.length &&
        s.cells[same] == want[same]) {
      same++;
    }
    return WorldState(cells: want.sublist(0, math.min(want.length, same + 1)));
  }
}
