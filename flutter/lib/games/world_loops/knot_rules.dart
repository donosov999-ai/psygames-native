import 'dart:typed_data';

import 'knot.dart';
import 'model.dart';
import 'regions.dart' show epicentres, freeShape, fixedShape, pentominoNames;

/// Восемь сторон: вправо, вниз, влево, вверх и четыре наискосок.
const knotWays = [
  (1, 0), (0, 1), (-1, 0), (0, -1), //
  (1, 1), (-1, 1), (-1, -1), (1, -1), //
];
int knotWayOf(String way) => 'rdlu'.indexOf(way);

int knotStep(KnotRule rule, LoopGrid g, int c, int way) {
  final (dx, dy) = knotWays[way];
  var x = c % g.w + dx;
  final y = c ~/ g.w + dy;
  if (rule.ring) x = (x + g.w) % g.w;
  return x < 0 || y < 0 || x >= g.w || y >= g.h ? -1 : y * g.w + x;
}

/// Сторона, в которой от клетки [a] лежит соседняя [b]; -1 — не соседи.
int knotWay(KnotRule rule, LoopGrid g, int a, int b) {
  for (var way = 0; way < 8; way++) {
    if (knotStep(rule, g, a, way) == b) return way;
  }
  return -1;
}

/// Четверть поля, в которой лежит клетка.
int knotQuarter(LoopGrid g, int c) =>
    (c % g.w < g.w ~/ 2 ? 0 : 1) + (c ~/ g.w < g.h ~/ 2 ? 0 : 2);

/// Клетка, которая хранит связь, и её бит.
(int, int) _slot(KnotRule rule, LoopGrid g, int c, int way) => switch (way) {
  0 => (c, 1),
  1 => (c, 2),
  4 => (c, 4),
  5 => (c, 8),
  _ => (
    knotStep(rule, g, c, way),
    switch (way) {
      2 => 1,
      3 => 2,
      6 => 4,
      _ => 8,
    },
  ),
};

bool knotLinked(KnotRule rule, LoopGrid g, List<int> v, int c, int way) {
  final (at, bit) = _slot(rule, g, c, way);
  return at >= 0 && v[at] & bit != 0;
}

void knotLink(KnotRule rule, LoopGrid g, List<int> v, int c, int way, bool on) {
  final (at, bit) = _slot(rule, g, c, way);
  if (at >= 0) v[at] = on ? v[at] | bit : v[at] & ~bit;
}

/// Клетка выходит из своей области; пометка остаётся.
void knotFree(KnotRule rule, LoopGrid g, List<int> v, int c) {
  for (var way = 0; way < 4; way++) {
    knotLink(rule, g, v, c, way, false);
  }
}

/// Палец перетягивает клетку [to] в область клетки [from].
void knotTake(KnotRule rule, LoopBoard b, List<int> v, int from, int to) {
  final region = KnotCase(rule, b, v).regionOf(from);
  if (region.contains(to)) return;
  knotFree(rule, b.grid, v, to);
  for (var way = 0; way < 4; way++) {
    if (region.contains(knotStep(rule, b.grid, to, way))) {
      knotLink(rule, b.grid, v, to, way, true);
    }
  }
}

/// Разобранный ход: стороны каждой клетки, области, петли и сами правила.
final class KnotCase {
  KnotCase(this.rule, this.b, this.v);
  final KnotRule rule;
  final LoopBoard b;
  final List<int> v;
  LoopGrid get g => b.grid;

  int step(int c, int way) => knotStep(rule, g, c, way);
  bool inside(int c) => !b.blocked.contains(c);

  /// Биты сторон, в которые клетка связана.
  late final Uint8List mask = () {
    final out = Uint8List(g.size);
    for (var c = 0; c < g.size; c++) {
      if (v[c] & 15 == 0) continue;
      for (final (i, way) in const [0, 1, 4, 5].indexed) {
        if (v[c] >> i & 1 == 0 || i > 1 && !rule.slant) continue;
        final n = step(c, way);
        if (n < 0) continue;
        out[c] |= 1 << way;
        out[n] |= 1 << const [2, 3, 0, 1, 6, 7, 4, 5][way];
      }
    }
    return out;
  }();

  int degree(int c) {
    var n = 0;
    for (var m = mask[c]; m != 0; m &= m - 1) {
      n++;
    }
    return n;
  }

  bool visits(int c) => mask[c] != 0;
  bool star(int c) => v[c] >> 4 & 1 == 1;
  late final markCount = v.where((x) => x & 16 != 0).length;
  late final linkCount = v.fold(
    0,
    (n, x) => n + (x & 1) + (x >> 1 & 1) + (x >> 2 & 1) + (x >> 3 & 1),
  );

