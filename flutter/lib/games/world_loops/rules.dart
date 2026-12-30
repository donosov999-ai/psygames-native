import 'mode.dart';
import 'model.dart';

/// Режимы, у которых ход один и тот же: провести замкнутую линию.
/// Номер WW — строка ведомости PSYGAMES_WORLD_SPATIAL_77.
enum LoopRule with LineMode implements WorldMode {
  castleWall('WW-002', 'castle-wall', 'CastleWall'),
  yajilin('WW-031', 'yajilin', 'Yajilin'),
  regionalYajilin('WW-233', 'regional-yajilin', 'RegionalYajilin'),
  invisibleYajilin('WW-147', 'invisible-yajilin', 'InvisibleYajilin'),
  balanceLoop('WW-045', 'balance-loop', 'BalanceLoop'),
  countryRoad('WW-068', 'country-road', 'CountryRoad'),
  crossingMasyu('WW-073', 'crossing-masyu', 'CrossingMasyu'),
  fullLoops('WW-118', 'full-loops', 'FullLoops'),
  geminiLoop('WW-122', 'gemini-loop', 'GeminiLoop'),
  kropkiLoop('WW-159', 'kropki-loop', 'KropkiLoop'),
  maxiLoop('WW-182', 'maxi-loop', 'MaxiLoop'),
  maxiMasyu('WW-183', 'maxi-masyu', 'MaxiMasyu'),
  midLoop('WW-187', 'mid-loop', 'MidLoop'),
  railPool('WW-232', 'rail-pool', 'RailPool'),
  simpleLoop('WW-251', 'simple-loop', 'SimpleLoop'),
  sutunaLoop('WW-268', 'sutuna-loop', 'SutunaLoop'),
  symmetryLoop('WW-269', 'symmetry-loop', 'SymmetryLoop'),
  equalSegments('WW-105', 'equal-segments', 'EqualSegments'),
  geradeweg('WW-125', 'geradeweg', 'Geradeweg'),
  transporter('WW-284', 'transporter', 'Transporter'),
  traitorLoops('WW-029', 'traitor-loops', 'TraitorLoops'),
  adjacentWalk('WW-034', 'adjacent-walk', 'AdjacentWalk'),
  energyWalk('WW-104', 'energy-walk', 'EnergyWalk'),
  fireWalk('WW-110', 'fire-walk', 'FireWalk'),
  iceWalk('WW-138', 'ice-walk', 'IceWalk'),
  matrixWalk('WW-181', 'matrix-walk', 'MatrixWalk'),
  miasmaWalk('WW-186', 'miasma-walk', 'MiasmaWalk'),
  morningWalk('WW-191', 'morning-walk', 'MorningWalk'),
  roboticWalk('WW-238', 'robotic-walk', 'RoboticWalk'),
  waterWalk('WW-291', 'water-walk', 'WaterWalk'),
  // По точкам: подсказки стоят в клетках между узлами.
  myopia('WW-017', 'myopia', 'Myopia'),
  loopMashup('WW-015', 'loop-mashup', 'LoopMashup'),
  invisibleSlitherlink('WW-145', 'invisible-slitherlink', 'InvisibleSlither'),
  singularSlitherlink('WW-257', 'singular-slitherlink', 'SingularSlither'),
  turningSlitherlink('WW-286', 'turning-slitherlink', 'TurningSlither'),
  // Подсказка меняет смысл, если клетка осталась снаружи.
  lineOfSight('WW-171', 'line-of-sight', 'LineOfSight'),
  polygraph('WW-219', 'polygraph', 'Polygraph'),
  sheepWolf('WW-248', 'sheep-and-wolf', 'SheepWolf');

  const LoopRule(this.ww, this.slug, this._key);

  @override
  final String ww, slug;
  final String _key;
  @override
  String get route => '/games/world-$slug';
  @override
  String get gameId => 'world_${slug.replaceAll('-', '_')}';
  @override
  String get titleKey => 'worldLoop$_key';
  @override
  String get ruleKey => 'worldLoop${_key}Rules';

