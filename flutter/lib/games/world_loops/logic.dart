import 'mode.dart';
import 'model.dart';

part 'logic_conditions.dart';

/// Чем заполняют поле: закраска, два вида фишек или числа.
enum LogicFill { shade, stones, digits }

/// Логика на клетках для хаба «Судоку»: закраска и числа в областях.
/// Правило записано один раз, в [LogicJudge]: по нему играет экран, строит
/// доски генератор и доказывается единственность ответа.
enum LogicRule implements WorldMode {
  yinYang('WW-032', 'yin-yang', 'YinYang', LogicFill.stones),
  tapa('WW-027', 'tapa', 'Tapa', LogicFill.shade),
  heyawake('WW-008', 'heyawake', 'Heyawake', LogicFill.shade),
  kurotto('WW-014', 'kurotto', 'Kurotto', LogicFill.shade),
  physarum('WW-020', 'physarum', 'Physarum', LogicFill.shade),
  cave('WW-058', 'cave', 'Cave', LogicFill.shade),
  coral('WW-066', 'coral', 'Coral', LogicFill.shade),
  islandNations('WW-148', 'island-nations', 'IslandNations', LogicFill.shade),
  islands('WW-149', 'islands', 'Islands', LogicFill.shade),
  litsSize('WW-174', 'lits-size', 'LitsSize', LogicFill.shade),
  creek('WW-070', 'creek', 'Creek', LogicFill.shade),
  streams('WW-072', 'cross-the-streams', 'Streams', LogicFill.shade),
  lakes('WW-164', 'lakes', 'Lakes', LogicFill.shade),
  oasis('WW-200', 'oasis', 'Oasis', LogicFill.shade),
  futari('WW-119', 'futari', 'Futari', LogicFill.shade),
  noFour('WW-019', 'no-four', 'NoFour', LogicFill.stones),
  stars('WW-024', 'two-stars', 'Stars', LogicFill.shade),
  ripple('WW-022', 'ripple-effect', 'Ripple', LogicFill.digits),
  suguru('WW-025', 'suguru', 'Suguru', LogicFill.digits),
  neighbours('WW-077', 'different-neighbours', 'Neighbours', LogicFill.digits),
  sukoro('WW-026', 'sukoro', 'Sukoro', LogicFill.digits),
  doppelblock('WW-006', 'doppelblock', 'Doppelblock', LogicFill.digits),
  nemo('WW-018', 'nemo', 'Nemo', LogicFill.digits),
  aqre('WW-038', 'aqre', 'Aqre', LogicFill.shade),
  lits('WW-173', 'lits', 'Lits', LogicFill.shade),
  singularCave('WW-254', 'singular-cave', 'SingularCave', LogicFill.shade),
  mochikoro('WW-190', 'mochikoro', 'Mochikoro', LogicFill.shade),
  squareChain('WW-263', 'square-chain', 'SquareChain', LogicFill.shade),
  pavement('WW-069', 'crazy-pavement', 'Pavement', LogicFill.shade),
  archipelago('WW-184', 'maximal-archipelago', 'Archipelago', LogicFill.shade),
  quietHitori('WW-197', 'quiet-hitori', 'QuietHitori', LogicFill.shade),
  knapp('WW-156', 'tapa-off-by-one', 'Knapp', LogicFill.shade),
  elimination('WW-103', 'tapa-one-extra', 'Elimination', LogicFill.shade),
  noSquares('WW-196', 'tapa-no-squares', 'NoSquares', LogicFill.shade),
  pata('WW-205', 'pata', 'Pata', LogicFill.shade),
  whitePento('WW-292', 'tapa-white-fives', 'WhitePento', LogicFill.shade),
  tapaIslands('WW-273', 'tapa-islands', 'TapaIslands', LogicFill.shade),
  tapaPossible('WW-275', 'tapa-possible', 'TapaPossible', LogicFill.shade),
  falseTapa('WW-280', 'tapa-all-false', 'FalseTapa', LogicFill.shade),
  arrowsTapa('WW-043', 'tapa-arrows', 'ArrowsTapa', LogicFill.shade),
  totalAkari('WW-279', 'total-akari', 'TotalAkari', LogicFill.shade),
  singularAkari('WW-252', 'singular-akari', 'SingularAkari', LogicFill.shade),
  lighthouses('WW-170', 'lighthouses', 'Lighthouses', LogicFill.shade),
  dosun('WW-083', 'dosun-fuwari', 'Dosun', LogicFill.stones),
  go('WW-126', 'go-stones', 'Go', LogicFill.stones),
  xSandwich('WW-297', 'x-sandwich', 'XSandwich', LogicFill.digits),
  singularTowers('WW-256', 'singular-skyscrapers', 'SingularTowers', LogicFill.digits),
  pointNumbers('WW-216', 'point-to-numbers', 'PointNumbers', LogicFill.digits);

