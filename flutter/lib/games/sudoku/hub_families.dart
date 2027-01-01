import '../../shell/hub_screen.dart';
import '../diogen/logic_game.dart';
import 'rectangle_modes.dart';
import 'towers_rule_example.dart';

/// Хаб «Судоку»: шесть карточек вместо тридцати пяти. Состав утверждает Денис: игра кладётся туда,
/// где её ищет человек, а не по тонкостям правила. Адреса, пройденное и тропа прежние.
const sudokuHubSections = <String, List<HubModeSection>>{
  'sudoku': [
    HubModeSection('sudokuHubMain', [
      '/games/sudoku-classic',
      '/games/sudoku-samurai',
      '/games/sudoku-fractal',
      '/games/sudoku?mode=killer',
      '/games/sudoku?mode=towers',
      '/games/sudoku?mode=unequal',
      '/games/sudoku?mode=free',
      '/games/sudoku?mode=junior',
    ]),
    HubModeSection('sudokuHubFields', [
      '/games/sudoku-linked',
      '/games/sudoku-hex-flower',
      '/games/world-sudoku-toroidal',
      '/games/world-sudoku-shifted-boxes',
      '/games/world-sudoku-surplus',
      '/games/world-sudoku-deficit',
      '/games/world-sudoku-wide-tiles',
      '/games/world-sudoku-expanded',
      '/games/world-sudoku-ten-boxes',
      '/games/world-sudoku-grey-sums',
      '/games/world-sudoku-eight-of-nine',
      '/games/world-sudoku-eight-squares',
      '/games/world-sudoku-eight-results',
      '/games/world-sudoku-eight-quotients',
      '/games/world-sudoku-eight-products',
      '/games/world-sudoku-eight-cages',
      '/games/world-sudoku-pips',
      '/games/world-sudoku-half-cells',
      '/games/world-sudoku-half-outside',
      '/games/world-sudoku-half-thermo',
      '/games/world-sudoku-half-cages',
      '/games/world-sudoku-flower',
      '/games/world-sudoku-mastermind',
      '/games/world-sudoku-dice-link',
      '/games/world-sudoku-spot-one',
      '/games/world-sudoku-layers',
      '/games/world-sudoku-overlaid',
      '/games/world-sudoku-samurai-mix',
      '/games/world-sudoku-disjoint',
      '/games/world-sudoku-chain',
      '/games/world-sudoku-turning-ring',
      '/games/world-sudoku-patchwork',
      '/games/world-sudoku-donor',
      '/games/world-sudoku-piece-dots',
      '/games/world-sudoku-piece-next',
      '/games/world-sudoku-piece-squares',
      '/games/world-sudoku-piece-cages',
      '/games/world-sudoku-piece-results',
      '/games/world-sudoku-piece-less',
      '/games/world-star-sudoku',
      '/games/jigsaw-latin',
      '/games/magic-pieces',
    ]),
    HubModeSection('sudokuTowersTitle', [
      '/games/world-singular-skyscrapers',
      '/games/world-quad-skyscrapers',
      '/games/world-invisible-skyscrapers',
      '/games/world-multi-sum-skyscrapers',
      '/games/world-niagara-falls',
      '/games/puzzles?mode=Towers',
      '/games/tower-product',
      '/games/tower-minimax',
    ]),
    HubModeSection('sudokuHubSigns', [
      '/games/world-invisible-kropki',
      '/games/world-kropki-ring',
      '/games/world-kropki-hexagon',
      '/games/world-orbits',
      '/games/world-traitor-numbers',
      '/games/cross-sums',
      '/games/magic-edge-sums',
      '/games/puzzles?mode=Keen',
      '/games/puzzles?mode=Unequal',
    ]),
    HubModeSection('sudokuHubRules', [
      '/games/world-sudoku-entropic',
      '/games/world-sudoku-missing-arrow',
      '/games/world-sudoku-missing-thermo',
      '/games/world-sudoku-no-three',
      '/games/world-sudoku-apart-line',
      '/games/world-sudoku-tunnel',
      '/games/world-sudoku-slot',
      '/games/world-sudoku-trishula',
      '/games/world-sudoku-consecutive',
      '/games/world-sudoku-transparent',
      '/games/world-sudoku-termination',
      '/games/world-sudoku-squares',
      '/games/world-sudoku-enemies',
      '/games/world-sudoku-friends',
      '/games/world-sudoku-same-neighbours',
      '/games/world-sudoku-mirror',
      '/games/world-sudoku-escape',
      '/games/world-sudoku-diagonal-apart',
      '/games/world-sudoku-search-6',
      '/games/world-sudoku-weighted',
      '/games/world-sudoku-even-sandwich',
      '/games/world-sudoku-outside',
      '/games/world-sudoku-outside-234',
      '/games/world-sudoku-anti-outside',
      '/games/world-sudoku-first-parity',
      '/games/world-sudoku-before-nine',
      '/games/world-sudoku-maximin',
      '/games/world-sudoku-minimax',
      '/games/world-sudoku-next-to-nine',
      '/games/world-sudoku-next-to-x',
      '/games/world-sudoku-distances',
      '/games/world-sudoku-unordered-distances',
      '/games/world-sudoku-prime-run',
      '/games/world-sudoku-index-to-one',
      '/games/world-sudoku-magic-sword',
      '/games/world-sudoku-rossini',
      '/games/world-sudoku-pole-position',
      '/games/world-sudoku-anti-diagonal',
      '/games/world-sudoku-multi-diagonal',
      '/games/world-sudoku-queen',
      '/games/world-sudoku-disguised-queen',
      '/games/world-sudoku-anti-windoku',
      '/games/world-sudoku-odd-labyrinth',
      '/games/world-sudoku-tic-tac-toe',
      '/games/world-sudoku-fractal',
      '/games/world-sudoku-touchy',
      '/games/world-sudoku-top-bottom',
      '/games/world-sudoku-parity-domino',
      '/games/world-sudoku-inequality',
      '/games/world-sudoku-relation-parity',
      '/games/world-sudoku-repeated-neighbours',
      '/games/world-sudoku-battenburg',
      '/games/world-sudoku-differences',
      '/games/world-sudoku-exclusion',
      '/games/world-sudoku-equal-sums',
      '/games/world-sudoku-plus-minus',
      '/games/world-sudoku-dot-sum',
      '/games/world-sudoku-multiplication',
      '/games/world-sudoku-divisor-pairs',
      '/games/world-sudoku-diagonal-consecutive',
      '/games/world-sudoku-same-parity',
      '/games/world-sudoku-anti-xv',
      '/games/world-sudoku-fortress',
      '/games/world-sudoku-same-product',
      '/games/world-sudoku-same-sum',
      '/games/world-sudoku-sequences',
      '/games/world-sudoku-upper-right',
      '/games/world-sudoku-self-joint',
      '/games/world-sudoku-number-five',
      '/games/world-sudoku-disparity',
      '/games/world-sudoku-attack-leader',
      '/games/world-sudoku-inside-skyscraper',
      '/games/world-sudoku-pointing-digits',
      '/games/world-sudoku-point-to-next',
      '/games/world-sudoku-sum-detector',
      '/games/world-sudoku-hundred',
      '/games/world-sudoku-hundred-disjoint',
      '/games/world-sudoku-hundred-edge',
      '/games/world-sudoku-hundred-anti-diagonal',
      '/games/world-sudoku-hundred-outside',
      '/games/world-sudoku-hundred-inequality',
      '/games/world-sudoku-hundred-sequence',
      '/games/world-sudoku-hundred-skyscraper',
      '/games/world-sudoku-coded',
      '/games/world-sudoku-parity-lines',
      '/games/world-sudoku-index-258',
      '/games/world-sudoku-letter-spots',
      '/games/world-sudoku-extra-zone',
      '/games/world-sudoku-search-9',
      '/games/world-sudoku-three-up',
      '/games/world-sudoku-pointing-evens',
      '/games/world-sudoku-pyramids',
      '/games/world-sudoku-clocks',
      '/games/world-sudoku-fractions',
      '/games/world-sudoku-names',
      '/games/world-sudoku-zero-dots',
      '/games/world-sudoku-zero-arrow',
      '/games/world-sudoku-shapes',
      '/games/sudoku?mode=diagonal',
      '/games/sudoku?mode=hyper',
      '/games/sudoku?mode=jigsaw',
      '/games/sudoku?mode=argyle',
      '/games/sudoku?mode=antiking',
      '/games/sudoku?mode=antiknight',
      '/games/sudoku?mode=nonconsec',
      '/games/sudoku?mode=evenodd',
      '/games/sudoku?mode=kropki',
      '/games/sudoku?mode=xv',
      '/games/sudoku?mode=thermo',
      '/games/sudoku?mode=arrow',
      '/games/sudoku?mode=palindrome',
      '/games/sudoku?mode=renban',
      '/games/sudoku?mode=whisper',
      '/games/sudoku?mode=between',
      '/games/sudoku?mode=lockout',
      '/games/sudoku?mode=regionsum',
      '/games/sudoku?mode=sandwich',
      '/games/sudoku?mode=xsums',
      '/games/sudoku?mode=littlekiller',
      '/games/sudoku?mode=cipher',
      '/games/sudoku?mode=fog',
      '/games/sudoku?mode=chaos',
      '/games/sudoku?mode=thermoknight',
      '/games/sudoku?mode=thermocage',
      '/games/sudoku?mode=killerdiag',
      '/games/sudoku?mode=sandparity',
      '/games/sudoku?mode=doublers',
      '/games/sudoku?mode=negators',
      '/games/sudoku?mode=schrodinger',
      '/games/sudoku-creasing',
      '/games/sudoku-alternating-stripes',
      '/games/sudoku-flame-path',
      '/games/sudoku-pinocchio',
      '/games/sudoku-clone',
      '/games/sudoku-anti-clone',
      '/games/counting-circles',
      '/games/sudoku-parity-polyomino',
    ]),
  ],
  'sudokuHubShade': [
    HubModeSection('sudokuHubPictures', [
      '/games/puzzles?mode=Pattern',
      '/games/puzzles?mode=Mosaic',
      '/games/puzzles?mode=Unruly',
      '/games/world-no-four',
      '/games/world-crazy-pavement',
      '/games/world-go-stones',
      '/games/world-tawamurenga',
    ]),
    HubModeSection('sudokuHubIslands', [
      '/games/nurikabe',
      '/games/world-kurotto',
      '/games/world-physarum',
      '/games/world-island-nations',
      '/games/world-lakes',
      '/games/world-mochikoro',
      '/games/world-square-chain',
      '/games/world-dotted-chained-block',
      '/games/world-dotted-dominion',
      '/games/world-clone-wars',
      '/games/world-khanda-thrust',
      '/games/world-hexa-hungary',
      '/games/world-nurikabe-snakes',
    ]),
    HubModeSection('sudokuHubCaves', [
      '/games/puzzles?mode=Singles',
      '/games/puzzles?mode=Range',
      '/games/world-heyawake',
      '/games/world-cave',
      '/games/world-creek',
      '/games/world-oasis',
      '/games/world-futari',
      '/games/world-singular-cave',
      '/games/world-maximal-archipelago',
      '/games/world-quiet-hitori',
      '/games/world-three-rules',
      '/games/world-skyscrapers-hitori',
      '/games/world-invisible-hitori',
      '/games/street-map',
    ]),
    HubModeSection('sudokuHubWalls', [
      '/games/world-yin-yang',
      '/games/world-tapa',
      '/games/world-coral',
      '/games/world-islands',
      '/games/world-lits-size',
      '/games/world-cross-the-streams',
      '/games/world-aqre',
      '/games/world-lits',
      '/games/world-tapa-off-by-one',
      '/games/world-tapa-one-extra',
      '/games/world-tapa-no-squares',
      '/games/world-pata',
      '/games/world-tapa-white-fives',
      '/games/world-tapa-islands',
      '/games/world-tapa-possible',
      '/games/world-tapa-all-false',
      '/games/world-tapa-arrows',
      '/games/world-windows',
      '/games/world-dotted-windows',
      '/games/world-dotted-tapa',
      '/games/world-dotted-wall',
      '/games/world-invisible-tapa',
      '/games/world-black-hole-tapa',
      '/games/world-tapa-chess',
      '/games/world-tapa-guard',
      '/games/world-tapa-mastermind',
      '/games/world-aqre-stars',
      '/games/world-lits-stars',
      '/games/world-lits-guard',
      '/games/world-double-yin-yang',
      '/games/world-one-wall',
      '/games/world-cloned-canal-view',
      '/games/world-coded-puzzles',
      '/games/world-traitor-shading',
    ]),
  ],
  'sudokuHubPlace': [
    HubModeSection('sudokuHubStars', [
      '/games/cats',
      '/games/world-two-stars',
      '/games/world-binary-stars',
    ]),
    HubModeSection('sudokuHubTents', [
      '/games/puzzles?mode=Tents',
      '/games/tent-pairs',
      '/games/world-quad-tents',
    ]),
    HubModeSection('puzzlesMagnets', [
      '/games/puzzles?mode=Magnets',
      '/games/strip-magnets',
      '/games/world-invisible-magnets',
    ]),
    HubModeSection('sudokuHubLamps', [
      '/games/puzzles?mode=Light%20Up',
      '/games/world-total-akari',
      '/games/world-singular-akari',
    ]),
    HubModeSection('sudokuHubShips', [
      '/games/world-lighthouses',
      '/games/world-traitor-ships',
      '/games/rain-clouds',
    ]),
    HubModeSection('sudokuHubOther', [
      '/games/puzzles?mode=Undead',
      '/games/world-dosun-fuwari',
      '/games/world-walls',
      '/games/world-hexa-islands',
    ]),
  ],
  'sudokuHubNumbers': [
    HubModeSection('sudokuHubKakuro', [
      '/games/letter-kakuro',
      '/games/hex-kakuro',
      '/games/world-kakuro-stars',
      '/games/world-criss-cross',
      '/games/world-double-cross',
    ]),
    HubModeSection('sudokuHubLetters', [
      '/games/abc-second',
      '/games/abc-diagonal',
      '/games/abc-hexagon',
      '/games/world-doppelblock',
      '/games/world-nemo',
      '/games/world-x-sandwich',
      '/games/world-point-to-numbers',
      '/games/world-easy-123',
      '/games/world-easy-abc-stars',
      '/games/world-easy-clue-pool',
      '/games/world-quad-easy-abc',
      '/games/world-doppelblock-figures',
      '/games/world-from-1-to-20',
      '/games/world-candy-crush',
      '/games/world-magic-snail',
      '/games/number-location',
      '/games/easy-sums',
      '/games/product-search',
    ]),
    HubModeSection('sudokuHubNeighbours', [
      '/games/world-ripple-effect',
      '/games/world-suguru',
      '/games/world-different-neighbours',
      '/games/world-sukoro',
      '/games/world-double-ripple',
      '/games/world-ripple-suguru',
      '/games/honeycomb-differences',
      '/games/square-differences',
      '/games/figure-differences',
      '/games/exact-differences',
      '/games/world-chronological-order',
    ]),
  ],
  'sudokuHubRegions': [
    HubModeSection('puzzlesRectangles', [
      '/games/puzzles?mode=Rectangles',
      '/games/square-gardens',
      '/games/world-recto',
      '/games/world-square-jam',
      '/games/world-quad-square-jam',
      '/games/world-shikaku-flip',
      '/games/grid-ribbons',
    ]),
    HubModeSection('sudokuHubShapes', [
      '/games/world-five-cells',
      '/games/world-five-cells-deshon',
      '/games/world-heavy-dots',
      '/games/world-box-and-blob',
      '/games/world-fillomino-ring',
      '/games/world-double-fillomino',
      '/games/world-double-galaxies',
      '/games/world-pentominous-stars',
      '/games/world-star-builder',
      '/games/world-its-yours',
      '/games/world-sign-of-four',
      '/games/world-fillomino-hitori',
      '/games/world-doors',
      '/games/puzzles?mode=Palisade',
      '/games/puzzles?mode=Filling',
      '/games/world-araf',
    ]),
  ],
  'worldLineLogicFamily': [
    HubModeSection('worldLineLogicFamily', [
      '/games/world-kurarin',
      '/games/world-kurarin-kurotto',
      '/games/world-bhai-bahan',
      '/games/world-land-and-sea',
      '/games/world-mukonn-enn',
      '/games/world-quad-tapa-loop',
      '/games/world-quadruple-happiness',
      '/games/world-retsurin-coded',
      '/games/world-sentinels-coded',
      '/games/world-singular-bosnian-road',
      '/games/world-yajilin-stars',
      '/games/world-masyu-stars',
      '/games/world-achtelwenden',
      '/games/world-four-winds',
      '/games/world-four-winds-ring',
      '/games/world-four-winds-stars',
      '/games/world-double-rassi-silai',
      '/games/world-yin-yang-link',
      '/games/world-anglers',
      '/games/world-overlapping-squares',
      '/games/world-overlapping-rectangles',
      '/games/world-equal-segments',
      '/games/world-line-of-sight',
      '/games/world-polygraph',
      '/games/world-sheep-and-wolf',
    ]),
  ],
};