  @override
  bool ready(LoopBoard b, int edges) => traces(b, edges).isNotEmpty;
  @override
  bool solved(LoopBoard b, int edges) => solve(b, edges) != null;
  @override
  List<int> broken(LoopBoard b, int edges) {
    final t = traces(b, edges).firstOrNull;
    return t == null ? const [] : _brokenAt(b, t);
  }

  /// Участки по порядку обхода петли.
  @override
  List<int> drawing(LoopBoard b) {
    final t = traces(b, b.solution).first;
    return [
      for (var i = 0; i < t.length; i++)
        1 << b.grid.between(t.order[i], t.order[(i + 1) % t.length]),
    ];
  }

  @override
  bool get dots => index >= myopia.index;
  bool get walk => index >= adjacentWalk.index && index <= waterWalk.index;
  bool get bends => this == fireWalk;

  /// Петля обязана пройти каждую доступную клетку.
  bool get coversAll => const {
    fullLoops,
    kropkiLoop,
    maxiLoop,
    maxiMasyu,
    railPool,
    simpleLoop,
    sutunaLoop,
    midLoop,
    symmetryLoop,
    equalSegments,
  }.contains(this);

  /// Клетки вне петли считаются закрашенными и не соседствуют сторонами.
  bool get shades =>
      const {yajilin, regionalYajilin, invisibleYajilin}.contains(this);

  Set<int> crossings(LoopBoard board) =>
      const {crossingMasyu, energyWalk, fireWalk, iceWalk}.contains(this)
      ? board.shaded
      : const {};

  Iterable<LoopTrace> traces(LoopBoard board, int edges) =>
      LoopTrace.all(board.grid, edges, cross: crossings(board), bend: bends);

  /// Петля, выполняющая все условия, или null.
  LoopTrace? solve(LoopBoard board, int edges) => traces(board, edges)
      .where(
        (t) =>
            baseOk(board, t) && board.clues.every((c) => clueOk(board, t, c)),
      )
      .firstOrNull;

  /// Условия самой механики, без отдельных подсказок.
  bool baseOk(LoopBoard b, LoopTrace t) {
    if (b.blocked.any(t.visits)) return false;
    if (coversAll) {
      for (var c = 0; c < b.grid.size; c++) {
        if (!t.visits(c) && !b.blocked.contains(c)) return false;
      }
    }
    if (shades && !_shadedApart(b, t)) return false;
    if (walk) return _walkOk(this, b, t);
    return switch (this) {
      invisibleYajilin => _invisibleYajilin(b, t),
      countryRoad => _countryOk(b, t),
      crossingMasyu => b.shaded.every((c) => t.mask[c] == 0 || t.mask[c] == 15),
      geminiLoop => _geminiOk(b, t),
      sutunaLoop => _wordsOk(b, t),
      transporter => _transportOk(b, t),
      traitorLoops => traitorHolds(b, t).where((ok) => ok).length == 3,
      invisibleSlitherlink => _hasPermutation(b.grid, (c) => !t.visits(c)),
      singularSlitherlink => _singularOk(b, t),
      _ => true,
    };
  }