  const LogicRule(this.ww, this.slug, this._key, this.fill);
  @override
  final String ww, slug;
  final String _key;
  final LogicFill fill;

  @override
  String get route => '/games/world-$slug';
  @override
  String get gameId => 'world_${slug.replaceAll('-', '_')}';
  @override
  String get titleKey => 'worldLogic$_key';
  @override
  String get ruleKey => 'worldLogic${_key}Rules';
  @override
  bool get dots => false;
  @override
  WorldInk get ink => switch (fill) {
    LogicFill.shade => WorldInk.shade,
    LogicFill.stones => WorldInk.stones,
    LogicFill.digits => WorldInk.numbers,
  };
  @override
  String get cueKey => switch (this) {
    stars => 'worldLogicCueStar',
    noFour || yinYang || go || dosun => 'worldLogicCueStone',
    totalAkari || singularAkari => 'worldLogicCueLamp',
    lighthouses => 'worldLogicCueShip',
    pavement => 'worldLogicCuePave',
    neighbours => 'worldLogicCueArea',
    doppelblock || nemo => 'worldLogicCueBlock',
    _ when fill == LogicFill.digits => 'worldCellCueNumber',
    _ => 'worldLogicCueShade',
  };

  /// Верхняя строка и левый столбец отданы подсказкам, играют в остальных.
  bool get header => const {
    coral, streams, doppelblock, pavement, archipelago, xSandwich, //
  }.contains(this);

  /// Подсказки стоят со всех четырёх сторон.
  bool get frame => this == singularTowers;

  /// Стена «Тапы» одна и та же, меняется лишь чтение подсказки.
  bool get wall => const {
    tapa, knapp, elimination, noSquares, pata, whitePento, tapaIslands, //
    tapaPossible, falseTapa, arrowsTapa,
  }.contains(this);

  /// На клетки ставят предмет, а не закрашивают их.
  bool get pieces => const {
    stars, totalAkari, singularAkari, lighthouses, //
  }.contains(this);
  bool get lamps => this == totalAkari || this == singularAkari;

  /// Число написано на каждой клетке, поэтому клетку всё равно решают.
  bool get printed => this == futari || this == quietHitori;

  /// Код «здесь пусто» у готовой доски; 0 — пустых мест в ответе нет.
  int get blank => switch (this) {
    sukoro => 5,
    dosun => 3,
    pointNumbers => 9,
    _ => 0,
  };

  /// В строке ровно две чёрные клетки, их значение — на единицу больше
  /// наибольшего числа.
  bool get blocks => this == doppelblock || this == nemo;

  int side(LoopBoard b) => b.grid.w - (frame ? 2 : header ? 1 : 0);
  int black(LoopBoard b) => blocks ? side(b) - 1 : -1;

  /// Наибольшее значение клетки (у чисел — вместе с чёрной).
  int most(LoopBoard b, int cell) => switch (this) {
    ripple || suguru => b.regionCells[b.regions[cell]]!.length,
    neighbours || sukoro => 4,
    doppelblock || nemo || pointNumbers => side(b) - 2,
    xSandwich => side(b) ~/ 2,
    singularTowers => side(b),
    _ => 2,
  };

  /// Числа набирают на клавишах; у «Разных соседей» область меняют нажатием.
  bool get typed => fill == LogicFill.digits && this != neighbours;

  /// Клетки, которые меняются вместе с этой.
  List<int> together(LoopBoard b, int cell) =>
      this == neighbours || this == pavement && b.regions[cell] != '.'
      ? b.regionCells[b.regions[cell]]!
      : [cell];

  static final _judges = Expando<LogicJudge>();
  LogicJudge judge(LoopBoard b) => _judges[b] ??= LogicJudge(this, b);

  @override
  WorldState start(LoopBoard b) {
    final cells = List.filled(b.grid.size, 0);
    for (final c in b.clues) {
      if (c.kind == 'giv') {
        for (final x in together(b, c.at)) {
          cells[x] = c.n;
        }
      }
      // Число плазмодия и острова стоит на закрашенной клетке.
      if (c.kind == 'num' && (this == physarum || this == islands) ||
          c.kind == 'arr' && this == squareChain) {
        cells[c.at] = 1;
      }
    }
    return WorldState(cells: cells);
  }

  @override
  WorldState answer(LoopBoard b) =>
      WorldState(cells: b.words.first.split('.').map(int.parse).toList());

  bool fixed(LoopBoard b, int cell) =>
      b.blocked.contains(cell) || judge(b).fixed[cell];