  /// Клетки, соединённые связями; клетки вне поля не входят никуда.
  late final List<List<int>> regions = () {
    final seen = List.filled(g.size, false);
    final out = <List<int>>[];
    for (var c = 0; c < g.size; c++) {
      if (seen[c] || !inside(c)) continue;
      seen[c] = true;
      final r = [c];
      for (var i = 0; i < r.length; i++) {
        for (var way = 0; way < 8; way++) {
          if (mask[r[i]] >> way & 1 == 0) continue;
          final n = step(r[i], way);
          if (seen[n]) continue;
          seen[n] = true;
          r.add(n);
        }
      }
      out.add(r..sort());
    }
    return out;
  }();

  late final List<int> owner = () {
    final out = List.filled(g.size, -1);
    for (final (i, r) in regions.indexed) {
      for (final c in r) {
        out[c] = i;
      }
    }
    return out;
  }();
  List<int> regionOf(int c) => regions[owner[c]];

  Iterable<int> near(int c, [int ways = 4]) sync* {
    for (var way = 0; way < ways; way++) {
      final n = step(c, way);
      if (n >= 0 && inside(n)) yield n;
    }
  }

  Iterable<int> ray(int c, int way) sync* {
    var n = step(c, way);
    for (var i = 0; n >= 0 && n != c && i < g.size; i++) {
      yield n;
      n = step(n, way);
    }
  }

  bool together(Iterable<int> cells) {
    final left = cells.toSet();
    if (left.isEmpty) return true;
    final queue = [left.first];
    left.remove(queue.first);
    while (queue.isNotEmpty) {
      for (final n in near(queue.removeLast())) {
        if (left.remove(n)) queue.add(n);
      }
    }
    return left.isEmpty;
  }

  bool atRim(Iterable<int> cells) => cells.any((c) {
    final x = c % g.w, y = c ~/ g.w;
    return x == 0 || y == 0 || x == g.w - 1 || y == g.h - 1;
  });

  // ---- Петля ----
  /// У каждой клетки две связи или ни одной.
  bool get closed {
    if (rule == KnotRule.quadLoop) return linkCount > 0 && _paired;
    return linkCount > 0 && _paired && loops.length == 1;
  }

  late final _paired = [for (var c = 0; c < g.size; c++) c]
      .every((c) => mask[c] == 0 || degree(c) == 2);

  /// Обход каждой петли; верен, только когда у клеток по две связи.
  late final List<List<int>> loops = () {
    final seen = <int>{};
    final out = <List<int>>[];
    for (var c = 0; c < g.size; c++) {
      if (mask[c] == 0 || seen.contains(c)) continue;
      final order = <int>[];
      var at = c, came = -1;
      do {
        order.add(at);
        seen.add(at);
        final way = [
          for (var w = 0; w < 8; w++)
            if (mask[at] >> w & 1 == 1 && w != came) w,
        ].first;
        at = step(at, way);
        came = const [2, 3, 0, 1, 6, 7, 4, 5][way];
      } while (at != c && order.length <= g.size);
      out.add(order);
    }
    return out;
  }();

  bool turn(int c) => mask[c] != 5 && mask[c] != 10;

  /// Все связи — ровно по точкам, а в перекрёстке линии идут прямо.
  bool get evenly => mask.every((m) => m == 0 || m == 15 || _two(m));
  static bool _two(int m) =>
      (m & m - 1) != 0 && (m & m - 1 & (m & m - 1) - 1) == 0;

  /// Пути доведены: можно проверять.
  bool get laid {
    switch (rule) {
      case KnotRule.fourWinds || KnotRule.ringWinds || KnotRule.starWinds:
        // Каждую клетку, кроме чисел и звёзд, луч берёт одной связью.
        final idle = rule == KnotRule.starWinds ? g.w : 0;
        return linkCount == g.size - _numbered.length - idle &&
            mask.where((m) => m == 0).length == idle;
      case KnotRule.doubleRassi:
        return regions.length == b.regionCells.length;
      default:
        final ends = {
          for (final c in b.clues)
            if (c.kind != 'blk') c.at,
        };
        for (var c = 0; c < g.size; c++) {
          final d = degree(c);
          if (ends.contains(c) ? d != 1 : d != 0 && d != 2) return false;
        }
        return true;
    }
  }

  // ---- Правила ----
  late final bool base = _base();

