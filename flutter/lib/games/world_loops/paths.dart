import 'mode.dart';
import 'model.dart';
import 'rules.dart' show regionsOnce;

/// Дорожки: ход тот же — участки между соседними клетками, — но линий много и
/// они не обязаны замыкаться. Номер WW — строка ведомости.
enum PathRule with LineMode implements WorldMode {
  mintonette('WW-016', 'mintonette', 'Mintonette'),
  hungarianLink('WW-137', 'hungarian-numberlink', 'HungarianLink'),
  urumiSpirals('WW-030', 'urumi-spirals', 'UrumiSpirals'),
  curveData('WW-004', 'curve-data', 'CurveData'),
  snakePit('WW-262', 'snake-pit', 'SnakePit'),
  ringring('WW-236', 'ringring', 'Ringring'),
  persistence('WW-028', 'persistence', 'Persistence'),
  golemGrad('WW-127', 'golem-grad', 'GolemGrad'),
  doubleCountry('WW-090', 'double-country-road', 'DoubleCountry'),
  permaculture('WW-215', 'permaculture', 'Permaculture');

  const PathRule(this.ww, this.slug, this._key);
  @override
  final String ww, slug;
  final String _key;
  @override
  String get route => '/games/world-$slug';
  @override
  String get gameId => 'world_${slug.replaceAll('-', '_')}';
  @override
  String get titleKey => 'worldPath$_key';
  @override
  String get ruleKey => 'worldPath${_key}Rules';

  /// Поле покрыто целиком (у змеи — соединены оба конца): пора проверять.
  @override
  bool ready(LoopBoard b, int edges) {
    final mask = b.grid.masks(edges);
    if (this == golemGrad) {
      final ends = {
        for (final c in b.clues)
          if (c.kind == 'ring') c.at,
      };
      return edges != 0 &&
          [for (var c = 0; c < b.grid.size; c++) c].every(
            (c) => ends.contains(c)
                ? sidesIn(mask[c]) == 1
                : const {0, 2}.contains(sidesIn(mask[c])),
          );
    }
    if (this == doubleCountry || this == permaculture) {
      return edges != 0 &&
          mask.every((m) => m == 0 || sidesIn(m) == 2) &&
          lineFigures(b.grid, edges).length == 2;
    }
    if (this == persistence) {
      return b.clues
              .where((c) => c.kind == 'end')
              .every((c) => sidesIn(mask[c.at]) == 1) &&
          mask.where((m) => sidesIn(m) == 1).length == 2;
    }
    for (var c = 0; c < b.grid.size; c++) {
      if (!b.blocked.contains(c) && mask[c] == 0) return false;
    }
    if (this == ringring) {
      return mask.every((m) => sidesIn(m).isEven);
    }
    if (this == curveData) {
      return lineFigures(b.grid, edges).length <= b.clues.length;
    }
    if (this == mintonette || this == hungarianLink) {
      final ends = {for (final c in b.clues) c.at};
      for (var c = 0; c < b.grid.size; c++) {
        if (sidesIn(mask[c]) != (ends.contains(c) ? 1 : 2)) return false;
      }
      return true;
    }
    if (!mask.every((m) => sidesIn(m) <= 2)) return false;
    final paths = linePaths(b.grid, edges);
    if (paths == null) return true;
    // Куски, которым ещё есть куда соединяться, — не ошибка, а начало.
    if (this == urumiSpirals) return paths.length <= b.clues.length;
    if (this == snakePit) {
      return b.clues.every(
        (c) =>
            c.kind != 'size' ||
            paths.any((p) => p.contains(c.at) && p.length >= c.n),
      );
    }
    return true;
  }

  @override
  bool solved(LoopBoard b, int edges) =>
      ready(b, edges) && _structure(b, edges) && broken(b, edges).isEmpty;