  int _inked(List<int> v) =>
      v.where((x) => fill == LogicFill.shade ? x == 1 : x != 0).length;

  /// Доска доведена до конца, когда закрашено столько, сколько нужно, либо
  /// заполнены все клетки. Пустая при закраске значит «светлая».
  @override
  bool isReady(LoopBoard b, WorldState s) =>
      fill == LogicFill.shade || blank > 0
      ? _inked(s.cells) == _inked(answer(b).cells)
      : [
          for (var c = 0; c < b.grid.size; c++)
            if (!b.blocked.contains(c)) s.cells[c],
        ].every((v) => v != 0);

  /// Пустые клетки готовой доски получают своё значение.
  List<int> _whole(LoopBoard b, List<int> v) => switch (fill) {
    LogicFill.shade => [for (final x in v) x == 0 ? 2 : x],
    _ when blank > 0 => [for (final x in v) x == 0 ? blank : x],
    _ => v,
  };

  @override
  bool isSolved(LoopBoard b, WorldState s) =>
      isReady(b, s) && _kept(b, s) && judge(b).ok(_whole(b, s.cells));

  /// Данное заранее на месте, область целиком носит одно число.
  bool _kept(LoopBoard b, WorldState s) {
    final from = start(b).cells;
    for (var c = 0; c < b.grid.size; c++) {
      if (fixed(b, c) && s.cells[c] != from[c]) return false;
      if (s.cells[c] != s.cells[together(b, c).first]) return false;
    }
    return true;
  }

  LogicJudge _faults(LoopBoard b, WorldState s) =>
      judge(b)..explain(isReady(b, s) ? _whole(b, s.cells) : s.cells);

  @override
  List<int> brokenClues(LoopBoard b, WorldState s) =>
      (_faults(b, s).badClues.toList()..sort());
  @override
  Set<int> brokenCells(LoopBoard b, WorldState s) =>
      _faults(b, s).badCells.toSet();

  WorldState _put(LoopBoard b, WorldState s, int cell, int value) {
    var next = s;
    for (final c in together(b, cell)) {
      if (!fixed(b, c)) next = next.withCell(c, value);
    }
    return next;
  }

  @override
  (WorldState, bool)? drag(
    LoopBoard b,
    WorldState s,
    int from,
    int to,
    bool? draw,
  ) {
    if (fill == LogicFill.digits || pieces || this == dosun) return null;
    if (fill == LogicFill.stones) {
      // Палец тянет фишку той же стороны дальше.
      final value = s.cells[from] == 0 ? 1 : s.cells[from];
      return (_put(b, _put(b, s, from, value), to, value), true);
    }
    final paint = draw ?? s.cells[from] != 1;
    final value = paint ? 1 : 0;
    return (_put(b, _put(b, s, from, value), to, value), paint);
  }

  @override
  (WorldState, int?)? tap(LoopBoard b, WorldState s, int cell, int? picked) {
    if (b.blocked.contains(cell)) return (s, picked);
    if (fixed(b, cell)) return (s, null);
    final now = s.cells[cell];
    if (typed) {
      if (!blocks || picked != cell) return (s, cell);
      // Второе нажатие на выбранную клетку красит её или освобождает.
      final dark = black(b);
      return (_put(b, s, cell, now == dark ? 0 : dark), cell);
    }
    final top = fill == LogicFill.digits ? most(b, cell) : 2;
    return (_put(b, s, cell, now >= top ? 0 : now + 1), null);
  }

  @override
  List<WorldState Function(WorldState)> steps(LoopBoard b) {
    final want = answer(b).cells, from = start(b).cells;
    final done = <int>{};
    return [
      for (var c = 0; c < want.length; c++)
        if (want[c] != from[c] && !done.contains(c))
          () {
            done.addAll(together(b, c));
            return (WorldState s) => _put(b, s, c, want[c]);
          }(),
    ];
  }

  @override
  WorldState hint(LoopBoard b, WorldState s) {
    final want = answer(b).cells;
    for (var c = 0; c < want.length; c++) {
      final now = s.cells[c];
      // Светлая пометка при закраске ничего не утверждает неверно.
      final mark = fill == LogicFill.shade && now == 2;
      if (now != 0 && now != want[c] && (!mark || want[c] == 1)) {
        return _put(b, s, c, want[c]);
      }
    }
    for (final step in steps(b)) {
      final next = step(s);
      if (!next.same(s)) return next;
    }
    return s;
  }
}

