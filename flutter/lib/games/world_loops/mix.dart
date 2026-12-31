import 'dart:math';

import 'mode.dart';
import 'model.dart';

part 'mix_kit.dart';
part 'mix_rules.dart';

/// Как делается ход: нажатие перебирает значения или цифру набирают.
enum MixFill { shade, stones, typed }

/// Гибриды, скрытые условия и связанные поля «Логики». Правило описано
/// списком условий над клетками, линиями и скрытыми величинами; им же
/// пользуется генератор досок.
enum MixRule implements WorldMode {
  windows('WW-293', 'windows', 'Windows', MixFill.shade),
  dottedWindows('WW-088', 'dotted-windows', 'DottedWindows', MixFill.shade),
  dottedTapa('WW-086', 'dotted-tapa', 'DottedTapa', MixFill.shade),
  dottedChain('WW-084', 'dotted-chained-block', 'DottedChain', MixFill.shade),
  dottedDominion('WW-085', 'dotted-dominion', 'DottedDominion', MixFill.shade),
  dottedWall('WW-087', 'dotted-wall', 'DottedWall', MixFill.shade),
  hiddenTapa('WW-146', 'invisible-tapa', 'HiddenTapa', MixFill.shade),
  blackHoles('WW-052', 'black-hole-tapa', 'BlackHoles', MixFill.stones),
  tapaChess('WW-271', 'tapa-chess', 'TapaChess', MixFill.shade),
  tapaGuard('WW-272', 'tapa-guard', 'TapaGuard', MixFill.shade),
  tapaPair('WW-274', 'tapa-mastermind', 'TapaPair', MixFill.shade),
  aqreStars('WW-039', 'aqre-stars', 'AqreStars', MixFill.stones),
  litsStars('WW-175', 'lits-stars', 'LitsStars', MixFill.stones),
  litsGuard('WW-176', 'lits-guard', 'LitsGuard', MixFill.shade),
  cloneWars('WW-061', 'clone-wars', 'CloneWars', MixFill.shade),
  doubleYin('WW-098', 'double-yin-yang', 'DoubleYin', MixFill.stones),
  threeRules('WW-134', 'three-rules', 'ThreeRules', MixFill.shade),
  skyHitori('WW-259', 'skyscrapers-hitori', 'SkyHitori', MixFill.shade),
  hiddenHitori('WW-140', 'invisible-hitori', 'HiddenHitori', MixFill.shade),
  swords('WW-154', 'khanda-thrust', 'Swords', MixFill.shade),
  tawamurenga('WW-276', 'tawamurenga', 'Tawamurenga', MixFill.shade),
  hexaHungary('WW-130', 'hexa-hungary', 'HexaHungary', MixFill.shade),
  hexaIslands('WW-131', 'hexa-islands', 'HexaIslands', MixFill.shade),
  binaryStars('WW-051', 'binary-stars', 'BinaryStars', MixFill.shade),
  quadTents('WW-230', 'quad-tents', 'QuadTents', MixFill.shade),
  hiddenMagnets('WW-142', 'invisible-magnets', 'HiddenMagnets', MixFill.stones),
  oneWall('WW-289', 'one-wall', 'OneWall', MixFill.shade),
  bars('WW-290', 'walls', 'Bars', MixFill.stones),
  clonedCanal('WW-062', 'cloned-canal-view', 'ClonedCanal', MixFill.shade),
  codedPair('WW-063', 'coded-puzzles', 'CodedPair', MixFill.shade),
  snakesLand('WW-199', 'nurikabe-snakes', 'SnakesLand', MixFill.shade),
  traitorShade('WW-283', 'traitor-shading', 'TraitorShade', MixFill.shade),
  traitorFleet('WW-282', 'traitor-ships', 'TraitorFleet', MixFill.shade),
  easy123('WW-099', 'easy-123', 'Easy123', MixFill.typed),
  easyStars('WW-100', 'easy-abc-stars', 'EasyStars', MixFill.typed),
  easyPool('WW-101', 'easy-clue-pool', 'EasyPool', MixFill.typed),
  quadAbc('WW-223', 'quad-easy-abc', 'QuadAbc', MixFill.typed),
  quadTowers('WW-226', 'quad-skyscrapers', 'QuadTowers', MixFill.typed),
  hiddenTowers(
    'WW-144',
    'invisible-skyscrapers',
    'HiddenTowers',
    MixFill.typed,
  ),
  hiddenKropki('WW-141', 'invisible-kropki', 'HiddenKropki', MixFill.typed),
  sumTowers('WW-193', 'multi-sum-skyscrapers', 'SumTowers', MixFill.typed),
  niagara('WW-195', 'niagara-falls', 'Niagara', MixFill.typed),
  ringKropki('WW-158', 'kropki-ring', 'RingKropki', MixFill.typed),
  hexKropki('WW-161', 'kropki-hexagon', 'HexKropki', MixFill.typed),
  figures('WW-082', 'doppelblock-figures', 'Figures', MixFill.typed),
  doubleRipple('WW-096', 'double-ripple', 'DoubleRipple', MixFill.typed),
  rippleSuguru('WW-237', 'ripple-suguru', 'RippleSuguru', MixFill.typed),
  kakuroStars('WW-153', 'kakuro-stars', 'KakuroStars', MixFill.typed),
  orbits('WW-201', 'orbits', 'Orbits', MixFill.typed),
  pairsInRow('WW-117', 'from-1-to-20', 'PairsInRow', MixFill.typed),
  candy('WW-057', 'candy-crush', 'Candy', MixFill.typed),
  traitorNumbers('WW-281', 'traitor-numbers', 'TraitorNumbers', MixFill.typed),
  snail('WW-178', 'magic-snail', 'Snail', MixFill.typed),
  starSudoku('WW-345', 'star-sudoku', 'StarSudoku', MixFill.typed),
  crissCross('WW-071', 'criss-cross', 'CrissCross', MixFill.typed),
  doubleCross('WW-091', 'double-cross', 'DoubleCross', MixFill.typed),
  story('WW-060', 'chronological-order', 'Story', MixFill.typed);