  bool _structure(LoopBoard b, int edges) {
    final g = b.grid;
    switch (this) {
      case mintonette || hungarianLink || urumiSpirals || snakePit:
        final paths = linePaths(g, edges);
        if (paths == null) return false;
        if (this == urumiSpirals) return paths.length == b.clues.length;
        if (this == snakePit) return _snakesApart(g, paths);
        return true;
      case curveData:
        return lineFigures(g, edges).length == b.clues.length;
      case ringring:
        return crossedRings(g, edges).every((ring) {
          var turns = 0;
          for (var i = 0; i < ring.length; i++) {
            if (ring[i] != ring[(i + 1) % ring.length]) turns++;
          }
          return turns == 4;
        });
      case golemGrad:
        final paths = linePaths(g, edges);
        if (paths == null) return false;
        final used = [for (final p in paths) ...p];
        if (!_joined(g, used)) return false;
        final all = used.toSet();
        if (!all.containsAll(b.shaded)) return false;
        return !_square(g, all);
      case doubleCountry:
        final loops = lineFigures(g, edges);
        return doubleCountryOk(b, loops.first, loops.last, edges);
      case permaculture:
        return permacultureSplit(b, edges) != null;
      case persistence:
        final paths = linePaths(g, edges);
        if (paths == null || paths.length != 1) return false;
        if (!_neverTouches(g, paths.single)) return false;
        final mask = g.masks(edges);
        final pattern = <String, String>{};
        for (final patch in b.patches) {
          if (!patch.any((c) => mask[c] != 0)) return false;
          final left = patch
              .map((c) => c % g.w)
              .reduce((a, z) => a < z ? a : z);
          final top = patch
              .map((c) => c ~/ g.w)
              .reduce((a, z) => a < z ? a : z);
          final shape = [
            for (final c in patch) '${c % g.w - left}.${c ~/ g.w - top}',
          ].join(' ');
          final drawn = patch.map((c) => mask[c]).join(' ');
          if ((pattern[shape] ??= drawn) != drawn) return false;
        }
        return true;
    }
  }

  /// Подсказки, которым рисунок противоречит.
  @override
  List<int> broken(LoopBoard b, int edges) {
    final g = b.grid;
    final paths = linePaths(g, edges) ?? const <List<int>>[];
    List<int>? through(int cell) =>
        paths.where((p) => p.contains(cell)).firstOrNull;
    final figures = this == curveData
        ? lineFigures(g, edges)
        : const <Set<int>>[];
    bool holds(LoopClue c) {
      switch (this) {
        case mintonette:
          final p = through(c.at);
          return p != null &&
              p.length > 1 &&
              (c.n < 0 || pathTurns(g, p) == c.n);
        case hungarianLink:
          final p = through(c.at);
          if (p == null || p.length < 2) return false;
          final turns = pathTurns(g, p), straight = p.length - 2 - turns;
          final other = p.first == c.at ? p.last : p.first;
          final n = b.clues.where((x) => x.at == other).firstOrNull?.n;
          return c.n == turns && n == straight || c.n == straight && n == turns;
        case urumiSpirals:
          final p = through(c.at);
          if (p == null || p.length < 2) return false;
          final walk = p.first == c.at ? p : p.reversed.toList();
          if (walk.first != c.at) return false;
          if (b.clues.any((x) => x.at != c.at && p.contains(x.at))) {
            return false;
          }
          return spiralOk(g, walk) && (c.n < 0 || walk.length - 1 == c.n);
        case curveData:
          final own = figures.where((f) => f.contains(c.at)).firstOrNull;
          if (own == null) return false;
          if (b.clues.where((x) => own.contains(x.at)).length != 1) {
            return false;
          }
          return figureShape(g, edges, own) == c.text;
        case snakePit:
          final p = through(c.at);
          if (p == null) return false;
          final end = p.first == c.at || p.last == c.at;
          return switch (c.kind) {
            'end' => end,
            'body' => !end,
            _ => p.length == c.n,
          };
        case golemGrad:
          if (c.kind != 'num') return true;
          final mask = g.masks(edges);
          if (mask[c.at] != 0) return false;
          final area = _areaOf(g, c.at, (x) => mask[x] == 0);
          return area.length == c.n &&
              b.clues
                      .where((x) => x.kind == 'num' && area.contains(x.at))
                      .length ==
                  1;
        case doubleCountry:
          final mask = g.masks(edges);
          return b.regionCells[b.regions[c.at]]!
                  .where((x) => mask[x] != 0)
                  .length ==
              c.n;
        case permaculture:
          final loop = lineFigures(
            g,
            edges,
          ).where((f) => f.contains(c.at)).firstOrNull;
          return loop != null &&
              (circleOk(b, edges, loop, c, full: true) ||
                  circleOk(b, edges, loop, c, full: false));
        case ringring || persistence:
          return true;
      }
    }

    return [
      for (var i = 0; i < b.clues.length; i++)
        if (!holds(b.clues[i])) i,
    ];
  }
}