/// Судья правила. Значение 0 — «ещё не решено»: такие клетки могут стать чем
/// угодно, и ошибка называется, только когда она уже неизбежна.
/// Закраска: 1 — тёмная, 2 — светлая. «Сукоро»: 5 — пустая.
final class LogicJudge {
  LogicJudge(this.rule, this.b)
    : g = b.grid,
      w = b.grid.w,
      n = b.grid.size,
      inside = [
        for (var c = 0; c < b.grid.size; c++) !b.blocked.contains(c),
      ] {
    near = [
      for (var c = 0; c < n; c++)
        inside[c]
            ? [
                for (final x in g.neighbours(c))
                  if (inside[x]) x,
              ]
            : const [],
    ];
    around = [
      for (var c = 0; c < n; c++)
        [for (final (dx, dy) in _ring) _shift(c, dx, dy)],
    ];
    edge = [
      for (var c = 0; c < n; c++)
        inside[c] &&
            [for (final (dx, dy) in _cross) _shift(c, dx, dy)].contains(-1),
    ];
    squares = [
      for (var c = 0; c < n; c++)
        if (inside[c])
          if ([c, _shift(c, 1, 0), _shift(c, 0, 1), _shift(c, 1, 1)]
              case final q when !q.contains(-1))
            q,
    ];
    final from = rule.header || rule.frame ? 1 : 0, off = rule.frame ? 1 : 0;
    rows = [
      for (var y = from; y < g.h - off; y++)
        [for (var x = from; x < w - off; x++) y * w + x],
    ];
    columns = [
      for (var x = from; x < w - off; x++)
        [for (var y = from; y < g.h - off; y++) y * w + x],
    ];
    regions = b.regionCells.values.toList();
    owner = List.filled(n, -1);
    for (final (i, r) in regions.indexed) {
      for (final c in r) {
        owner[c] = i;
      }
    }
    final pairs = <(int, int)>{};
    for (var c = 0; c < n; c++) {
      for (final x in rule == LogicRule.neighbours ? around[c] : near[c]) {
        if (x > c && owner[x] != owner[c]) {
          final a = owner[c], z = owner[x];
          pairs.add(a < z ? (a, z) : (z, a));
        }
      }
    }
    borders = pairs.toList();
    clueAt = List.filled(n, -1);
    fixed = List.filled(n, false);
    for (final (i, c) in b.clues.indexed) {
      if (c.kind == 'cor') continue;
      clueAt[c.at] = i;
      fixed[c.at] = switch (c.kind) {
        'giv' || 'tapa' || 'round' => true,
        'num' => !rule.printed,
        'arr' => rule == LogicRule.arrowsTapa || rule == LogicRule.squareChain,
        _ => false,
      };
      if (c.kind == 'giv') {
        for (final x in rule.together(b, c.at)) {
          fixed[x] = true;
        }
      }
    }
  }

  static const _ring = [
    (-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), //
  ];
  static const _cross = [(0, -1), (1, 0), (0, 1), (-1, 0)];

  final LogicRule rule;
  final LoopBoard b;
  final LoopGrid g;
  final int w, n;
  final List<bool> inside;
  late final List<List<int>> near, around, squares, rows, columns, regions;
  late final List<bool> edge, fixed;
  late final List<int> owner, clueAt;
  late final List<(int, int)> borders;

  final badCells = <int>{}, badClues = <int>{};
  bool _quick = true, _good = true;
  late List<int> v;

  int _shift(int c, int dx, int dy) {
    final x = c % w + dx, y = c ~/ w + dy;
    if (x < 0 || y < 0 || x >= w || y >= g.h) return -1;
    return inside[y * w + x] ? y * w + x : -1;
  }

  /// Значения, с которых начинает перебор: данные и клетки с подсказками.
  List<int> seed() {
    final from = rule.start(b).cells;
    if (rule.fill != LogicFill.shade) return from;
    for (var c = 0; c < n; c++) {
      if (!inside[c] || fixed[c] && from[c] == 0) from[c] = 2;
    }
    return from;
  }

  /// Не нарушено ли что-нибудь уже сейчас.
  bool ok(List<int> state, {bool draft = false}) {
    v = state;
    _quick = _good = true;
    _structure();
    if (_good && !draft) _clues();
    return _good;
  }

  void explain(List<int> state) {
    v = state;
    _quick = false;
    _good = true;
    badCells.clear();
    badClues.clear();
    _structure();
    _clues();
  }

  /// true — дальше можно не смотреть.
  bool _fail(Iterable<int> cells, [int clue = -1]) {
    _good = false;
    if (_quick) return true;
    badCells.addAll(cells);
    if (clue >= 0) badClues.add(clue);
    return false;
  }