  const MixRule(this.ww, this.slug, this._key, this.fill);
  @override
  final String ww, slug;
  final String _key;
  final MixFill fill;

  @override
  String get route => '/games/world-$slug';
  @override
  String get gameId => 'world_${slug.replaceAll('-', '_')}';
  @override
  String get titleKey => 'worldMix$_key';
  @override
  String get ruleKey => 'worldMix${_key}Rules';
  @override
  bool get dots => false;
  bool get typed => fill == MixFill.typed;
  @override
  WorldInk get ink => switch (fill) {
    MixFill.typed => WorldInk.numbers,
    MixFill.stones => WorldInk.stones,
    MixFill.shade => WorldInk.shade,
  };

  @override
  String get cueKey => switch (this) {
    binaryStars => 'worldLogicCueStar',
    quadTents => 'worldMixCueTent',
    traitorFleet => 'worldLogicCueShip',
    aqreStars || litsStars || blackHoles => 'worldMixCueTwo',
    doubleYin || hiddenMagnets => 'worldLogicCueStone',
    bars => 'worldMixCueBar',
    easyStars ||
    easyPool ||
    quadAbc ||
    figures ||
    candy ||
    snail => 'worldMixCuePick',
    niagara => 'worldMixCueFall',
    story => 'worldMixCueStory',
    _ when typed => 'worldCellCueNumber',
    _ => 'worldLogicCueShade',
  };

  /// Ряды сдвинуты через один: клетки — шестиугольники.
  bool get hex => const {
    tawamurenga, hexaHungary, hexaIslands, hexKropki, //
  }.contains(this);

  /// Клетки — треугольники: вершиной вверх и вниз через одну.
  bool get tri => this == starSudoku;

  /// Левый и правый край склеены.
  bool get ring => this == ringKropki;

  /// Два поля с общей связью либо четыре.
  bool get quads => const {
    quadTents, quadAbc, quadTowers, sumTowers, //
  }.contains(this);