  bool _base() {
    switch (rule) {
      case KnotRule.squareJam || KnotRule.quadJam:
        return regions.every(pieceOk) && crossings.isEmpty && _twins;
      case KnotRule.fiveCells ||
          KnotRule.fiveDeshon ||
          KnotRule.signFour ||
          KnotRule.heavyDots:
        return regions.every(pieceOk);
      case KnotRule.boxBlob:
        final parts = <String, List<bool>>{};
        for (final r in regions) {
          if (r.any((c) => b.regions[c] != b.regions[r.first])) return false;
          (parts[b.regions[r.first]] ??= []).add(isBox(r));
        }
        return parts.length == b.regionCells.length &&
            parts.values.every((p) => p.length == 2 && p[0] != p[1]);
      case KnotRule.ringFillomino:
        return regions.every(pieceOk) && _sizesApart((a, z) => true);
      case KnotRule.doubleFillomino:
        return regions.every(pieceOk) &&
            _splits((kind) => _sizesApart((a, z) => kind[a] == kind[z]));
      case KnotRule.doubleGalaxies || KnotRule.flipShikaku:
        if (!regions.every(pieceOk)) return false;
        final sides = [<int>[], <int>[]];
        for (final r in regions) {
          final c = _cluesIn(r).single;
          sides[c.text == 'w' ? 0 : 1].addAll(r);
        }
        return sides.every((s) => s.isNotEmpty && together(s) && atRim(s));
      case KnotRule.pentaStars:
        final stars = [
          for (final r in regions)
            if (r.length == 1) r.single,
        ];
        return regions.every(pieceOk) && _starsOk(stars) && _shapesApart();
      case KnotRule.starBuilder:
        final stars = [
          for (var c = 0; c < g.size; c++)
            if (star(c)) c,
        ];
        return _starsOk(stars) &&
            regions.every((r) => r.where(star).length == 1);
      case KnotRule.itsYours:
        return _yours();
      case KnotRule.fillHitori:
        final dark = [
          for (var c = 0; c < g.size; c++)
            if (star(c)) c,
        ];
        if (dark.any((c) => mask[c] != 0 || near(c).any(star))) return false;
        final light = [
          for (var c = 0; c < g.size; c++)
            if (!star(c)) c,
        ];
        if (!together(light)) return false;
        for (final (a, x) in b.clues.indexed) {
          for (final y in b.clues.skip(a + 1)) {
            if (x.n == y.n &&
                !star(x.at) &&
                !star(y.at) &&
                (x.at % g.w == y.at % g.w || x.at ~/ g.w == y.at ~/ g.w)) {
              return false;
            }
          }
        }
        return regions.every((r) => star(r.first) || pieceOk(r)) &&
            _sizesApart(
              (a, z) => !star(regions[a].first) && !star(regions[z].first),
            );
      case KnotRule.doors:
        return _roomsLinked();
      case KnotRule.boxesSquare || KnotRule.boxesAny:
        final all = boxes;
        if (all == null || all.isEmpty) return false;
        if (rule == KnotRule.boxesAny) {
          return all.every((r) => r.$3 > 1 && r.$4 > 1);
        }
        if (all.any((r) => r.$3 != r.$4)) return false;
        final have = [for (final r in all) r.$3]..sort();
        return have.join(' ') == b.words.skip(1).join(' ');
      case KnotRule.fourWinds || KnotRule.ringWinds || KnotRule.starWinds:
        return _windsOk();
      case KnotRule.doubleRassi:
        return _rassiOk();
      case KnotRule.yinLink:
        return _yinOk();
      case KnotRule.anglers:
        return regions.where((r) => r.length > 1).every((r) {
          final kinds = {for (final c in _cluesIn(r)) c.kind};
          return _cluesIn(r).length == 2 && kinds.length == 2;
        });
      default:
        return closed && _loopOk();
    }
  }

  Set<int> get faults => switch (rule.fill) {
    KnotFill.regions => {
      for (final r in regions)
        if (!(rule == KnotRule.boxBlob ||
            rule == KnotRule.starBuilder && r.where(star).length == 1 ||
            rule == KnotRule.fillHitori && star(r.first) ||
            rule == KnotRule.itsYours && r.length == 1 ||
            rule != KnotRule.starBuilder && pieceOk(r)))
          ...r,
    },
    _ => const {},
  };

  List<LoopClue> _cluesIn(List<int> r) => [
    for (final c in b.clues)
      if (c.kind != 'edge' &&
              c.kind != 'gal' &&
              c.kind != 'cor' &&
              r.contains(c.at) ||
          c.kind == 'gal' && _covers(r, c.at))
        c,
  ];

  /// Центр галактики лежит в клетке, на стороне или в углу: номер — в сетке
  /// двойного шага. Он внутри области, если внутри все клетки вокруг него.
  Iterable<int> aroundPoint(int at) sync* {
    final wide = 2 * g.w - 1, x = at % wide, y = at ~/ wide;
    for (var j = y ~/ 2; j <= (y + 1) ~/ 2; j++) {
      for (var i = x ~/ 2; i <= (x + 1) ~/ 2; i++) {
        yield j * g.w + i;
      }
    }
  }

  bool _covers(List<int> r, int at) => aroundPoint(at).every(r.contains);

  bool isBox(List<int> r) {
    final x = {for (final c in r) c % g.w}, y = {for (final c in r) c ~/ g.w};
    return x.length * y.length == r.length;
  }