  bool clueOk(LoopBoard b, LoopTrace t, LoopClue c) {
    final g = b.grid;
    int step() => t.order.indexOf(c.at);
    switch (c.kind) {
      case 'in' || 'out' || 'any': // Стена замка.
        if (c.kind != 'any' && _inside(g, t, c.at) != (c.kind == 'in')) {
          return false;
        }
        return c.n < 0 || _lengthAlong(g, t, c.at, sideOf(c.text)) == c.n;
      case 'yaj':
        if (this == invisibleYajilin) return true; // Считается вместе.
        return _shadedAlong(b, t, c) == c.n;
      case 'bal' || 'unb':
        final i = step();
        if (i < 0) return false;
        final a = t.ahead(i), z = t.behind(i);
        return (a == z) == (c.kind == 'bal') && (c.n < 0 || a + z == c.n);
      case 'ger':
        final i = step();
        if (i < 0) return false;
        final a = t.ahead(i), z = t.behind(i);
        return t.turnAt(i) ? a == c.n && z == c.n : a + z == c.n;
      case 'mw':
        final i = step();
        return i >= 0 &&
            !t.turnAt(i) &&
            (t.turnAt((i + 1) % t.length) ||
                t.turnAt((i + t.length - 1) % t.length));
      case 'mb':
        final i = step();
        return i >= 0 &&
            t.turnAt(i) &&
            !t.turnAt((i + 1) % t.length) &&
            !t.turnAt((i + t.length - 1) % t.length);
      case 'mid':
        final i = step();
        return i >= 0 && !t.turnAt(i) && t.ahead(i) == t.behind(i);
      case 'kw' || 'kb': // Точка на границе двух клеток.
        final (a, z) = g.ends(c.at);
        if (t.edges >> c.at & 1 == 0) return false;
        final i = t.order.indexOf(a);
        final forward = t.order[(i + 1) % t.length] == z;
        final j = t.order.indexOf(z);
        // Клетки по обе стороны точки, включая клетку поворота.
        final first = 1 + (forward ? _run(t, i, -1) : _run(t, i, 1));
        final second = 1 + (forward ? _run(t, j, 1) : _run(t, j, -1));
        return c.kind == 'kw'
            ? (first - second).abs() == 1
            : first == 2 * second || second == 2 * first;
      case 'cnt':
        return _region(b, c.at).where(t.visits).length == c.n;
      case 'shd':
        return _region(b, c.at).where((x) => !t.visits(x)).length == c.n;
      case 'run':
        final runs = _regionRuns(t, _region(b, c.at).toSet());
        return runs.isNotEmpty && runs.reduce((a, z) => a > z ? a : z) == c.n;
      case 'eq':
        final runs = _regionRuns(t, _region(b, c.at).toSet());
        return runs.isNotEmpty &&
            runs.toSet().length == 1 &&
            (c.n < 0 || runs.first == c.n);
      case 'rail':
        final want = c.text.split('.').where((s) => s != '?').map(int.parse);
        final have = railLengths(t, _region(b, c.at).toSet());
        return have.length == c.text.split('.').length &&
            want.every(have.contains);
      case 'sym':
        return _symmetric(g, t, _region(b, c.at), c.n);
      case 'num':
        if (!t.visits(c.at)) return false;
        return loopSections(b, t)
            .where((s) => !s.shaded && s.cells.contains(c.at))
            .every((s) => s.cells.length == c.n);
      case 'sl':
        return faceEdges(g, t.edges, c.at) == c.n;
      case 'tn':
        return faceNodes(
              g,
              c.at,
            ).where((x) => t.visits(x) && !isStraight(t.mask[x])).length ==
            c.n;
      case 'my':
        return faceArrows(g, t.edges, c.at) == c.text;
      case 'xmy':
        return faceArrows(
              g,
              t.edges,
              c.at,
              farthest: !faceInside(g, t.edges, c.at),
            ) ==
            c.text;
      case 'xln':
        final first = firstSegment(g, t.edges, c.at, sideOf(c.text));
        if (first < 0) return false;
        return faceInside(g, t.edges, c.at)
            ? first == c.n
            : (first - c.n).abs() == 1;
      case 'xpl':
        final used = faceEdges(g, t.edges, c.at);
        return (faceInside(g, t.edges, c.at) ? used : 4 - used) == c.n;
      case 'xpc':
        return _parallelOk(g, t.edges, c);
      case 'fin' || 'fout':
        return faceInside(g, t.edges, c.at) == (c.kind == 'fin');
    }
    // Буквы, круги предателя, грузы: проверены вместе в baseOk.
    return true;
  }

