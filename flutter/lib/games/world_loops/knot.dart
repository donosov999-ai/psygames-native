import 'knot_rules.dart';
import 'mode.dart';
import 'model.dart';

/// Что игрок строит: делит поле, ставит двери, ведёт петлю или пути,
/// обводит прямоугольники по точкам.
enum KnotFill { regions, walls, loop, paths, boxes }

/// Задачи, где ход — связи между клетками, а не сами клетки. Связи лежат в
/// [WorldState.cells], поэтому размер поля не ограничен числом рёбер, край
/// можно склеить с краем, а рядом со связью живёт пометка клетки: звезда или
/// закраска.
enum KnotRule implements WorldMode {
  squareJam('WW-264', 'square-jam', 'SquareJam', KnotFill.regions),
  quadJam('WW-227', 'quad-square-jam', 'QuadJam', KnotFill.regions),
  fiveCells('WW-112', 'five-cells', 'FiveCells', KnotFill.regions),
  fiveDeshon('WW-113', 'five-cells-deshon', 'FiveDeshon', KnotFill.regions),
  heavyDots('WW-129', 'heavy-dots', 'HeavyDots', KnotFill.regions),
  boxBlob('WW-055', 'box-and-blob', 'BoxBlob', KnotFill.regions),
  ringFillomino('WW-107', 'fillomino-ring', 'RingFill', KnotFill.regions),
  doubleFillomino('WW-093', 'double-fillomino', 'TwoFill', KnotFill.regions),
  doubleGalaxies('WW-094', 'double-galaxies', 'TwoGalaxies', KnotFill.regions),
  flipShikaku('WW-249', 'shikaku-flip', 'FlipShikaku', KnotFill.regions),
  pentaStars('WW-212', 'pentominous-stars', 'PentaStars', KnotFill.regions),
  starBuilder('WW-265', 'star-builder', 'StarBuilder', KnotFill.regions),
  itsYours('WW-150', 'its-yours', 'ItsYours', KnotFill.regions),
  signFour('WW-250', 'sign-of-four', 'SignFour', KnotFill.regions),
  fillHitori('WW-108', 'fillomino-hitori', 'FillHitori', KnotFill.regions),
  doors('WW-081', 'doors', 'Doors', KnotFill.walls),
  kurarin('WW-012', 'kurarin', 'Kurarin', KnotFill.loop),
  kurarinKurotto('WW-163', 'kurarin-kurotto', 'Kurotto', KnotFill.loop),
  bhaiBahan('WW-050', 'bhai-bahan', 'BhaiBahan', KnotFill.loop),
  landSea('WW-165', 'land-and-sea', 'LandSea', KnotFill.loop),
  mukonn('WW-192', 'mukonn-enn', 'Mukonn', KnotFill.loop),
  quadLoop('WW-229', 'quad-tapa-loop', 'QuadLoop', KnotFill.loop),
  happiness('WW-231', 'quadruple-happiness', 'Happiness', KnotFill.loop),
  retsurin('WW-235', 'retsurin-coded', 'Retsurin', KnotFill.loop),
  sentinels('WW-245', 'sentinels-coded', 'Sentinels', KnotFill.loop),
  bosnian('WW-253', 'singular-bosnian-road', 'Bosnian', KnotFill.loop),
  yajilinStars('WW-298', 'yajilin-stars', 'YajilinStars', KnotFill.loop),
  masyuStars('WW-179', 'masyu-stars', 'MasyuStars', KnotFill.loop),
  achtel('WW-033', 'achtelwenden', 'Achtel', KnotFill.loop),
  fourWinds('WW-114', 'four-winds', 'FourWinds', KnotFill.paths),
  ringWinds('WW-115', 'four-winds-ring', 'RingWinds', KnotFill.paths),
  starWinds('WW-116', 'four-winds-stars', 'StarWinds', KnotFill.paths),
  doubleRassi('WW-095', 'double-rassi-silai', 'TwoRassi', KnotFill.paths),
  yinLink('WW-299', 'yin-yang-link', 'YinLink', KnotFill.paths),
  anglers('WW-037', 'anglers', 'Anglers', KnotFill.paths),
  boxesSquare('WW-203', 'overlapping-squares', 'Squares', KnotFill.boxes),
  boxesAny('WW-202', 'overlapping-rectangles', 'Boxes', KnotFill.boxes);

  const KnotRule(this.ww, this.slug, this._key, this.fill);
  @override
  final String ww, slug;
  final String _key;
  final KnotFill fill;

  @override
  String get route => '/games/world-$slug';
  @override
  String get gameId => 'world_${slug.replaceAll('-', '_')}';
  @override
  String get titleKey => 'worldKnot$_key';
  @override
  String get ruleKey => 'worldKnot${_key}Rules';
  @override
  bool get dots => fill == KnotFill.boxes;
  @override
  WorldInk get ink => WorldInk.knot;