  /// Годится ли область сама по себе.
  bool pieceOk(List<int> r) {
    switch (rule) {
      case KnotRule.squareJam || KnotRule.quadJam:
        final x = {for (final c in r) c % g.w};
        return isBox(r) &&
            x.length * x.length == r.length &&
            _cluesIn(r).every((c) => c.kind != 'num' || c.n == x.length);
      case KnotRule.fiveCells || KnotRule.fiveDeshon:
        if (r.length != 5) return false;
        for (final c in _cluesIn(r)) {
          if (4 - near(c.at).where(r.contains).length != c.n) return false;
        }
        return rule == KnotRule.fiveCells || epicentres(b, r).isNotEmpty;
      case KnotRule.signFour:
        if (r.length != 4) return false;
        final cards = _cluesIn(r);
        return {for (final c in cards) c.n}.length == 4 &&
            {for (final c in cards) c.text}.length == 4;
      case KnotRule.heavyDots:
        final numbers = _cluesIn(r);
        if (numbers.length > 1 || numbers.any((c) => c.n != r.length)) {
          return false;
        }
        return !r.any(
          (c) =>
              c % g.w + 1 < g.w &&
              [c + 1, c + g.w, c + g.w + 1].every(r.contains),
        );
      case KnotRule.ringFillomino ||
          KnotRule.doubleFillomino ||
          KnotRule.fillHitori:
        return _cluesIn(r).every((c) => c.n == r.length);
      case KnotRule.flipShikaku:
        final own = _cluesIn(r);
        return isBox(r) && own.length == 1 && own.single.n == r.length;
      case KnotRule.doubleGalaxies:
        final own = _cluesIn(r);
        if (own.length != 1) return false;
        final wide = 2 * g.w - 1;
        final cx = own.single.at % wide, cy = own.single.at ~/ wide;
        return r.every((c) {
          final x = cx - c % g.w, y = cy - c ~/ g.w;
          return x >= 0 &&
              y >= 0 &&
              x < g.w &&
              y < g.h &&
              r.contains(y * g.w + x);
        });
      case KnotRule.pentaStars:
        final own = _cluesIn(r);
        if (r.length == 1) return own.isEmpty;
        if (r.length != 5) return false;
        final shape = freeShape(g, r);
        return own.every((c) => pentominoNames[c.text] == shape);
      default:
        return true;
    }
  }

  /// Точки, где сходятся четыре области.
  Set<int> get crossings => {
    for (var y = 0; y + 1 < g.h; y++)
      for (var x = 0; x + 1 < g.w; x++)
        if ([
              for (final c in [0, 1, g.w, g.w + 1]) owner[y * g.w + x + c],
            ]
            case final four when !four.contains(-1) && four.toSet().length == 4)
          y * g.w + x,
  };

  /// Знаки равенства между полями стоят везде, где квадраты равны.
  bool get _twins {
    if (rule != KnotRule.quadJam) return true;
    final equal = {
      for (final c in b.clues)
        if (c.kind == 'eq') c.at,
    };
    for (final c in b.blocked) {
      for (final (p, q) in const [(2, 0), (3, 1)]) {
        final a = step(c, p), z = step(c, q);
        if (a < 0 || z < 0 || !inside(a) || !inside(z)) continue;
        if ((regionOf(a).length == regionOf(z).length) != equal.contains(c)) {
          return false;
        }
      }
    }
    return true;
  }

  bool _sizesApart(bool Function(int a, int z) meet) {
    for (var c = 0; c < g.size; c++) {
      for (var way = 0; way < 2; way++) {
        final n = step(c, way);
        if (n < 0 || !inside(c) || !inside(n) || owner[c] == owner[n]) continue;
        if (regionOf(c).length == regionOf(n).length &&
            meet(owner[c], owner[n])) {
          return false;
        }
      }
    }
    return true;
  }

  bool _shapesApart() {
    final shape = [for (final r in regions) freeShape(g, r)];
    for (var c = 0; c < g.size; c++) {
      for (var way = 0; way < 2; way++) {
        final n = step(c, way);
        if (n < 0 || owner[c] == owner[n]) continue;
        if (shape[owner[c]] == shape[owner[n]]) return false;
      }
    }
    return true;
  }

  /// Можно ли разложить [groups] по двум связным задачам, каждая из которых
  /// выходит к краю поля.
  bool _splitsOf(List<List<int>> groups, bool Function(List<int> kind) ok) {
    final kind = List.filled(groups.length, 0);
    for (var pick = 1; pick < 1 << groups.length - 1; pick++) {
      final sides = [<int>[], <int>[]];
      for (final (i, r) in groups.indexed) {
        kind[i] = pick >> i & 1;
        sides[kind[i]].addAll(r);
      }
      if (ok(kind) && sides.every((s) => atRim(s) && together(s))) return true;
    }
    return false;
  }

  bool _splits(bool Function(List<int> kind) ok) => _splitsOf(regions, ok);