/// Ключи стоят данными, а не вызовом `L.t`: этот список собирает их в словарь.
const sudokuHubKeys = <String>[
  'sudoku', 'sudokuHubMain', 'sudokuHubFields', 'sudokuHubSigns', 'sudokuHubRules',
  'sudokuHubShade', 'sudokuHubPictures', 'sudokuHubIslands', 'sudokuHubCaves', 'sudokuHubWalls',
  'sudokuHubPlace', 'sudokuHubStars', 'sudokuHubTents', 'sudokuHubLamps', 'sudokuHubShips',
  'sudokuHubOther', 'sudokuHubNumbers', 'sudokuHubKakuro', 'sudokuHubLetters',
  'sudokuHubNeighbours', 'sudokuHubRegions', 'sudokuHubShapes', 'sudokuTowersTitle',
  'puzzlesMagnets', 'puzzlesRectangles', 'worldLineLogicFamily',
];

/// Игры «Тропы пазлов»: все головоломки раздела, кроме самих судоку (решение Дениса 01.01.2027:
/// тропа — это все игры и все уровни). Открывают её самые маленькие поля.
final puzzleTrailRoutes = <String>{
  ..._puzzleOpening,
  for (final MapEntry(key: family, value: sections)
      in sudokuHubSections.entries)
    if (family != 'sudoku')
      for (final section in sections) ...section.routes,
};