  /// Номера подсказок, которым линия противоречит: их подсвечивает поле.
  List<int> _brokenAt(LoopBoard b, LoopTrace t) => [
    for (var i = 0; i < b.clues.length; i++)
      if (!clueOk(b, t, b.clues[i])) i,
  ];
}

int _run(LoopTrace t, int i, int way) =>
    t.turnAt(i) ? 0 : (way > 0 ? t.ahead(i) : t.behind(i));

List<int> _region(LoopBoard b, int at) => b.regionCells[b.regions[at]]!;

bool _inside(LoopGrid g, LoopTrace t, int cell) {
  // Луч вправо чуть ниже центра клетки: считаем вертикальные участки.
  var crossed = 0;
  for (final x in g.ray(cell, loopRight)) {
    if (t.mask[x] & loopDown != 0) crossed++;
  }
  return crossed.isOdd;
}

int _lengthAlong(LoopGrid g, LoopTrace t, int cell, int side) {
  var length = 0;
  for (final x in g.ray(cell, side)) {
    // Участок к следующей клетке того же луча.
    if (t.mask[x] & side != 0 && g.step(x, side) >= 0) length++;
  }
  return length;
}

int _shadedAlong(LoopBoard b, LoopTrace t, LoopClue c, [Set<int>? hidden]) => b
    .grid
    .ray(c.at, sideOf(c.text))
    .where(
      (x) =>
          !t.visits(x) &&
          !b.blocked.contains(x) &&
          !(hidden?.contains(x) ?? false),
    )
    .length;

bool _shadedApart(LoopBoard b, LoopTrace t) {
  bool shaded(int c) => !t.visits(c) && !b.blocked.contains(c);
  for (var c = 0; c < b.grid.size; c++) {
    if (!shaded(c)) continue;
    final right = b.grid.step(c, loopRight), down = b.grid.step(c, loopDown);
    if (right >= 0 && shaded(right) || down >= 0 && shaded(down)) return false;
  }
  return true;
}

/// По одной клетке в каждой строке и каждом столбце среди [allowed].
Iterable<Set<int>> _permutations(
  LoopGrid g,
  bool Function(int cell) allowed,
) sync* {
  if (g.w != g.h) return;
  final picked = <int>[];
  Iterable<Set<int>> place(int row, int used) sync* {
    if (row == g.h) {
      yield picked.toSet();
      return;
    }
    for (var col = 0; col < g.w; col++) {
      final cell = row * g.w + col;
      if (used >> col & 1 == 1 || !allowed(cell)) continue;
      picked.add(cell);
      yield* place(row + 1, used | 1 << col);
      picked.removeLast();
    }
  }

  yield* place(0, 0);
}

bool _hasPermutation(LoopGrid g, bool Function(int cell) allowed) =>
    _permutations(g, allowed).isNotEmpty;

bool _invisibleYajilin(LoopBoard b, LoopTrace t) => _permutations(
  b.grid,
  (c) => !t.visits(c) && !b.blocked.contains(c),
).any((hidden) => b.clues.every((c) => _shadedAlong(b, t, c, hidden) == c.n));

bool _countryOk(LoopBoard b, LoopTrace t) {
  if (!regionsOnce(b, t.edges)) return false;
  for (var c = 0; c < b.grid.size; c++) {
    if (t.visits(c)) continue;
    for (final side in const [loopRight, loopDown]) {
      final next = b.grid.step(c, side);
      if (next >= 0 && !t.visits(next) && b.regions[c] != b.regions[next]) {
        return false;
      }
    }
  }
  return true;
}

bool _geminiOk(LoopBoard b, LoopTrace t) {
  final shape = <String, int>{};
  for (final c in b.clues) {
    if (c.kind != 'let') continue;
    if ((shape[c.text] ??= t.mask[c.at]) != t.mask[c.at]) return false;
  }
  return shape.values.toSet().length == shape.length;
}

