import '../../shell/hub_screen.dart';
import '../sum_mixed/route.dart';

const numberRunFreeRoute = '/games/number-run?runMode=free';

/// Groups from the approved numbered review. Only their hub entries merge:
/// workouts and saves still use the original game routes and level keys.
const countingModeGroups = [
  HubModeGroup(
    'suiteSum',
    ['/games/counter', '/games/number-bonds', sumMixedRoute],
    modeLabels: {'/games/counter': 'suiteModeSpeed'},
    modeDescriptions: {'/games/counter': 'counterIntroDesc'},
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
  HubModeGroup('countingGroupShade', [
    '/games/puzzles?mode=Mosaic', // 08
    '/games/puzzles?mode=Pattern', // 09 (Nonogram)
  ]),
  HubModeGroup('countingGroupPartition', [
    '/games/puzzles?mode=Rectangles', // 14
    '/games/puzzles?mode=Palisade', // 15
  ]),
];

const countingSections = [
  HubGridSection(['/games/counter', '/games/number-run']),
  HubGridSection([
    '/games/math-slider',
    '/games/math-sprint',
  ], titleKey: 'countingBlockEstimate'),
  HubGridSection([
    '/games/puzzles?mode=Mosaic',
    '/games/puzzles?mode=Rectangles',
  ]),
  HubGridSection([
    '/games/puzzles?mode=Light%20Up',
    '/games/puzzles?mode=Tents',
    '/games/puzzles?mode=Magnets',
  ], titleKey: 'countingBlockPlacement'),
];