  /// По одной звезде в строке, столбце и данной области, без касаний.
  bool _starsOk(List<int> stars) {
    if (stars.length != g.w || g.w != g.h) return false;
    if ({for (final s in stars) s % g.w}.length != g.w) return false;
    if ({for (final s in stars) s ~/ g.w}.length != g.w) return false;
    if (b.regions.isNotEmpty &&
        rule == KnotRule.masyuStars &&
        {for (final s in stars) b.regions[s]}.length != g.w) {
      return false;
    }
    return stars.every((s) => !near(s, 8).any(stars.contains));
  }

  /// Каждая фигура касается ровно одной чужой, и её подсказка — точная форма
  /// соседки.
  bool _yours() {
    final own = [for (final r in regions) _cluesIn(r)];
    for (final (i, r) in regions.indexed) {
      if (own[i].isEmpty) {
        if (r.length > 1) return false;
        continue;
      }
      if (own[i].length > 1 || r.length < 2) return false;
      final met = {
        for (final c in r)
          for (final n in near(c))
            if (owner[n] != i && own[owner[n]].isNotEmpty) owner[n],
      };
      if (met.length != 1) return false;
      if (fixedShape(g, regions[met.single]) != own[i].single.text) {
        return false;
      }
    }
    return true;
  }

  // ---- Двери ----
  /// Дверь закрыта, если связь стоит: в этом режиме бит — стена.
  int seen(int c) {
    var n = 0;
    for (var way = 0; way < 4; way++) {
      var at = c;
      while (step(at, way) >= 0 && mask[at] >> way & 1 == 0) {
        at = step(at, way);
        n++;
      }
    }
    return n;
  }

  bool _roomsLinked() {
    final found = {0};
    final queue = [0];
    while (queue.isNotEmpty) {
      final c = queue.removeLast();
      for (var way = 0; way < 4; way++) {
        final n = step(c, way);
        if (n >= 0 && mask[c] >> way & 1 == 0 && found.add(n)) queue.add(n);
      }
    }
    return found.length == g.size;
  }

  // ---- Прямоугольники по точкам: слева, сверху, ширина, высота ----
  late final List<(int, int, int, int)>? boxes = () {
    if (!evenly) return null;
    final left = {
      for (var c = 0; c < g.size; c++)
        for (final way in const [0, 1])
          if (mask[c] >> way & 1 == 1) (c, way),
    };
    final out = <(int, int, int, int)>[];
    while (left.isNotEmpty) {
      final (c, first) = left.first;
      var at = c, way = first, turns = 0;
      final cells = <int>{};
      do {
        final slot = _slot(rule, g, at, way);
        left.remove((slot.$1, slot.$2 == 1 ? 0 : 1));
        at = step(at, way);
        cells.add(at);
        final came = const [2, 3, 0, 1][way];
        if (mask[at] != 15) {
          final next = [
            for (var w = 0; w < 4; w++)
              if (mask[at] >> w & 1 == 1 && w != came) w,
          ].single;
          if (next != way) turns++;
          way = next;
        }
      } while (at != c || way != first);
      if (turns != 4) return null;
      final x = [for (final n in cells) n % g.w]..sort();
      final y = [for (final n in cells) n ~/ g.w]..sort();
      out.add((x.first, y.first, x.last - x.first, y.last - y.first));
    }
    return out;
  }();

  // ---- Четыре ветра ----
  /// Длина лучей от клетки с числом; -1 — луч упёрся не туда.
  int wind(int c) {
    var n = 0;
    for (var way = 0; way < 4; way++) {
      var at = c;
      for (var i = 0; i < g.size && mask[at] >> way & 1 == 1; i++) {
        at = step(at, way);
        if (at == c || _numbered.contains(at)) return -1;
        n++;
      }
    }
    return n;
  }

  late final _numbered = {for (final c in b.clues) c.at};

  bool _windsOk() {
    final idle = <int>[];
    var reached = 0;
    for (var c = 0; c < g.size; c++) {
      if (_numbered.contains(c)) {
        final n = wind(c);
        if (n < 0) return false;
        reached += n;
      } else if (mask[c] == 0) {
        idle.add(c);
      } else if (degree(c) > 2 || degree(c) == 2 && turn(c)) {
        return false;
      }
    }
    // Кусок линии без числа до счёта лучей не дошёл бы.
    if (reached + idle.length + _numbered.length != g.size) return false;
    return rule == KnotRule.starWinds ? _starsOk(idle) : idle.isEmpty;
  }

  // ---- Пути ----
  List<int> _tips(List<int> r) => [
    for (final c in r)
      if (degree(c) == 1) c,
  ];