/// Наборы знаков читаются вдоль петли в одну сторону и в данном порядке.
bool _wordsOk(LoopBoard b, LoopTrace t) {
  final mark = <int, String>{
    for (final c in b.clues)
      if (c.kind == 'chr') c.at: c.text,
  };
  final met = [for (final cell in t.order) ?mark[cell]].join();
  final want = b.words.join();
  if (met.length != want.length) return false;
  final back = met.split('').reversed.join();
  return (met + met).contains(want) || (back + back).contains(want);
}

bool _transportOk(LoopBoard b, LoopTrace t) {
  final at = {for (final c in b.clues) c.at: c};
  if (b.clues.any((c) => !t.visits(c.at))) return false;
  final start = b.clues.firstWhere((c) => c.kind == 'start').at;
  final zero = t.order.indexOf(start);
  bool drive(int way) {
    final load = <String, int>{};
    final waiting = <String, int>{};
    for (final c in b.clues) {
      if (c.kind == 'obj') waiting[c.text] = (waiting[c.text] ?? 0) + 1;
    }
    for (var i = 0; i < t.length; i++) {
      final cell = t.order[(zero + way * i) % t.length];
      final c = at[cell];
      if (c == null) continue;
      if (c.kind == 'obj') {
        waiting[c.text] = waiting[c.text]! - 1;
        load[c.text] = (load[c.text] ?? 0) + c.n;
        if (load.values.fold(0, (a, z) => a + z) > b.number) return false;
      } else if (c.kind == 'dst') {
        // Место назначения встречается один раз: весь его груз уже в кузове.
        if ((waiting[c.text] ?? 0) > 0) return false;
        load.remove(c.text);
      }
    }
    return load.isEmpty;
  }

  return drive(1) || drive(-1);
}

/// Четыре правила «предателя» в порядке подписи на поле.
List<bool> traitorHolds(LoopBoard b, LoopTrace t) {
  final circles = {
    for (final c in b.clues)
      if (c.kind == 'w' || c.kind == 'b') c.at: c.kind,
  };
  if (circles.keys.any((c) => !t.visits(c))) return const [];
  final covers = [
    for (var c = 0; c < b.grid.size; c++)
      if (!b.blocked.contains(c)) c,
  ].every(t.visits);
  final bends = circles.entries.every(
    (e) => isStraight(t.mask[e.key]) == (e.value == 'w'),
  );
  final met = [for (final cell in t.order) ?circles[cell]];
  var alternates = true;
  for (var i = 0; i < met.length; i++) {
    if (met[i] == met[(i + 1) % met.length]) alternates = false;
  }
  final counts = b.clues.where((c) => c.kind == 'near').every((c) {
    final x = c.at % b.grid.w, y = c.at ~/ b.grid.w;
    var turns = 0;
    for (var cell = 0; cell < b.grid.size; cell++) {
      if ((cell % b.grid.w - x).abs() <= 1 &&
          (cell ~/ b.grid.w - y).abs() <= 1 &&
          t.visits(cell) &&
          !isStraight(t.mask[cell])) {
        turns++;
      }
    }
    return turns == c.n;
  });
  return [covers, bends, alternates, counts];
}

typedef LoopSection = ({bool shaded, List<int> cells, bool whole});

/// Участки петли между сменами покрытия. Если покрытие не меняется, участок
/// один и концов у него нет ([LoopSection.whole]).
List<LoopSection> loopSections(LoopBoard b, LoopTrace t) {
  bool shaded(int i) => b.shaded.contains(t.order[i % t.length]);
  var first = -1;
  for (var i = 0; i < t.length; i++) {
    if (shaded(i) != shaded(i + t.length - 1)) {
      first = i;
      break;
    }
  }
  if (first < 0) {
    return [(shaded: shaded(0), cells: t.order, whole: true)];
  }
  final found = <LoopSection>[];
  for (var i = 0; i < t.length; i++) {
    final at = first + i;
    if (i == 0 || shaded(at) != shaded(at - 1 + t.length)) {
      found.add((shaded: shaded(at), cells: [], whole: false));
    }
    found.last.cells.add(t.order[at % t.length]);
  }
  return found;
}