  @override
  String get cueKey => switch (this) {
    starBuilder => 'worldKnotCueStarCut',
    fillHitori => 'worldKnotCueShadeCut',
    masyuStars => 'worldKnotCueStarLine',
    doors => 'worldKnotCueDoor',
    _ when fill == KnotFill.regions => 'worldRegionCue',
    _ => 'worldLoopCue',
  };

  /// Левый и правый край склеены.
  bool get ring => this == ringFillomino || this == ringWinds;

  /// Линия ходит и наискосок.
  bool get slant => this == achtel;

  /// Звёзды или закраска, которые игрок ставит нажатием.
  bool get marked =>
      this == starBuilder || this == fillHitori || this == masyuStars;

  /// Четыре поля на одном экране.
  bool get quads => this == quadJam || this == quadLoop;

  /// Связь не выходит за данный контур области.
  bool get fenced => this == boxBlob || this == doubleRassi;

  static final _cases = Expando<KnotCase>();

  /// Разбор ответа нужен часто: число областей и связей сверяется каждым ходом.
  KnotCase _goal(LoopBoard b) =>
      _cases[b] ??= KnotCase(this, b, answer(b).cells);

  @override
  WorldState start(LoopBoard b) =>
      WorldState(cells: List.filled(b.grid.size, 0));
  @override
  WorldState answer(LoopBoard b) =>
      WorldState(cells: b.words.first.split('.').map(int.parse).toList());

  @override
  bool isReady(LoopBoard b, WorldState s) {
    final k = KnotCase(this, b, s.cells), goal = _goal(b);
    if (k.markCount != goal.markCount) return false;
    return switch (fill) {
      KnotFill.regions => k.regions.length == goal.regions.length,
      KnotFill.walls => k.linkCount == goal.linkCount,
      KnotFill.loop => k.closed && (this != quadLoop || k.loops.length > 3),
      KnotFill.paths => k.laid,
      KnotFill.boxes => k.linkCount == goal.linkCount && k.evenly,
    };
  }

  @override
  bool isSolved(LoopBoard b, WorldState s) {
    if (!isReady(b, s)) return false;
    final k = KnotCase(this, b, s.cells);
    return k.base && b.clues.every(k.clueOk);
  }

  @override
  List<int> brokenClues(LoopBoard b, WorldState s) {
    if (!isReady(b, s)) return const [];
    final k = KnotCase(this, b, s.cells);
    return [
      for (final (i, c) in b.clues.indexed)
        if (!k.clueOk(c)) i,
    ];
  }

  @override
  Set<int> brokenCells(LoopBoard b, WorldState s) =>
      isReady(b, s) ? KnotCase(this, b, s.cells).faults : const {};

  // ---- Ходы ----
  @override
  (WorldState, bool)? drag(
    LoopBoard b,
    WorldState s,
    int from,
    int to,
    bool? draw,
  ) {
    if (b.blocked.contains(from) || b.blocked.contains(to)) return null;
    if (fenced && b.regions[from] != b.regions[to]) return null;
    if (this == quadLoop &&
        knotQuarter(b.grid, from) != knotQuarter(b.grid, to)) {
      return null;
    }
    final way = knotWay(this, b.grid, from, to);
    if (way < 0 || way > 3 && !slant) return null;
    if (fill == KnotFill.regions) {
      if (s.cells[from] >> 4 & 1 == 1 && this == fillHitori) return null;
      if (s.cells[to] >> 4 & 1 == 1 && this == fillHitori) return null;
      final next = [...s.cells];
      knotTake(this, b, next, from, to);
      return (WorldState(cells: next), true);
    }
    if (this == masyuStars && (s.cells[from] | s.cells[to]) >> 4 & 1 == 1) {
      return null;
    }
    final paint = draw ?? !knotLinked(this, b.grid, s.cells, from, way);
    final next = [...s.cells];
    knotLink(this, b.grid, next, from, way, paint);
    return (WorldState(cells: next), paint);
  }

  @override
  (WorldState, int?)? tap(LoopBoard b, WorldState s, int cell, int? picked) {
    if (b.blocked.contains(cell)) return (s, null);
    if (!marked && fill != KnotFill.regions) return null;
    final next = [...s.cells];
    if (this == masyuStars) {
      if (KnotCase(this, b, s.cells).mask[cell] != 0) return (s, null);
      next[cell] ^= 16;
      return (WorldState(cells: next), null);
    }
    if (this == starBuilder) {
      next[cell] ^= 16;
      return (WorldState(cells: next), null);
    }
    knotFree(this, b.grid, next, cell);
    if (this == fillHitori) next[cell] ^= 16;
    return (WorldState(cells: next), null);
  }