Set<int> _areaOf(LoopGrid g, int start, bool Function(int) inside) {
  final area = {start};
  final queue = [start];
  while (queue.isNotEmpty) {
    for (final n in g.neighbours(queue.removeLast())) {
      if (inside(n) && area.add(n)) queue.add(n);
    }
  }
  return area;
}

bool _joined(LoopGrid g, Iterable<int> cells) {
  final set = cells.toSet();
  return set.isNotEmpty &&
      _areaOf(g, set.first, set.contains).length == set.length;
}

bool _square(LoopGrid g, Set<int> cells) => cells.any(
  (c) =>
      c % g.w + 1 < g.w &&
      cells.contains(c + 1) &&
      cells.contains(c + g.w) &&
      cells.contains(c + g.w + 1),
);

/// Два «Просёлка» на одном поле: каждую область проходит ровно одна из петель,
/// области делятся на две связные половины, и обе выходят к краю.
bool doubleCountryOk(LoopBoard b, Set<int> one, Set<int> two, int edges) {
  final g = b.grid;
  final part = <String, int>{};
  for (final (name, cells) in b.regionCells.entries.map(
    (e) => (e.key, e.value),
  )) {
    final first = cells.any(one.contains), second = cells.any(two.contains);
    if (first == second) return false;
    part[name] = first ? 0 : 1;
  }
  if (!regionsOnce(b, edges)) return false;
  for (var c = 0; c < g.size; c++) {
    if (one.contains(c) || two.contains(c)) continue;
    for (final side in const [loopRight, loopDown]) {
      final n = g.step(c, side);
      if (n < 0 || one.contains(n) || two.contains(n)) continue;
      final here = b.regions[c], there = b.regions[n];
      if (here != there && part[here] == part[there]) return false;
    }
  }
  for (final half in const [0, 1]) {
    final cells = [
      for (var c = 0; c < g.size; c++)
        if (part[b.regions[c]] == half) c,
    ];
    if (!_joined(g, cells)) return false;
    if (!cells.any((c) => g.neighbours(c).length < 4)) return false;
  }
  return true;
}

/// Длины прямых участков по обе стороны круга и поворот на нём.
bool circleOk(
  LoopBoard b,
  int edges,
  Set<int> loop,
  LoopClue c, {
  required bool full,
}) {
  final g = b.grid;
  final mask = g.masks(edges);
  int run(int side) {
    var n = 0, at = c.at;
    do {
      at = g.step(at, side);
      n++;
    } while (mask[at] & side != 0);
    return n;
  }

  final sides = [
    for (final s in const [loopUp, loopRight, loopDown, loopLeft])
      if (mask[c.at] & s != 0) run(s),
  ];
  if (c.n >= 0 && sides[0] + sides[1] != c.n) return false;
  final white = c.kind == 'bal';
  return full
      ? isStraight(mask[c.at]) == white
      : (sides[0] == sides[1]) == white;
}

/// Какая из петель проходит свою часть целиком: её клетки и есть эта часть.
Set<int>? permacultureSplit(LoopBoard b, int edges) {
  final loops = lineFigures(b.grid, edges);
  if (loops.length != 2) return null;
  for (final (full, other) in [(loops[0], loops[1]), (loops[1], loops[0])]) {
    final rest = [
      for (var c = 0; c < b.grid.size; c++)
        if (!full.contains(c)) c,
    ];
    if (!_joined(b.grid, rest)) continue;
    final fits = b.clues.every(
      (c) => full.contains(c.at)
          ? circleOk(b, edges, full, c, full: true)
          : other.contains(c.at) && circleOk(b, edges, other, c, full: false),
    );
    if (fits) return full;
  }
  return null;
}