bool _walkOk(LoopRule rule, LoopBoard b, LoopTrace t) {
  if (rule != LoopRule.energyWalk &&
      !b.patches.every((patch) => patch.any(t.visits))) {
    return false;
  }
  final sections = loopSections(b, t);
  final n = sections.length;
  Iterable<(LoopSection, LoopSection)> pairs() sync* {
    if (n < 2) return;
    for (var i = 0; i < n; i++) {
      yield (sections[i], sections[(i + 1) % n]);
    }
  }

  switch (rule) {
    case LoopRule.adjacentWalk:
      return pairs().every(
        (p) => (p.$1.cells.length - p.$2.cells.length).abs() <= 1,
      );
    case LoopRule.morningWalk:
      return pairs().every((p) => p.$1.cells.length != p.$2.cells.length);
    case LoopRule.waterWalk:
      return sections.every((s) => !s.shaded || s.cells.length <= 2);
    case LoopRule.iceWalk:
      for (var i = 0; i < t.length; i++) {
        if (b.shaded.contains(t.order[i]) && t.turnAt(i)) return false;
      }
      return true;
    case LoopRule.fireWalk:
      for (var i = 0; i < t.length; i++) {
        if (b.shaded.contains(t.order[i]) && !t.turnAt(i)) return false;
      }
      return true;
    case LoopRule.energyWalk:
      if (!b.shaded.every((c) => t.mask[c] == 0 || t.mask[c] == 15)) {
        return false;
      }
      // Участок по земле не соединяет заряженную клетку с ней самой.
      for (var i = 0; i < n; i++) {
        if (sections[i].shaded || n < 2) continue;
        final before = sections[(i + n - 1) % n].cells.last;
        final after = sections[(i + 1) % n].cells.first;
        if (before == after) return false;
      }
      return true;
    case LoopRule.miasmaWalk:
      for (var i = 0; i < n; i++) {
        final s = sections[i];
        if (s.shaded) {
          if (s.cells.length > 1) return false;
          final before = sections[(i + n - 1) % n].cells.length;
          final after = sections[(i + 1) % n].cells.length;
          if (before == after) return false;
        } else if (n > 1 && !s.cells.any((c) => !isStraight(t.mask[c]))) {
          return false;
        }
      }
      return true;
    case LoopRule.roboticWalk:
      final bends = [
        for (var i = 0; i < t.length; i++)
          if (b.shaded.contains(t.order[i])) t.turnAt(i),
      ];
      for (var i = 0; i < bends.length && bends.length > 1; i++) {
        if (bends[i] == bends[(i + 1) % bends.length]) return false;
      }
      return true;
    case LoopRule.matrixWalk:
      final byShape = <String, String>{};
      for (final patch in b.patches) {
        final lengths = [
          for (final s in sections)
            if (s.shaded && patch.contains(s.cells.first)) s.cells.length,
        ]..sort();
        final key = patchShape(b.grid, patch);
        if ((byShape[key] ??= '$lengths') != '$lengths') return false;
      }
      return true;
    default:
      return true;
  }
}

String patchShape(LoopGrid g, List<int> patch) {
  final left = patch.map((c) => c % g.w).reduce((a, b) => a < b ? a : b);
  final top = patch.map((c) => c ~/ g.w).reduce((a, b) => a < b ? a : b);
  return [for (final c in patch) '${c % g.w - left}.${c ~/ g.w - top}']
      .join(' ');
}

/// Сколько клеток области петля проходит за каждое посещение.
List<int> _regionRuns(LoopTrace t, Set<int> region) {
  final inside = [for (final cell in t.order) region.contains(cell)];
  final first = inside.indexOf(false);
  if (first < 0) return [t.length];
  final runs = <int>[];
  for (var i = 1; i <= t.length; i++) {
    final now = inside[(first + i) % t.length];
    if (!now) continue;
    if (!inside[(first + i - 1) % t.length]) runs.add(0);
    runs.last++;
  }
  return runs;
}