  WorldState _whole(LoopBoard b, WorldState s, List<int> region) {
    final next = [...s.cells], goal = answer(b).cells;
    for (final c in region) {
      knotFree(this, b.grid, next, c);
    }
    final set = region.toSet();
    for (final c in region) {
      for (final way in const [0, 1]) {
        final n = knotStep(this, b.grid, c, way);
        if (set.contains(n)) knotLink(this, b.grid, next, c, way, true);
      }
      // Закраска соседней партии здесь не нужна: область клеток светлая.
      if (this == fillHitori) next[c] = next[c] & 15 | goal[c] & 16;
    }
    return WorldState(cells: next);
  }

  /// Рамка обводится целиком: по одной чёрточке её не объяснить.
  WorldState _framed(LoopBoard b, WorldState s, (int, int, int, int) box) {
    final next = [...s.cells], w = b.grid.w;
    final (x, y, a, z) = box;
    for (var i = 0; i < a; i++) {
      next[y * w + x + i] |= 1;
      next[(y + z) * w + x + i] |= 1;
    }
    for (var j = 0; j < z; j++) {
      next[(y + j) * w + x] |= 2;
      next[(y + j) * w + x + a] |= 2;
    }
    return WorldState(cells: next);
  }

  /// Один и тот же ответ, даже если связи внутри области стоят по-разному.
  bool alike(LoopBoard b, WorldState x, WorldState y) {
    final p = KnotCase(this, b, x.cells), q = KnotCase(this, b, y.cells);
    for (var c = 0; c < b.grid.size; c++) {
      if (p.star(c) != q.star(c)) return false;
      if (fill == KnotFill.regions
          ? p.owner[c] != q.owner[c]
          : p.mask[c] != q.mask[c]) {
        return false;
      }
    }
    return true;
  }

  /// Связи ответа по порядку, в котором их ведут.
  List<(int, int)> _drawing(LoopBoard b) {
    final goal = answer(b).cells, left = <(int, int)>{};
    for (var c = 0; c < goal.length; c++) {
      for (final (i, way) in const [0, 1, 4, 5].indexed) {
        if (goal[c] >> i & 1 == 1) left.add((c, way));
      }
    }
    final out = <(int, int)>[];
    var at = -1;
    while (left.isNotEmpty) {
      (int, int)? next;
      if (at >= 0 && fill != KnotFill.walls) {
        for (final (c, way) in left) {
          final n = knotStep(this, b.grid, c, way);
          if (c == at || n == at) {
            next = (c, way);
            at = c == at ? n : c;
            break;
          }
        }
      }
      if (next == null) {
        next = left.first;
        at = knotStep(this, b.grid, next.$1, next.$2);
      }
      left.remove(next);
      out.add(next);
    }
    return out;
  }

  WorldState _joined(LoopBoard b, WorldState s, (int, int) link) {
    final next = [...s.cells];
    knotLink(this, b.grid, next, link.$1, link.$2, true);
    return WorldState(cells: next);
  }

  @override
  List<WorldState Function(WorldState)> steps(LoopBoard b) {
    final goal = answer(b).cells;
    return [
      if (marked)
        for (var c = 0; c < goal.length; c++)
          if (goal[c] >> 4 & 1 == 1) (s) => s.withCell(c, s.cells[c] | 16),
      if (fill == KnotFill.regions)
        for (final r in _goal(b).regions)
          if (r.length > 1) (s) => _whole(b, s, r),
      if (fill == KnotFill.boxes)
        for (final box in _goal(b).boxes!) (s) => _framed(b, s, box),
      if (fill != KnotFill.regions && fill != KnotFill.boxes)
        for (final link in _drawing(b)) (s) => _joined(b, s, link),
    ];
  }

  @override
  WorldState hint(LoopBoard b, WorldState s) {
    final goal = answer(b).cells;
    for (var c = 0; c < goal.length; c++) {
      if ((goal[c] ^ s.cells[c]) & 16 == 0) continue;
      final next = [...s.cells];
      if (goal[c] & 16 != 0 && this != starBuilder) {
        knotFree(this, b.grid, next, c);
      }
      next[c] ^= 16;
      return WorldState(cells: next);
    }
    if (fill == KnotFill.regions) {
      for (final r in _goal(b).regions) {
        final next = _whole(b, s, r);
        if (!next.same(s)) return next;
      }
      return s;
    }
    for (var c = 0; c < goal.length; c++) {
      final extra = s.cells[c] & ~goal[c] & 15;
      if (extra != 0) return s.withCell(c, s.cells[c] & ~(extra & -extra));
    }
    if (fill == KnotFill.boxes) {
      for (final box in _goal(b).boxes!) {
        final next = _framed(b, s, box);
        if (!next.same(s)) return next;
      }
      return s;
    }
    final order = _drawing(b);
    bool has((int, int) link) =>
        knotLinked(this, b.grid, s.cells, link.$1, link.$2);
    final have = order.indexWhere(has);
    for (var i = 0; i < order.length; i++) {
      final link = order[((have < 0 ? 0 : have) + i) % order.length];
      if (!has(link)) return _joined(b, s, link);
    }
    return s;
  }
}