  /// На клетку ставят предмет, а не закрашивают её.
  bool get pieces => const {
    binaryStars, quadTents, traitorFleet, //
  }.contains(this);

  bool get traitor => const {
    traitorShade, traitorFleet, traitorNumbers, //
  }.contains(this);

  /// Сторона одного поля вместе с клетками подсказок за краем.
  int side(LoopBoard b) => switch (this) {
    dottedWindows ||
    dottedTapa ||
    dottedChain ||
    dottedDominion => b.grid.w - 1,
    swords || candy || pairsInRow || traitorFleet => b.grid.w - 1,
    skyHitori ||
    hiddenMagnets ||
    hiddenTowers ||
    easy123 ||
    easyStars ||
    traitorNumbers => b.grid.w - 2,
    quadTents || quadAbc || quadTowers || sumTowers => b.grid.w ~/ 2,
    niagara => b.grid.h,
    figures => b.grid.w - 1,
    _ => b.grid.w,
  };

  /// Наибольшее значение клетки.
  int most(LoopBoard b, int cell) => switch (this) {
    blackHoles || aqreStars || litsStars || hiddenMagnets => 3,
    doubleYin => 4,
    easy123 || quadAbc || easyPool => 4,
    easyStars => 5,
    quadTowers || sumTowers => side(b),
    hiddenTowers || traitorNumbers => side(b),
    hiddenKropki || ringKropki || orbits => b.grid.w,
    hexKropki => b.number,
    niagara => cell % b.grid.w == side(b) ? 2 : side(b),
    figures => side(b) - 1,
    doubleRipple || rippleSuguru => b.regionCells[b.regions[cell]]?.length ?? 1,
    kakuroStars => 10,
    pairsInRow => 2 * side(b) + 1,
    candy => 4,
    snail => b.number + 1,
    starSudoku || crissCross => 9,
    doubleCross => 10,
    story => b.number,
    _ => 2,
  };

  /// Значение, которое клетка получает, если её оставили пустой; 0 — нет.
  int idle(LoopBoard b) => switch (this) {
    hiddenMagnets => 3,
    doubleYin || bars => 0,
    easy123 || quadAbc || easyPool => 4,
    easyStars => 5,
    niagara => side(b),
    pairsInRow => 2 * side(b) + 1,
    snail => b.number + 1,
    doubleCross => 10,
    _ when typed => 0,
    _ => 2,
  };

  /// Второе нажатие на выбранную клетку ставит это значение.
  int special(LoopBoard b, int cell) => switch (this) {
    kakuroStars => 10,
    easyStars => 4,
    figures => side(b) - 1,
    _ => 0,
  };

  /// Число набирают на клавишах; у «Водопада» поток поворачивают нажатием.
  bool keyed(LoopBoard b, int cell) =>
      typed && !(this == niagara && cell % b.grid.w == side(b));

  /// Подпись значения на поле и на клавише.
  String label(LoopBoard b, int v) => switch (this) {
    easyStars ||
    easyPool ||
    quadAbc ||
    snail ||
    candy => v < 5 ? 'ABCD'[v - 1] : '',
    orbits => '${v - 1}',
    _ => '$v',
  };

  /// Клавиш на клавиатуре: пустую и особую клетку клавишей не набирают.
  int keys(LoopBoard b) => switch (this) {
    easy123 || quadAbc || easyPool || easyStars => 3,
    snail => b.number,
    niagara => side(b) - 1,
    figures => side(b) - 2,
    kakuroStars || starSudoku || crissCross || doubleCross => 9,
    story => b.number,
    pairsInRow => 2 * side(b),
    _ => [
      for (var c = 0; c < b.grid.size; c++)
        if (!b.blocked.contains(c)) most(b, c),
    ].reduce((a, z) => a > z ? a : z),
  };

  static final _judges = Expando<MixJudge>();
  MixJudge judge(LoopBoard b) => _judges[b] ??= MixJudge(this, b);