/// Различные длины прямых участков (в рёбрах), задевающих область.
Set<int> railLengths(LoopTrace t, Set<int> region) {
  final lengths = <int>{};
  for (var i = 0; i < t.length; i++) {
    if (!region.contains(t.order[i])) continue;
    if (t.turnAt(i)) {
      lengths
        ..add(t.ahead(i))
        ..add(t.behind(i));
    } else {
      lengths.add(t.ahead(i) + t.behind(i));
    }
  }
  return lengths;
}

/// [center] — удвоенные координаты: `y * 100 + x`.
bool _symmetric(LoopGrid g, LoopTrace t, List<int> region, int center) {
  final cx = center % 100, cy = center ~/ 100;
  for (final cell in region) {
    final x = cx - cell % g.w, y = cy - cell ~/ g.w;
    final twin = y * g.w + x;
    final m = t.mask[cell];
    final turned = m >> 2 | (m & 3) << 2;
    if (t.mask[twin] != turned) return false;
  }
  return true;
}

// ---- Клетки между точками ----

int faceCount(LoopGrid g) => (g.w - 1) * (g.h - 1);
int faceNode(LoopGrid g, int face) =>
    face ~/ (g.w - 1) * g.w + face % (g.w - 1);
List<int> faceNodes(LoopGrid g, int face) {
  final a = faceNode(g, face);
  return [a, a + 1, a + g.w, a + g.w + 1];
}

/// Верхнее, правое, нижнее и левое ребро клетки.
List<int> faceSides(LoopGrid g, int face) {
  final a = faceNode(g, face);
  return [
    g.rightEdge(a),
    g.downEdge(a + 1),
    g.rightEdge(a + g.w),
    g.downEdge(a),
  ];
}

int faceEdges(LoopGrid g, int edges, int face) =>
    faceSides(g, face).where((e) => edges >> e & 1 == 1).length;

bool faceInside(LoopGrid g, int edges, int face) {
  final row = face ~/ (g.w - 1);
  var crossed = 0;
  for (var col = face % (g.w - 1) + 1; col < g.w; col++) {
    if (edges >> g.downEdge(row * g.w + col) & 1 == 1) crossed++;
  }
  return crossed.isOdd;
}

/// Расстояния до участков петли, поперечных лучу из клетки, по порядку.
List<int> _hits(LoopGrid g, int edges, int face, int side) {
  final row = face ~/ (g.w - 1), col = face % (g.w - 1);
  final hits = <int>[];
  switch (side) {
    case loopUp:
      for (var y = row; y >= 0; y--) {
        if (edges >> g.rightEdge(y * g.w + col) & 1 == 1) hits.add(row - y);
      }
    case loopDown:
      for (var y = row + 1; y < g.h; y++) {
        if (edges >> g.rightEdge(y * g.w + col) & 1 == 1) hits.add(y - row - 1);
      }
    case loopLeft:
      for (var x = col; x >= 0; x--) {
        if (edges >> g.downEdge(row * g.w + x) & 1 == 1) hits.add(col - x);
      }
    default:
      for (var x = col + 1; x < g.w; x++) {
        if (edges >> g.downEdge(row * g.w + x) & 1 == 1) hits.add(x - col - 1);
      }
  }
  return hits;
}

/// Стороны, где петля ближе всего (или дальше всего): подмножество `urdl`.
String faceArrows(LoopGrid g, int edges, int face, {bool farthest = false}) {
  final near = <String, int>{};
  for (final arrow in const ['u', 'r', 'd', 'l']) {
    final hits = _hits(g, edges, face, sideOf(arrow));
    if (hits.isNotEmpty) near[arrow] = farthest ? hits.last : hits.first;
  }
  if (near.isEmpty) return '';
  final best = near.values.reduce((a, b) => (farthest ? a > b : a < b) ? a : b);
  return [
    for (final e in near.entries)
      if (e.value == best) e.key,
  ].join();
}