  bool _rassiOk() {
    for (final r in regions) {
      if (r.length < 3 || _tips(r).length != 2) return false;
      if (r.any((c) => degree(c) > 2 || b.regions[c] != b.regions[r.first])) {
        return false;
      }
    }
    if (regions.length != b.regionCells.length) return false;
    final tips = [for (final r in regions) _tips(r)];
    bool touch(int a, int z) =>
        tips[a].any((c) => near(c, 8).any(tips[z].contains));
    if (tips.any((two) => near(two[0], 8).contains(two[1]))) return false;
    return _splits((kind) {
      for (var a = 0; a < tips.length; a++) {
        for (var z = a + 1; z < tips.length; z++) {
          if (kind[a] == kind[z] && touch(a, z)) return false;
        }
      }
      return true;
    });
  }

  bool _yinOk() {
    final dark = [
      for (var c = 0; c < g.size; c++)
        if (mask[c] == 0) c,
    ];
    final light = [
      for (var c = 0; c < g.size; c++)
        if (mask[c] != 0) c,
    ];
    if (dark.isEmpty || light.isEmpty) return false;
    if (!together(dark) || !together(light)) return false;
    for (var c = 0; c < g.size; c++) {
      if (c % g.w + 1 == g.w || c + g.w >= g.size) continue;
      final four = [c, c + 1, c + g.w, c + g.w + 1].where(visits).length;
      if (four == 0 || four == 4) return false;
    }
    for (final r in regions) {
      if (r.length == 1) continue;
      final own = _cluesIn(r).where((c) => c.kind == 'let').toList();
      if (own.length != 2 || own[0].text != own[1].text) return false;
      if (r.any((c) => degree(c) != (_numbered.contains(c) ? 1 : 2))) {
        return false;
      }
    }
    return true;
  }

  // ---- Петли ----
  List<int> get _order => loops.single;
  late final _place = {for (final (i, c) in _order.indexed) c: i};
  bool shade(int c) => mask[c] == 0 && inside(c);

  /// Клеток вокруг, через которые проходит петля.
  int around(int c) => near(c, 8).where(visits).length;

  bool _loopOk() {
    if (b.blocked.any(visits)) return false;
    switch (rule) {
      case KnotRule.landSea || KnotRule.mukonn || KnotRule.achtel:
        if (_order.length != g.size) return false;
        if (rule != KnotRule.landSea) return true;
        for (var i = 0; i < _order.length; i++) {
          if ([
            0,
            1,
            2,
          ].every((k) => !b.shaded.contains(_order[(i + k) % _order.length]))) {
            return false;
          }
        }
        return true;
      case KnotRule.bhaiBahan:
        final ring = [
          for (final c in b.clues)
            if (visits(c.at)) c.at,
        ];
        return ring.every(
          (c) => !near(c).any((n) => ring.contains(n) && turn(n) == turn(c)),
        );
      case KnotRule.quadLoop:
        return _quadLoopOk();
      case KnotRule.happiness:
        return _shadeApart();
      case KnotRule.retsurin:
        return _shadeApart() && _coded(_lineCounts);
      case KnotRule.sentinels:
        return apart && _coded((c) => {_watch(c.at)});
      case KnotRule.bosnian:
        if (!apart) return false;
        final given = {for (final c in b.clues) c.at};
        for (var c = 0; c < g.size; c++) {
          if (visits(c)) continue;
          if ((around(c) == b.number) != given.contains(c)) return false;
        }
        return true;
      case KnotRule.yajilinStars:
        return _starsOk([
          for (var c = 0; c < g.size; c++)
            if (shade(c)) c,
        ]);
      case KnotRule.masyuStars:
        final stars = [
          for (var c = 0; c < g.size; c++)
            if (star(c)) c,
        ];
        return !stars.any(visits) && _starsOk(stars);
      default:
        return true;
    }
  }

  bool _shadeApart() => ![
    for (var c = 0; c < g.size; c++)
      if (shade(c)) c,
  ].any((c) => near(c).any(shade));

  /// Петля не касается сама себя даже углом.
  bool get apart {
    final n = _order.length;
    for (var i = 0; i < n; i++) {
      for (final x in near(_order[i], 8)) {
        final j = _place[x];
        if (j == null) continue;
        final d = (i - j).abs();
        final away = d < n - d ? d : n - d;
        if (away > 2) return false;
        // Через клетку можно касаться только углом на самом повороте.
        if (away == 2) {
          final (a, z) = (_order[i], x);
          if (a % g.w == z % g.w || a ~/ g.w == z ~/ g.w) return false;
        }
      }
    }
    return true;
  }

  Set<int> _lineCounts(LoopClue c) {
    var row = 0, column = 0;
    for (var x = 0; x < g.size; x++) {
      if (!shade(x)) continue;
      if (x ~/ g.w == c.at ~/ g.w) row++;
      if (x % g.w == c.at % g.w) column++;
    }
    return row == column ? const {} : {row, column};
  }

  int _watch(int c) {
    var n = 0;
    for (var way = 0; way < 4; way++) {
      for (final x in ray(c, way)) {
        if (!inside(x)) break;
        if (visits(x)) n++;
      }
    }
    return n;
  }