/// Порядок — от маленьких первых полей к большим (решение Дениса 01.01.2027: новичка
/// не встречать японским кроссвордом). Размер указан у первого уровня, не у обучения.
/// Первая игра ещё и «локомотив»: к ней тропа возвращает после трудной.
const _puzzleOpening = [
  '/games/world-sheep-and-wolf', // 4×4
  '/games/world-suguru', // 5×5
  '/games/world-yin-yang', // 5×5
  '/games/puzzles?mode=Undead', // 4×4
  '/games/puzzles?mode=Mosaic', // 3×3
  '/games/puzzles?mode=Singles', // 5×5
  '/games/puzzles?mode=Palisade', // 5×5
  '/games/nurikabe', // 5×5
  '/games/honeycomb-differences', // 13 клеток
  '/games/puzzles?mode=Magnets', // 6×5
  '/games/puzzles?mode=Rectangles', // 7×7
  '/games/puzzles?mode=Light%20Up', // 7×7
  '/games/abc-second', // 7×7
  '/games/puzzles?mode=Tents', // 8×8
  '/games/puzzles?mode=Unruly', // 8×8
  '/games/puzzles?mode=Filling', // 9×7
  '/games/puzzles?mode=Pattern', // 10×10
];

/// Собирает карточки хаба из прежних семей: у каждой игры остаются её вход, лесенка, поле и подписи.
final sudokuHubFamilies = <HubModeGroup>[
  for (final MapEntry(key: title, value: sections) in sudokuHubSections.entries)
    _family(title, sections, sudokuHubSources),
];