  List<List<int>> _parts(bool Function(int) take, {bool corners = false}) {
    final seen = List.filled(n, false);
    final found = <List<int>>[];
    for (var c = 0; c < n; c++) {
      if (seen[c] || !inside[c] || !take(c)) continue;
      seen[c] = true;
      final part = [c];
      for (var i = 0; i < part.length; i++) {
        for (final x in corners ? around[part[i]] : near[part[i]]) {
          if (x < 0 || seen[x] || !take(x)) continue;
          seen[x] = true;
          part.add(x);
        }
      }
      found.add(part);
    }
    return found;
  }

  /// Все клетки вида [kind] ещё можно собрать в одну область.
  bool _oneArea(int kind, {bool corners = false}) {
    final open = _parts((c) => v[c] == kind || v[c] == 0, corners: corners);
    final held = [
      for (final p in open)
        if (p.any((c) => v[c] == kind)) p,
    ];
    if (held.length <= 1) return false;
    held.sort((a, z) => z.length - a.length);
    return _fail([
      for (final p in held.skip(1)) ...p.where((c) => v[c] == kind),
    ]);
  }

  bool _noSquare(int kind) {
    for (final q in squares) {
      if (q.every((c) => v[c] == kind) && _fail(q)) return true;
    }
    return false;
  }

  bool _apart(int kind) {
    for (var c = 0; c < n; c++) {
      if (v[c] != kind || !inside[c]) continue;
      for (final x in near[c]) {
        if (x > c && v[x] == kind && _fail([c, x])) return true;
      }
    }
    return false;
  }

  void _structure() {
    switch (rule) {
      case LogicRule.yinYang:
        if (_noSquare(1) || _noSquare(2) || _oneArea(1)) return;
        _oneArea(2);
      case _ when rule.wall:
        if (_noSquare(1) || _oneArea(1)) return;
        _wallMore();
      case LogicRule.streams:
        if (_noSquare(1)) return;
        _oneArea(1);
      case LogicRule.heyawake:
        if (_apart(1) || _oneArea(2)) return;
        for (final line in [...rows, ...columns]) {
          var run = <int>[];
          for (final c in [...line, -1]) {
            if (c >= 0 && v[c] == 2) {
              run.add(c);
              continue;
            }
            // Две толстые границы — это уже три области подряд.
            var walls = 0;
            for (var i = 1; i < run.length; i++) {
              if (owner[run[i]] != owner[run[i - 1]]) walls++;
            }
            if (walls >= 2 && _fail(run)) return;
            run = [];
          }
        }
      case LogicRule.physarum:
        _oneArea(1, corners: true);
      case LogicRule.cave:
        if (_oneArea(2)) return;
        _toEdge(1);
      case LogicRule.coral:
        if (_noSquare(1) || _oneArea(1)) return;
        _toEdge(2);
      case LogicRule.islandNations || LogicRule.litsSize:
        final sizes = List.filled(regions.length, -1);
        final joined = rule == LogicRule.litsSize;
        if (joined && (_noSquare(1) || _oneArea(1))) return;
        for (final (i, r) in regions.indexed) {
          final dark = r.where((c) => v[c] == 1).toList();
          final open = r.where((c) => v[c] != 2).toList();
          if (open.isEmpty) {
            if (_fail(r)) return;
            continue;
          }
          if (dark.isNotEmpty) {
            final set = open.toSet();
            final reach = _flood(dark.first, set.contains);
            if (!dark.every(reach.contains) && _fail(dark)) return;
          }
          if (dark.length == open.length) sizes[i] = dark.length;
        }
        for (var c = 0; c < n; c++) {
          if (v[c] != 1) continue;
          for (final x in near[c]) {
            if (x < c || v[x] != 1 || owner[x] == owner[c]) continue;
            final a = sizes[owner[c]], z = sizes[owner[x]];
            if ((!joined || a > 0 && a == z) && _fail([c, x])) return;
          }
        }
        if (joined) return;
        for (final (a, z) in borders) {
          if (sizes[a] <= 0 || sizes[a] != sizes[z]) continue;
          if (_fail(
            [...regions[a], ...regions[z]].where((c) => v[c] == 1),
          )) {
            return;
          }
        }
      case LogicRule.islands:
        _oneArea(1);
      case LogicRule.creek:
        _oneArea(2);
      case LogicRule.oasis:
        if (_apart(1) || _noSquare(2)) return;
        _oneArea(2);
      case LogicRule.futari:
        if (_apart(1)) return;
        _oneArea(2);
      case LogicRule.noFour:
        for (var c = 0; c < n; c++) {
          if (v[c] == 0) continue;
          for (final (dx, dy) in const [(1, 0), (0, 1), (1, 1), (-1, 1)]) {
            final run = [
              c,
              for (var k = 1; k < 4; k++) _shift(c, dx * k, dy * k),
            ];
            if (run.contains(-1) || run.any((x) => v[x] != v[c])) continue;
            if (_fail(run)) return;
          }
        }
      case LogicRule.stars:
        for (final unit in [...rows, ...columns, ...regions]) {
          final set = unit.where((c) => v[c] == 1).toList();
          final open = unit.where((c) => v[c] != 2).length;
          if ((set.length > 2 || open < 2) &&
              _fail(set.isEmpty ? unit : set)) {
            return;
          }
        }
        for (var c = 0; c < n; c++) {
          if (v[c] != 1) continue;
          for (final x in around[c]) {
            if (x > c && v[x] == 1 && _fail([c, x])) return;
          }
        }
      case LogicRule.ripple || LogicRule.suguru:
        for (final r in regions) {
          final at = <int, int>{};
          for (final c in r) {
            if (v[c] == 0) continue;
            if (at[v[c]] case final x? when _fail([c, x])) return;
            at[v[c]] = c;
          }
          for (var k = 1; k <= r.length; k++) {
            if (at.containsKey(k) || at.length < r.length) continue;
            if (_fail(r)) return;
          }
        }
        for (var c = 0; c < n; c++) {
          if (v[c] == 0) continue;
          if (rule == LogicRule.suguru) {
            for (final x in around[c]) {
              if (x > c && v[x] == v[c] && _fail([c, x])) return;
            }
          } else {
            for (final (dx, dy) in const [(1, 0), (0, 1)]) {
              for (var k = 1; k <= v[c]; k++) {
                final x = _shift(c, dx * k, dy * k);
                if (x < 0) break;
                if (v[x] == v[c] && _fail([c, x])) return;
              }
            }
          }
        }
      case LogicRule.neighbours:
        for (final (a, z) in borders) {
          final one = v[regions[a].first];
          if (one == 0 || one != v[regions[z].first]) continue;
          if (_fail([...regions[a], ...regions[z]])) return;
        }
      case LogicRule.sukoro:
        final open = _parts((c) => v[c] != 5);
        final held = [
          for (final p in open)
            if (p.any((c) => v[c] != 0)) p,
        ];
        if (held.length > 1) {
          held.sort((a, z) => z.length - a.length);
          if (_fail([
            for (final p in held.skip(1)) ...p.where((c) => v[c] != 0),
          ])) {
            return;
          }
        }
        for (var c = 0; c < n; c++) {
          if (v[c] == 0 || v[c] == 5) continue;
          var low = 0, high = 0;
          for (final x in near[c]) {
            if (v[x] != 5) high++;
            if (v[x] != 5 && v[x] != 0) low++;
            if (x > c && v[x] == v[c] && _fail([c, x])) return;
          }
          if ((v[c] < low || v[c] > high) && _fail([c])) return;
        }
      case LogicRule.doppelblock || LogicRule.nemo:
        final dark = rule.black(b);
        for (final line in [...rows, ...columns]) {
          final at = <int, List<int>>{};
          for (final c in line) {
            if (v[c] != 0) (at[v[c]] ??= []).add(c);
          }
          for (final MapEntry(:key, :value) in at.entries) {
            if (value.length > (key == dark ? 2 : 1) && _fail(value)) return;
          }
        }
      case LogicRule.kurotto || LogicRule.lakes:
        break;
      default:
        _more();
    }
  }