  /// Буквы раскрываются в разные числа так, что подходят все подсказки.
  bool _coded(Set<int> Function(LoopClue c) values) {
    final can = <String, Set<int>>{};
    for (final c in b.clues) {
      if (c.kind != 'let') continue;
      final have = values(c);
      if (c.text == '?') {
        if (have.isEmpty) return false;
      } else if (c.text == '0') {
        if (!have.contains(0)) return false;
      } else {
        can[c.text] = can[c.text]?.intersection(have) ?? have;
      }
    }
    if (rule == KnotRule.sentinels) {
      for (final s in can.values) {
        if (s.contains(0)) return false;
      }
    }
    final names = can.keys.toList();
    bool give(int i, Set<int> used) =>
        i == names.length ||
        can[names[i]]!.any(
          (n) => !used.contains(n) && give(i + 1, {...used, n}),
        );
    return give(0, {});
  }

  bool _quadLoopOk() {
    final half = g.w ~/ 2;
    if (loops.length != 4) return false;
    int part(int c) => (c % g.w < half ? 0 : 1) + (c ~/ g.w < half ? 0 : 2);
    if ({for (final l in loops) part(l.first)}.length != 4) return false;
    for (final l in loops) {
      if (l.any((c) => part(c) != part(l.first))) return false;
    }
    // Ряды по обе стороны стыка зеркальны.
    for (var i = 0; i < g.w; i++) {
      final a = mask[i * g.w + half - 1], z = mask[i * g.w + half];
      if (a & 10 != z & 10 || (a >> 2 & 1) != (z & 1)) return false;
      final u = mask[(half - 1) * g.w + i], d = mask[half * g.w + i];
      if (u & 5 != d & 5 || (u >> 3 & 1) != (d >> 1 & 1)) return false;
    }
    return true;
  }

  /// Отрезки клеток вокруг подсказки, которые петля проходит подряд.
  List<int> visitsAround(int c) {
    final x = c % g.w, y = c ~/ g.w;
    final ring = {
      for (final n in near(c, 8))
        if (visits(n) && !_across(c, n)) n,
    };
    final out = <int>[];
    final left = {...ring};
    while (left.isNotEmpty) {
      final part = [left.first];
      left.remove(part.first);
      for (var i = 0; i < part.length; i++) {
        for (var way = 0; way < 4; way++) {
          if (mask[part[i]] >> way & 1 == 0) continue;
          final n = step(part[i], way);
          if (left.remove(n)) part.add(n);
        }
      }
      out.add(part.length);
    }
    assert(x >= 0 && y >= 0);
    return out..sort();
  }

  /// Клетка соседнего поля в счёт не идёт.
  bool _across(int a, int z) {
    if (rule != KnotRule.quadLoop) return false;
    final half = g.w ~/ 2;
    return a % g.w < half != z % g.w < half ||
        a ~/ g.w < half != z ~/ g.w < half;
  }

  bool loopInside(int c) {
    var crossed = 0;
    for (final x in ray(c, 0)) {
      if (mask[x] >> 1 & 1 == 1) crossed++;
    }
    return crossed.isOdd;
  }

  static bool sameParts(List<int> have, String text) {
    final want = text.split('.');
    if (want.length != have.length) return false;
    final left = [...have];
    for (final w in want) {
      if (w != '?' && !left.remove(int.parse(w))) return false;
    }
    return true;
  }

  /// Число связных закрашенных клеток, касающихся [c].
  int kurotto(int c) {
    final found = <int>{};
    final queue = [...near(c).where(shade)];
    found.addAll(queue);
    while (queue.isNotEmpty) {
      for (final n in near(queue.removeLast())) {
        if (shade(n) && found.add(n)) queue.add(n);
      }
    }
    return found.length;
  }

  /// Длина отрезка петли, где клетки все повороты или все прямые.
  int sameRun(int c) {
    final i = _place[c]!, n = _order.length, kind = turn(c);
    var len = 1;
    for (final s in const [1, -1]) {
      for (var k = 1; k < n; k++) {
        if (turn(_order[(i + s * k + n * k) % n]) != kind) break;
        len++;
      }
    }
    return len > n ? n : len;
  }

  /// Знак точки: чего вокруг больше — закрашенного (b), светлого (w), поровну.
  String dotKind(int at) {
    var dark = 0, light = 0;
    for (final c in aroundPoint(at)) {
      shade(c) ? dark++ : light++;
    }
    return dark == light
        ? 'g'
        : dark > light
        ? 'b'
        : 'w';
  }

  /// Сколько линий сходится в узле между клетками.
  int cornerLines(int at) {
    int own(int d) => owner[at + d];
    return (own(0) != own(1) ? 1 : 0) +
        (own(g.w) != own(g.w + 1) ? 1 : 0) +
        (own(0) != own(g.w) ? 1 : 0) +
        (own(1) != own(g.w + 1) ? 1 : 0);
  }