/// Разбирает рисунок на дорожки от конца до конца; кольца и развилки — null.
List<List<int>>? linePaths(LoopGrid g, int edges) {
  final mask = g.masks(edges);
  if (mask.any((m) => sidesIn(m) > 2)) return null;
  final seen = <int>{};
  final paths = <List<int>>[];
  for (var c = 0; c < g.size; c++) {
    if (sidesIn(mask[c]) != 1 || seen.contains(c)) continue;
    final path = [c];
    var side = mask[c];
    while (true) {
      final next = g.step(path.last, side);
      path.add(next);
      final rest = mask[next] ^ loopOpposite(side);
      if (rest == 0) break;
      side = rest;
    }
    seen.addAll(path);
    paths.add(path);
  }
  for (var c = 0; c < g.size; c++) {
    if (mask[c] != 0 && !seen.contains(c)) return null;
  }
  return paths;
}

int pathTurns(LoopGrid g, List<int> path) {
  var turns = 0;
  for (var i = 1; i + 1 < path.length; i++) {
    if (path[i] - path[i - 1] != path[i + 1] - path[i]) turns++;
  }
  return turns;
}

/// От круга только прямо или направо; участки не удлиняются.
bool spiralOk(LoopGrid g, List<int> walk) {
  int right(int d) => d == 1
      ? g.w
      : d == g.w
      ? -1
      : d == -1
      ? -g.w
      : 1;
  var last = 1 << 20, run = 0;
  var way = walk[1] - walk[0];
  for (var i = 1; i < walk.length; i++) {
    final d = walk[i] - walk[i - 1];
    if (d == way) {
      run++;
      if (run > last) return false;
    } else {
      if (d != right(way)) return false;
      last = run;
      run = 1;
      way = d;
      if (run > last) return false;
    }
  }
  return true;
}

bool _neverTouches(LoopGrid g, List<int> path) {
  for (var i = 0; i < path.length; i++) {
    for (var j = i + 2; j < path.length; j++) {
      final dx = (path[i] % g.w - path[j] % g.w).abs();
      final dy = (path[i] ~/ g.w - path[j] ~/ g.w).abs();
      if (dx > 1 || dy > 1) continue;
      // Через одну клетку на повороте касание углом неизбежно.
      if (j == i + 2 && dx + dy == 2) continue;
      return false;
    }
  }
  return true;
}

bool _snakesApart(LoopGrid g, List<List<int>> paths) {
  final size = List.filled(g.size, 0), owner = List.filled(g.size, -1);
  for (final (i, p) in paths.indexed) {
    if (!_neverTouches(g, p)) return false;
    for (final c in p) {
      size[c] = p.length;
      owner[c] = i;
    }
  }
  for (var c = 0; c < g.size; c++) {
    for (final side in const [loopRight, loopDown]) {
      final n = g.step(c, side);
      if (n >= 0 && owner[n] != owner[c] && size[n] == size[c]) return false;
    }
  }
  return true;
}

/// Связные фигуры рисунка.
List<Set<int>> lineFigures(LoopGrid g, int edges) {
  final mask = g.masks(edges);
  final seen = <int>{};
  final found = <Set<int>>[];
  for (var c = 0; c < g.size; c++) {
    if (mask[c] == 0 || seen.contains(c)) continue;
    final figure = [c];
    seen.add(c);
    for (var i = 0; i < figure.length; i++) {
      for (final side in const [loopUp, loopRight, loopDown, loopLeft]) {
        if (mask[figure[i]] & side == 0) continue;
        final next = g.step(figure[i], side);
        if (seen.add(next)) figure.add(next);
      }
    }
    found.add(figure.toSet());
  }
  return found;
}