  /// Каждый кусок вида [kind] ещё может дойти до края поля.
  bool _toEdge(int kind) {
    for (final p in _parts((c) => v[c] == kind || v[c] == 0)) {
      if (!p.any((c) => v[c] == kind) || p.any((c) => edge[c])) continue;
      if (_fail(p.where((c) => v[c] == kind))) return true;
    }
    return false;
  }

  Set<int> _flood(int from, bool Function(int) take) {
    final seen = {from};
    final queue = [from];
    while (queue.isNotEmpty) {
      for (final x in near[queue.removeLast()]) {
        if (take(x) && seen.add(x)) queue.add(x);
      }
    }
    return seen;
  }

  void _clues() {
    // Размеры кусков считаются один раз на все подсказки.
    List<List<int>>? low, high;
    if (rule == LogicRule.kurotto || rule == LogicRule.physarum) {
      low = _parts((c) => v[c] == 1);
      high = _parts((c) => v[c] != 2);
    }
    for (final (i, c) in b.clues.indexed) {
      final at = c.at;
      (int, int)? span;
      switch (c.kind) {
        case 'tapa':
          if (c.text == '?') continue; // Черновик: клетка есть, числа ещё нет.
          final out = rule == LogicRule.pata ? 1 : 2;
          final key = StringBuffer('${rule.index}/${c.n}/${c.text}/');
          for (final x in around[at]) {
            key.write(x < 0 ? out : v[x]);
          }
          if (!(_tapa['$key'] ??= _ringOk(c, [
                for (final x in around[at]) x < 0 ? out : v[x],
              ])) &&
              _fail(const [], i)) {
            return;
          }
        case 'lin' when rule == LogicRule.pavement ||
            rule == LogicRule.archipelago:
          final line = at < w ? columns[at - 1] : rows[at ~/ w - 1];
          span = (
            line.where((x) => v[x] == 1).length,
            line.where((x) => v[x] != 2).length,
          );
        case 'lin':
          final line = at < w ? columns[at - 1] : rows[at ~/ w - 1];
          final key = '${rule.index}/${c.text}/${line.map((x) => v[x]).join()}';
          if (!(_lines[key] ??= _lineOk(c.text, [
                for (final x in line) v[x],
              ])) &&
              _fail(const [], i)) {
            return;
          }
        case 'cnt':
          final r = regions[owner[at]];
          span = (
            r.where((x) => v[x] == 1).length,
            r.where((x) => v[x] != 2).length,
          );
        case 'cor':
          final x = at % (w + 1), y = at ~/ (w + 1);
          final four = [
            for (final (dx, dy) in const [(-1, -1), (0, -1), (-1, 0), (0, 0)])
              if (x + dx >= 0 && x + dx < w && y + dy >= 0 && y + dy < g.h)
                (y + dy) * w + x + dx,
          ];
          span = (
            four.where((x) => v[x] == 1).length,
            four.where((x) => v[x] != 2).length,
          );
        case 'arr' when rule == LogicRule.arrowsTapa ||
            rule == LogicRule.pointNumbers:
          span = _along(at, c.text);
          if (rule == LogicRule.pointNumbers) {
            final (low, high) = span;
            final x = v[at];
            if ((x == 0 ? high < 1 : x < low || x > high) && _fail([at], i)) return;
            continue;
          }
        case 'arr' when rule == LogicRule.squareChain:
          continue; // Проверяется вместе с самим квадратом.
        case 'arr':
          if (!_arrowOk(at, c.text) && _fail([at], i)) return;
        case 'num' || 'round':
          if (c.n < 0) continue;
          span = switch (rule) {
            LogicRule.kurotto => (_touch(low!, at), _touch(high!, at)),
            LogicRule.physarum => (
              low!.firstWhere((p) => p.contains(at)).length +
                  around[at].where((x) => x >= 0 && v[x] == 1).length,
              high!.firstWhere((p) => p.contains(at)).length +
                  around[at].where((x) => x >= 0 && v[x] != 2).length,
            ),
            LogicRule.cave ||
            LogicRule.singularCave => (_view(at, 2), _view(at, 0)),
            LogicRule.mochikoro => (_box(at).length, _flood(at, (x) => v[x] != 1).length),
            LogicRule.totalAkari || LogicRule.lighthouses => _crossed(at),
            LogicRule.singularAkari => _beside(at),
            LogicRule.islands => (
              _flood(at, (x) => v[x] == 1 && clueAt[x] < 0).length - 1,
              _flood(at, (x) => v[x] != 2 && clueAt[x] < 0).length - 1,
            ),
            LogicRule.oasis => (_circles(at, 2), _circles(at, 0)),
            LogicRule.lakes => (
              _flood(at, (x) => v[x] == 2).length,
              _flood(at, (x) => v[x] != 1).length,
            ),
            _ => null,
          };
      }
      if (span == null) continue;
      if ((c.n < span.$1 || c.n > span.$2) && _fail(const [], i)) return;
    }
    if (rule == LogicRule.lakes) {
      for (final p in _parts((c) => v[c] == 2)) {
        final own = p.where((c) => clueAt[c] >= 0);
        if (own.length > 1 && _fail(p)) return;
      }
      for (final p in _parts((c) => v[c] != 1)) {
        if (p.any((c) => clueAt[c] >= 0)) continue;
        final white = p.where((c) => v[c] == 2);
        if (white.isNotEmpty && _fail(white)) return;
      }
    }
    if (rule == LogicRule.futari) {
      for (final line in [...rows, ...columns]) {
        final at = <int, List<int>>{};
        for (final c in line) {
          if (v[c] == 2) (at[b.clues[clueAt[c]].n] ??= []).add(c);
        }
        for (final same in at.values) {
          if (same.length > 2 && _fail(same)) return;
        }
      }
    }
  }