/// Карточки, которых нет в общем `hubs.json`.
final sudokuHubExtraCards = <HubCard>[
  for (final game in diogenLogicGames)
    if (game.parent == null) _logicCard(game),
];

/// Откуда у игр раздела берутся вход, лесенка, поле и подписи: прежние семьи.
final sudokuHubSources = <HubModeGroup>[
    HubModeGroup(
      'sudokuClassicStandalone',
      [
        '/games/sudoku-classic', '/games/sudoku-creasing', '/games/sudoku-alternating-stripes',
        '/games/sudoku-flame-path',
        '/games/sudoku-pinocchio',
        '/games/sudoku-clone',
        '/games/sudoku-anti-clone',
        ..._logicModes('/games/sudoku-classic').map((game) => game.route),
      ],
      nativeHomeRoutes: const {'/games/sudoku-classic'},
      extras: [
        ..._logicModes('/games/sudoku-classic').map(_logicCard),
        const HubCard(route: '/games/sudoku-flame-path', icon: 'grid',
            nameKey: 'diogenFlame', descKey: 'diogenFlameRule', type: null),
        const HubCard(route: '/games/sudoku-pinocchio', icon: 'grid',
            nameKey: 'diogenPinocchio', descKey: 'diogenPinocchioRule', type: null),
        const HubCard(route: '/games/sudoku-clone', icon: 'grid',
            nameKey: 'diogenClone', descKey: 'diogenCloneRule', type: null),
        const HubCard(route: '/games/sudoku-anti-clone', icon: 'grid',
            nameKey: 'diogenAntiClone', descKey: 'diogenAntiCloneRule', type: null),
        const HubCard(route: '/games/sudoku-creasing', icon: 'grid',
            nameKey: 'diogenCreasing', descKey: 'diogenCreasingRule', type: null),
        const HubCard(route: '/games/sudoku-alternating-stripes', icon: 'grid',
            nameKey: 'diogenStripe', descKey: 'diogenStripeRule', type: null),
      ],
    ),
    ...sudokuModeGroups,
    const HubModeGroup(
      'puzzlesTents', ['/games/puzzles?mode=Tents', '/games/tent-pairs'],
      nativeHomes: true,
      extras: [
        HubCard(route: '/games/tent-pairs', icon: 'extension-puzzle',
            nameKey: 'diogenTentPairs', descKey: 'diogenTentPairsRule', type: null),
      ],
    ),
    const HubModeGroup(
      'puzzlesMagnets', ['/games/puzzles?mode=Magnets', '/games/strip-magnets'],
      nativeHomes: true,
      extras: [
        HubCard(route: '/games/strip-magnets', icon: 'extension-puzzle',
            nameKey: 'diogenStripMagnets', descKey: 'diogenStripMagnetsRule',
            type: null),
      ],
    ),
    const HubModeGroup(
      'sudokuTowersTitle',
      [
        '/games/sudoku?mode=towers',
        '/games/puzzles?mode=Towers',
        '/games/tower-product',
        '/games/tower-minimax',
      ],
      extras: [
        HubCard(route: '/games/tower-minimax', icon: 'business',
            nameKey: 'diogenMinimax', descKey: 'diogenMinimaxRule', type: null),
        HubCard(route: '/games/tower-product', icon: 'business',
            nameKey: 'diogenTowerProduct', descKey: 'diogenTowerProductRule',
            type: null),
      ],
      nativeHomeRoutes: {'/games/sudoku?mode=towers'},
      modeDetails: {
        '/games/sudoku?mode=towers': 'sudokuHubDiffTowersNative',
        '/games/puzzles?mode=Towers': 'sudokuHubDiffTowersTatham',
      },
      modeExamples: {
        '/games/sudoku?mode=towers': TowersRuleExample(),
        '/games/puzzles?mode=Towers': TowersRuleExample(),
      },
    ),
    HubModeGroup(
      'sudokuUnequalTitle',
      [
        '/games/sudoku?mode=unequal',
        '/games/puzzles?mode=Unequal',
        ..._logicModes('/games/sudoku?mode=unequal').map((game) => game.route),
      ],
      extras: _logicModes('/games/sudoku?mode=unequal').map(_logicCard).toList(),
      nativeHomeRoutes: const {'/games/sudoku?mode=unequal'},
      modeDetails: const {
        '/games/sudoku?mode=unequal': 'sudokuHubDiffUnequalNative',
        '/games/puzzles?mode=Unequal': 'sudokuHubDiffUnequalTatham',
      },
    ),
    _logicFamily('sudokuModeKiller', '/games/sudoku?mode=killer', setup: true),
    _logicFamily('puzzlesKeen', '/games/puzzles?mode=Keen', setup: true),
    _logicFamily('puzzlesRange', '/games/puzzles?mode=Range', setup: true),
    _logicFamily('puzzlesFilling', '/games/puzzles?mode=Filling', setup: true),
    _logicFamily('puzzlesPattern', '/games/puzzles?mode=Pattern', setup: true),
    _logicFamily('diogenHoneycomb', '/games/honeycomb-differences'),
    _logicFamily('diogenAbcSecond', '/games/abc-second'),
];