  bool clueOk(LoopClue c) {
    switch (c.kind) {
      case 'num' when rule == KnotRule.squareJam || rule == KnotRule.quadJam:
        return isBox(regionOf(c.at)) && regionOf(c.at).length == c.n * c.n;
      case 'num' when rule == KnotRule.doors:
        return seen(c.at) == c.n;
      case 'num' when rule.fill == KnotFill.boxes:
        final all = boxes;
        if (all == null) return false;
        final wide = g.w - 1, x = c.at % wide, y = c.at ~/ wide;
        var sum = 0;
        for (final (left, top, w, h) in all) {
          if (x < left || y < top || x >= left + w || y >= top + h) continue;
          sum += rule == KnotRule.boxesSquare ? w : w * h;
        }
        return sum == c.n;
      case 'num' when rule == KnotRule.kurarinKurotto:
        return kurotto(c.at) == c.n;
      case 'num' when rule == KnotRule.bosnian:
        return around(c.at) == c.n;
      case 'num' when rule == KnotRule.achtel:
        final ways = [
          for (var w = 0; w < 8; w++)
            if (mask[c.at] >> w & 1 == 1) w,
        ];
        if (ways.length != 2) return false;
        return knotAngle(ways[0], ways[1]) == c.n;
      case 'num' when rule.fill == KnotFill.paths && rule != KnotRule.anglers:
        return wind(c.at) == c.n;
      case 'ang':
        return regionOf(c.at).length - 1 == c.n;
      case 'num' || 'let' || 'gal' || 'card' || 'form'
          when rule.fill == KnotFill.regions:
        if (rule == KnotRule.fillHitori && star(c.at)) return true;
        if (rule == KnotRule.itsYours) return regionOf(c.at).length > 1;
        final at = c.kind == 'gal' ? aroundPoint(c.at).first : c.at;
        return pieceOk(regionOf(at));
      case 'edge':
        final cell = switch (c.text) {
          'u' => c.at,
          'd' => (g.h - 1) * g.w + c.at,
          'l' => c.at * g.w,
          _ => c.at * g.w + g.w - 1,
        };
        return pieceOk(regionOf(cell));
      case 'wall':
        return owner[c.at] != owner[step(c.at, knotWayOf(c.text))];
      case 'cross':
        return owner[c.at] == owner[step(c.at, knotWayOf(c.text))];
      case 'circ':
        return {
              for (final x in [c.at, step(c.at, knotWayOf(c.text))])
                if (isBox(regionOf(x))) owner[x],
            }.length ==
            1;
      case 'cor':
        if (cornerLines(c.at) != c.n) return false;
        final x = c.at % g.w, y = c.at ~/ g.w;
        for (final (dx, dy) in const [(1, 0), (0, 1), (-1, 0), (0, -1)]) {
          final i = x + dx, j = y + dy;
          if (i < 0 || j < 0 || i + 1 >= g.w || j + 1 >= g.h) continue;
          final n = j * g.w + i;
          if (b.clues.any((o) => o.kind == 'cor' && o.at == n)) continue;
          if (cornerLines(n) > 2) return false;
        }
        return true;
      case 'dot':
        return dotKind(c.at) == c.text;
      case 'run':
        return visits(c.at) && (c.n < 0 || sameRun(c.at) == c.n);
      case 'muk':
        final way = knotWayOf(c.text);
        if (mask[c.at] >> way & 1 == 0) return true;
        var n = 0;
        for (final x in ray(c.at, way)) {
          n++;
          if (turn(x)) break;
        }
        return n == c.n;
      case 'tap':
        return sameParts(visitsAround(c.at), c.text);
      case 'kob':
        return near(c.at).where(shade).length == c.n;
      case 'yaj':
        return ray(c.at, knotWayOf(c.text)).where(shade).length == c.n;
      case 'in' || 'out':
        if (loopInside(c.at) != (c.kind == 'in')) return false;
        final way = knotWayOf(c.text);
        return ray(c.at, way).where((x) => mask[x] >> way & 1 == 1).length ==
            c.n;
      case 'mw':
        if (!visits(c.at) || turn(c.at)) return false;
        return _beside(c.at).any(turn);
      case 'mb':
        return visits(c.at) && turn(c.at) && !_beside(c.at).any(turn);
      case 'blk':
        return !visits(c.at);
    }
    // Буквы шифра, рыбы и знаки равенства проверены вместе.
    return true;
  }

  Iterable<int> _beside(int c) sync* {
    for (var way = 0; way < 4; way++) {
      if (mask[c] >> way & 1 == 1) yield step(c, way);
    }
  }
}

/// Угол между двумя сторонами в восьмых долях оборота: 1 — острый, 4 — прямая.
int knotAngle(int a, int z) {
  const turn = [0, 2, 4, 6, 1, 3, 5, 7];
  final d = (turn[a] - turn[z]).abs();
  return d > 4 ? 8 - d : d;
}