  int _touch(List<List<int>> parts, int at) {
    var sum = 0;
    for (final p in parts) {
      if (near[at].any(p.contains)) sum += p.length;
    }
    return sum;
  }

  /// Сколько светлых видно на четыре стороны; [open] 0 — считать и нерешённые.
  int _view(int at, int open) {
    var seen = 1;
    for (final (dx, dy) in _cross) {
      for (var k = 1; ; k++) {
        final x = _shift(at, dx * k, dy * k);
        if (x < 0 || v[x] == 1 || v[x] != 2 && open == 2) break;
        seen++;
      }
    }
    return seen;
  }

  /// До скольких других кругов есть путь по пустым светлым клеткам.
  int _circles(int at, int open) {
    bool light(int x) => v[x] == 2 || v[x] == 0 && open == 0;
    final path = _flood(at, (x) => light(x) && clueAt[x] < 0);
    return {
      for (final c in path)
        for (final x in near[c])
          if (clueAt[x] >= 0 && x != at) x,
    }.length;
  }

  bool _arrowOk(int at, String way) {
    final dark = rule.black(b), here = v[at];
    if (here == dark) return false;
    final (dx, dy) = switch (way) {
      'u' => (0, -1),
      'r' => (1, 0),
      'd' => (0, 1),
      _ => (-1, 0),
    };
    for (var k = 1; ; k++) {
      final x = _shift(at, dx * k, dy * k);
      if (x < 0) return false;
      final could = v[x] == dark || v[x] == 0;
      if (here == 0) {
        if (could) return k < dark; // Число на стрелке ещё можно подобрать.
        continue;
      }
      if (here == k) return could;
      if (v[x] == dark) return false; // Чёрная раньше названного места.
    }
  }