/// Длина первого встречного участка или -1, если петли на луче нет.
int firstSegment(LoopGrid g, int edges, int face, int side) {
  final hits = _hits(g, edges, face, side);
  if (hits.isEmpty) return -1;
  final row = face ~/ (g.w - 1), col = face % (g.w - 1);
  final vertical = side == loopLeft || side == loopRight;
  final at = switch (side) {
    loopUp => (col, row - hits.first),
    loopDown => (col, row + 1 + hits.first),
    loopLeft => (col - hits.first, row),
    _ => (col + 1 + hits.first, row),
  };
  bool used(int x, int y) {
    if (x < 0 || y < 0) return false;
    if (vertical) {
      return y < g.h - 1 && edges >> g.downEdge(y * g.w + x) & 1 == 1;
    }
    return x < g.w - 1 && edges >> g.rightEdge(y * g.w + x) & 1 == 1;
  }

  // Прямой участок тянется, пока линия не повернёт: соседние рёбра одной
  // прямой в непересекающейся петле всегда продолжают друг друга.
  var length = 1;
  for (final way in const [-1, 1]) {
    var (x, y) = at;
    while (true) {
      vertical ? y += way : x += way;
      if (!used(x, y)) break;
      length++;
    }
  }
  return length;
}

/// Квадрат на ребре: свободные рёбра вдоль него в обе стороны до петли.
(int, int) parallelGaps(LoopGrid g, int edges, int edge) {
  final (a, b) = g.ends(edge);
  final horizontal = b - a == 1;
  int gaps(int way) {
    var free = 0;
    var x = a % g.w, y = a ~/ g.w;
    while (true) {
      horizontal ? y += way : x += way;
      if (x < 0 || y < 0 || x >= g.w || y >= g.h) return free;
      final cell = y * g.w + x;
      final next = horizontal ? g.rightEdge(cell) : g.downEdge(cell);
      if (edges >> next & 1 == 1) return free;
      free++;
    }
  }

  return (gaps(-1), gaps(1));
}

bool edgeInside(LoopGrid g, int edges, int edge) {
  final (a, b) = g.ends(edge);
  final x = a % g.w, y = a ~/ g.w;
  // Любая из двух клеток у ребра: линия по нему не идёт, сторона общая.
  if (b - a == 1) {
    final row = y < g.h - 1 ? y : y - 1;
    return faceInside(g, edges, row * (g.w - 1) + x);
  }
  final col = x < g.w - 1 ? x : x - 1;
  return faceInside(g, edges, y * (g.w - 1) + col);
}

bool _parallelOk(LoopGrid g, int edges, LoopClue c) {
  if (edges >> c.at & 1 == 1) return false;
  final (a, b) = parallelGaps(g, edges, c.at);
  if ((a == b) != edgeInside(g, edges, c.at)) return false;
  return c.n < 0 || a + b == c.n;
}

bool _singularOk(LoopBoard b, LoopTrace t) {
  final given = {for (final c in b.clues) c.at};
  for (var f = 0; f < faceCount(b.grid); f++) {
    if ((faceEdges(b.grid, t.edges, f) == b.number) != given.contains(f)) {
      return false;
    }
  }
  return true;
}

/// Линия входит в каждую область и выходит из неё ровно по одному разу.
bool regionsOnce(LoopBoard b, int edges) {
  final borders = <String, int>{for (final r in b.regionCells.keys) r: 0};
  for (var rest = edges; rest != 0; rest &= rest - 1) {
    final (a, z) = b.grid.ends((rest & -rest).bitLength - 1);
    if (b.regions[a] == b.regions[z]) continue;
    borders[b.regions[a]] = borders[b.regions[a]]! + 1;
    borders[b.regions[z]] = borders[b.regions[z]]! + 1;
  }
  return borders.values.every((n) => n == 2);
}