/// Схема фигуры без длин участков: узлы (концы, повороты, развилки) и стороны,
/// по которым они соединены. Поворот и отражение дают другую схему.
String figureShape(LoopGrid g, int edges, Set<int> figure) {
  final mask = g.masks(edges);
  final knots = [
    for (final c in figure)
      if (sidesIn(mask[c]) != 2 || !isStraight(mask[c])) c,
  ];
  if (knots.isEmpty) return 'o';
  String from(int start) {
    final number = {start: 0};
    final queue = [start];
    final out = StringBuffer();
    for (var i = 0; i < queue.length; i++) {
      out.write(mask[queue[i]].toRadixString(16));
      for (final side in const [loopUp, loopRight, loopDown, loopLeft]) {
        if (mask[queue[i]] & side == 0) continue;
        var at = g.step(queue[i], side);
        while (isStraight(mask[at])) {
          at = g.step(at, side);
        }
        if (!number.containsKey(at)) {
          number[at] = queue.length;
          queue.add(at);
        }
        out.write(String.fromCharCode(103 + number[at]!));
      }
    }
    return out.toString();
  }

  return knots.map(from).reduce((a, b) => a.compareTo(b) < 0 ? a : b);
}

/// Рисунок схемы на мелкой сетке. Длины в схеме не заданы, поэтому узлы
/// ставятся по порядку сторон: ряды и столбцы упорядочены и не слипаются.
List<((int, int), (int, int))> shapeSketch(String shape) {
  final links = <(int, int, int)>[];
  for (var i = 0, knot = 0; i < shape.length; knot++) {
    final m = int.parse(shape[i++], radix: 16);
    for (final side in const [loopUp, loopRight, loopDown, loopLeft]) {
      if (m & side == 0) continue;
      final to = shape.codeUnitAt(i++) - 103;
      if (side == loopRight || side == loopDown) links.add((knot, side, to));
    }
  }
  final count = links.fold(
    0,
    (n, l) => [n, l.$1 + 1, l.$3 + 1].reduce((a, b) => a > b ? a : b),
  );
  // Небольшой перебор растяжений, пока линии не перестанут пересекаться.
  List<((int, int), (int, int))>? draw(List<int> length) {
    final at = <int, (int, int)>{0: (0, 0)};
    for (var turn = 0; turn < count; turn++) {
      for (final (i, (a, side, b)) in links.indexed) {
        final n = length[i];
        final (dx, dy) = side == loopRight ? (n, 0) : (0, n);
        if (at[a] case (final x, final y)) at[b] ??= (x + dx, y + dy);
        if (at[b] case (final x, final y)) at[a] ??= (x - dx, y - dy);
      }
    }
    final left = at.values.map((p) => p.$1).reduce((a, b) => a < b ? a : b);
    final top = at.values.map((p) => p.$2).reduce((a, b) => a < b ? a : b);
    final used = <(int, int)>{};
    for (final (x, y) in at.values) {
      if (!used.add((x - left, y - top))) return null;
    }
    final lines = <((int, int), (int, int))>[];
    for (final (a, _, b) in links) {
      final from = (at[a]!.$1 - left, at[a]!.$2 - top);
      final to = (at[b]!.$1 - left, at[b]!.$2 - top);
      if (from.$1 != to.$1 && from.$2 != to.$2) return null;
      for (var x = from.$1; x <= to.$1; x++) {
        for (var y = from.$2; y <= to.$2; y++) {
          if ((x, y) != from && (x, y) != to && !used.add((x, y))) return null;
        }
      }
      lines.add((from, to));
    }
    return lines;
  }

  final length = List.filled(links.length, 1);
  for (var tries = 0; tries < 6561; tries++) {
    if (draw(length) case final lines?) return lines;
    for (var i = 0; i < length.length; i++) {
      if (++length[i] <= 3) break;
      length[i] = 1;
    }
  }
  return const [];
}

/// Кольца со сквозными перекрёстками: каждое записано сторонами обхода.
List<List<int>> crossedRings(LoopGrid g, int edges) {
  final mask = g.masks(edges);
  var left = edges;
  final rings = <List<int>>[];
  while (left != 0) {
    final edge = (left & -left).bitLength - 1;
    final (a, b) = g.ends(edge);
    var at = a, side = b - a == 1 ? loopRight : loopDown;
    final ring = <int>[];
    do {
      ring.add(side);
      final next = g.step(at, side);
      left &= ~(1 << g.between(at, next));
      at = next;
      if (mask[at] != 15) {
        final rest = mask[at] ^ loopOpposite(side);
        if (rest == 0) return const [[]];
        side = rest;
      }
    } while (left >> g.between(at, g.step(at, side)) & 1 == 1);
    rings.add(ring);
  }
  return rings;
}