  static final _tapa = <String, bool>{};
  static final _lines = <String, bool>{};

  static bool _any(List<int> line, List<int> values, bool Function() good) {
    final at = line.indexOf(0);
    if (at < 0) return good();
    for (final x in values) {
      line[at] = x;
      if (_any(line, values, good)) {
        line[at] = 0;
        return true;
      }
    }
    line[at] = 0;
    return false;
  }

  bool _ringOk(LoopClue c, List<int> ring) {
    final want = c.text.split('.').map(int.parse).toList();
    return _any(
      ring,
      const [1, 2],
      () => wallFits(
        rule,
        want,
        ringRuns(
          rule == LogicRule.pata ? [for (final x in ring) 3 - x] : ring,
        ),
        c.n,
      ),
    );
  }

  bool _lineOk(String text, List<int> line) {
    if (rule == LogicRule.doppelblock) {
      final dark = rule.black(b), want = int.parse(text);
      return _any(line, [for (var k = 1; k <= dark; k++) k], () {
        if ({...line}.length != dark) return false;
        final a = line.indexOf(dark), z = line.lastIndexOf(dark);
        if (a == z) return false;
        return line.sublist(a + 1, z).fold(0, (s, x) => s + x) == want;
      });
    }
    if (rule == LogicRule.xSandwich) {
      final top = line.length ~/ 2, want = int.parse(text);
      return _any(line, [for (var k = 1; k <= top; k++) k], () {
        for (var k = 1; k <= top; k++) {
          if (line.where((x) => x == k).length != 2) return false;
        }
        return line
                .sublist(1, line.lastIndexOf(line.first))
                .fold(0, (s, x) => s + x) ==
            want;
      });
    }
    final want = text.split('.');
    return _any(line, const [1, 2], () {
      final got = lineRuns(line);
      if (rule == LogicRule.streams) return streamOk(want, got);
      if (got.isEmpty) got.add(0);
      return (got..sort()).join('.') == (want.map(int.parse).toList()..sort()).join('.');
    });
  }
}

List<int> lineRuns(List<int> line) {
  final runs = <int>[];
  var run = 0;
  for (final x in [...line, 2]) {
    if (x == 1) {
      run++;
    } else if (run > 0) {
      runs.add(run);
      run = 0;
    }
  }
  return runs;
}

/// Длины закрашенных групп по кругу: последняя клетка соседствует с первой.
List<int> ringRuns(List<int> ring) {
  final gap = ring.indexWhere((x) => x != 1);
  if (gap < 0) return [ring.length];
  return lineRuns([...ring.sublist(gap), ...ring.sublist(0, gap)]);
}

/// «?» — одна группа любой длины, «*» — сколько угодно групп, хоть ни одной.
bool streamOk(List<String> want, List<int> got, [int i = 0, int k = 0]) {
  if (i == want.length) return k == got.length;
  if (want[i] == '*') {
    return streamOk(want, got, i + 1, k) ||
        k < got.length && streamOk(want, got, i, k + 1);
  }
  if (want[i] == '0') return got.isEmpty && want.length == 1;
  if (k == got.length || want[i] != '?' && int.parse(want[i]) != got[k]) {
    return false;
  }
  return streamOk(want, got, i + 1, k + 1);
}