  @override
  WorldState start(LoopBoard b) {
    final cells = List.filled(b.grid.size, 0);
    final j = judge(b);
    for (var c = 0; c < cells.length; c++) {
      if (j.inside[c] && j.fixed[c] > 0 && j.fixed[c] != idle(b)) {
        cells[c] = j.fixed[c];
      }
    }
    return WorldState(cells: cells);
  }

  @override
  WorldState answer(LoopBoard b) =>
      WorldState(cells: b.words.first.split('.').map(int.parse).toList());

  int _inked(LoopBoard b, List<int> v) {
    final rest = idle(b);
    return v.where((x) => x != 0 && x != rest).length;
  }

  @override
  bool isReady(LoopBoard b, WorldState s) => idle(b) > 0
      ? _inked(b, s.cells) == _inked(b, answer(b).cells)
      : [
          for (var c = 0; c < b.grid.size; c++)
            if (!b.blocked.contains(c)) s.cells[c],
        ].every((v) => v != 0);

  List<int> _whole(LoopBoard b, List<int> v) => [
    for (var c = 0; c < v.length; c++)
      v[c] == 0 && !b.blocked.contains(c) ? idle(b) : v[c],
  ];

  bool _kept(LoopBoard b, WorldState s) {
    final fixed = judge(b).fixed, rest = idle(b);
    for (var c = 0; c < s.cells.length; c++) {
      if (b.blocked.contains(c)) {
        if (s.cells[c] != 0) return false;
      } else if (fixed[c] > 0) {
        final v = s.cells[c];
        if ((v == 0 ? rest : v) != fixed[c]) return false;
      }
    }
    return true;
  }

  @override
  bool isSolved(LoopBoard b, WorldState s) =>
      isReady(b, s) && _kept(b, s) && judge(b).solves(_whole(b, s.cells));

  @override
  List<int> brokenClues(LoopBoard b, WorldState s) =>
      _faults(b, s).$2.toList()..sort();
  @override
  Set<int> brokenCells(LoopBoard b, WorldState s) => _faults(b, s).$1;

  (Set<int>, Set<int>) _faults(LoopBoard b, WorldState s) =>
      judge(b).explain(isReady(b, s) ? _whole(b, s.cells) : s.cells);

  WorldState _put(LoopBoard b, WorldState s, int cell, int value) =>
      b.blocked.contains(cell) || judge(b).fixed[cell] > 0
      ? s
      : s.withCell(cell, value);

  @override
  (WorldState, bool)? drag(
    LoopBoard b,
    WorldState s,
    int from,
    int to,
    bool? draw,
  ) {
    if (fill != MixFill.shade || pieces) return null;
    final paint = draw ?? s.cells[from] != 1;
    final value = paint ? 1 : 0;
    return (_put(b, _put(b, s, from, value), to, value), paint);
  }

  @override
  (WorldState, int?)? tap(LoopBoard b, WorldState s, int cell, int? picked) {
    if (b.blocked.contains(cell)) return (s, picked);
    if (judge(b).fixed[cell] > 0) return (s, null);
    final now = s.cells[cell];
    if (keyed(b, cell)) {
      final other = special(b, cell);
      if (other == 0 || picked != cell) return (s, cell);
      return (_put(b, s, cell, now == other ? 0 : other), cell);
    }
    final can = [0, ...judge(b).domain[cell]];
    return (_put(b, s, cell, can[(can.indexOf(now) + 1) % can.length]), null);
  }

  @override
  List<WorldState Function(WorldState)> steps(LoopBoard b) {
    final want = answer(b).cells, from = start(b).cells;
    return [
      for (var c = 0; c < want.length; c++)
        if (want[c] != from[c]) (WorldState s) => _put(b, s, c, want[c]),
    ];
  }

  @override
  WorldState hint(LoopBoard b, WorldState s) {
    final want = answer(b).cells, rest = idle(b);
    for (var c = 0; c < want.length; c++) {
      final now = s.cells[c];
      final mark = rest > 0 && now == rest;
      if (now != 0 && now != want[c] && (!mark || want[c] != 0)) {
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
