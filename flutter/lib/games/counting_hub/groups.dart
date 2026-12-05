import '../../shell/hub_screen.dart';
import '../sum_mixed/route.dart';

const numberRunFreeRoute = '/games/number-run?runMode=free';

/// One card per family. Only the entrances merge; each route still has its
/// own game, save, ladder and direct workout entry.
const countingModeGroups = [
  HubModeGroup(
    'suiteSum',
    ['/games/counter', '/games/number-bonds', sumMixedRoute],
    nativeHomes: true,
    modeLabels: {'/games/counter': 'suiteModeSpeed'},
    modeDescriptions: {
      '/games/counter': 'counterHint',
      '/games/number-bonds': 'numberBondsDesc',
      sumMixedRoute: 'sumMixedRuleChanges',
    },
    art: {'/games/number-bonds': 'assets/game_icons/number_bonds.webp'},
    extras: [
      HubCard(
        route: '/games/number-bonds',
        icon: 'add-circle',
        nameKey: 'suiteModeComposition',
        descKey: 'numberBondsIntroDesc',
        type: null,
        levelKey: 'number_bonds',
      ),
      HubCard(
        route: sumMixedRoute,
        icon: 'shuffle',
        nameKey: 'suiteModeMixed',
        descKey: 'suiteSumDesc',
        type: null,
        levelKey: 'sum_mixed',
      ),
    ],
  ),
  HubModeGroup(
    'numberRun',
    ['/games/number-run', numberRunFreeRoute],
    nativeHomes: true,
    modeLabels: {'/games/number-run': 'sudokuModeLevels'},
    modeDescriptions: {'/games/number-run': 'numberRunLevelsHint'},
    unrankedRoutes: {numberRunFreeRoute},
    extras: [
      HubCard(
        route: numberRunFreeRoute,
        icon: 'trending-up',
        nameKey: 'sudokuModeFree',
        descKey: 'numberRunMarathonHint',
        type: null,
      ),
    ],
  ),
  HubModeGroup('countingBlockEstimate', [
    '/games/math-slider', // 02
    '/games/math-sprint', // 04
  ], nativeHomes: true),
  HubModeGroup('countingGroupShade', [
    '/games/puzzles?mode=Mosaic', // 08
    '/games/puzzles?mode=Pattern', // 09 (Nonogram)
  ]),
  HubModeGroup('countingGroupPartition', [
    '/games/puzzles?mode=Rectangles', // 14
    '/games/puzzles?mode=Palisade', // 15
  ]),
  HubModeGroup('countingBlockPlacement', [
    '/games/puzzles?mode=Light%20Up', // 11
    '/games/puzzles?mode=Tents', // 12
    '/games/puzzles?mode=Magnets', // 13
  ]),
];

final countingSections = [
  HubGridSection([for (final group in countingModeGroups) group.routes.first]),
];