HubCard _logicCard(DiogenLogicGame game) => HubCard(
  route: game.route,
  icon: game.icon,
  nameKey: game.nameKey,
  descKey: game.ruleKey,
  levelKey: game.gameId,
  type: null,
);

Iterable<DiogenLogicGame> _logicModes(String parent) =>
    diogenLogicGames.where((game) => game.parent == parent);

HubModeGroup _logicFamily(String title, String parent, {bool setup = false}) {
  final children = _logicModes(parent).toList();
  return HubModeGroup(
    title,
    [parent, ...children.map((game) => game.route)],
    extras: children.map(_logicCard).toList(),
    nativeHomeRoutes: setup ? {parent} : const {},
  );
}

HubModeGroup _family(
  String title,
  List<HubModeSection> sections,
  List<HubModeGroup> from,
) {
  final routes = [for (final section in sections) ...section.routes];
  final mine = routes.toSet();
  Map<String, T> pick<T>(Map<String, T> Function(HubModeGroup) of) => {
    for (final group in from)
      for (final MapEntry(:key, :value) in of(group).entries)
        if (mine.contains(key)) key: value,
  };
  return HubModeGroup(
    title,
    routes,
    pickerProgression: routes,
    sections: sections.length > 1 ? sections : const [],
    extras: [
      for (final group in from)
        for (final card in group.extras)
          if (mine.contains(card.route)) card,
    ],
    modeDetails: pick((g) => g.modeDetails),
    modeExamples: pick((g) => g.modeExamples),
    setupLevelLimits: pick((g) => g.setupLevelLimits),
    previewAboveModes: true,
    previewRoutes: {
      for (final group in from)
        if (group.previewAboveModes)
          for (final route in group.routes)
            if (mine.contains(route) &&
                (group.previewRoutes?.contains(route) ?? true))
              route,
    },
    nativeHomeRoutes: {
      for (final group in from)
        for (final route in group.routes)
          if (mine.contains(route) &&
              (group.nativeHomes || group.nativeHomeRoutes.contains(route)))
            route,
    },
  );
}
