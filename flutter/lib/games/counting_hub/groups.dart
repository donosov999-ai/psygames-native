import '../../shell/hub_screen.dart';
import '../matchstick_math/screen.dart' show matchstickRomanRoute;
import '../sum_mixed/route.dart';
import '../suguru_dice/screen.dart' show suguruDiceGameId, suguruDiceRoute;
import '../invisible_mathrax/screen.dart'
    show invisibleMathraxGameId, invisibleMathraxRoute;
import '../long_division/screen.dart'
    show longDivisionGameId, longDivisionRoute;
import '../poker_divider/screen.dart'
    show pokerDividerGameId, pokerDividerRoute;
import '../mine_field/screen.dart' show mineFieldGameId, mineFieldRoute;
import '../linesweeper/screen.dart' show linesweeperGameId, linesweeperRoute;
import '../linesweeper_pair/screen.dart'
    show linesweeperPairGameId, linesweeperPairRoute;

const numberRunFreeRoute = '/games/number-run?runMode=free';

/// One card per family. Only the entrances merge; each route still has its
/// own game, save, ladder and direct workout entry.
const countingModeGroups = [
  HubModeGroup(
    'suiteSum',
    [
      '/games/counter',
      '/games/number-bonds',
      sumMixedRoute,
      '/games/kakurasu',
      '/games/darts',
      '/games/products',
      '/games/kakuro',
      '/games/largest-number',
      '/games/summon',
    ],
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
        route: '/games/summon',
        icon: 'calculator',
        nameKey: 'worldSummon',
        descKey: 'worldSummonRule',
        type: null,
        levelKey: 'summon',
      ),
      HubCard(
        route: '/games/largest-number',
        icon: 'grid',
        nameKey: 'worldLargestNumber',
        descKey: 'worldLargestNumberRule',
        type: null,
        levelKey: 'largest_number',
      ),
      HubCard(
        route: '/games/kakuro',
        icon: 'grid',
        nameKey: 'worldKakuro',
        descKey: 'worldKakuroRule',
        type: null,
        levelKey: 'kakuro',
      ),
      HubCard(
        route: '/games/products',
        icon: 'calculator',
        nameKey: 'worldProducts',
        descKey: 'worldProductsRule',
        type: null,
        levelKey: 'products',
      ),
      HubCard(
        route: '/games/darts',
        icon: 'radio',
        nameKey: 'worldDarts',
        descKey: 'worldDartsRule',
        type: null,
        levelKey: 'darts',
      ),
      HubCard(
        route: '/games/kakurasu',
        icon: 'grid',
        nameKey: 'worldKakurasu',
        descKey: 'worldKakurasuRule',
        type: null,
        levelKey: 'kakurasu',
      ),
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
  HubModeGroup(
    'countingBlockEstimate',
    [
      '/games/math-slider', // 02
      '/games/math-sprint', // 04
      '/games/math-sprint?mode=flash-sum',
      '/games/math-sprint?mode=decimal-roots',
      '/games/math-sprint?mode=signed-expressions',
      '/games/math-sprint?mode=digit-filter',
      '/games/math-sprint?mode=fraction-compare',
      '/games/math-sprint?mode=largest-result',
      '/games/math-sprint?mode=closest-denominator',
      '/games/math-sprint?mode=fraction-sum',
      '/games/math-sprint?mode=product-root',
      '/games/math-sprint?mode=division-remainder',
      '/games/math-sprint?mode=product-check',
      '/games/arithmetic-square',
      '/games/tomtom',
      longDivisionRoute,
      '/games/dice-poker',
      pokerDividerRoute,
      invisibleMathraxRoute,
      '/games/number-pyramid',
      '/games/balanced-parity',
      suguruDiceRoute,
    ],
    nativeHomes: true,
    extras: [
      HubCard(route: '/games/math-sprint?mode=flash-sum', icon: 'flash', nameKey: 'champFlashTitle',
        descKey: 'champFlashRule', type: null, levelKey: 'flash_sum'),
      HubCard(route: '/games/math-sprint?mode=decimal-roots', icon: 'calculator', nameKey: 'champRootsTitle',
        descKey: 'champRootsRule', type: null, levelKey: 'decimal_roots'),
      HubCard(route: '/games/math-sprint?mode=signed-expressions', icon: 'calculator', nameKey: 'champSignedTitle',
        descKey: 'champSignedRule', type: null, levelKey: 'signed_expressions'),
      HubCard(route: '/games/math-sprint?mode=digit-filter', icon: 'filter', nameKey: 'champDigitsTitle',
        descKey: 'champDigitsRule', type: null, levelKey: 'digit_filter'),
      HubCard(
        route: '/games/math-sprint?mode=fraction-compare',
        icon: 'calculator',
        nameKey: 'champFractionCompareTitle',
        descKey: 'champFractionCompareRule',
        type: null,
        levelKey: 'fraction_compare',
      ),
      HubCard(
        route: '/games/math-sprint?mode=largest-result',
        icon: 'calculator',
        nameKey: 'champLargestResultTitle',
        descKey: 'champLargestResultRule',
        type: null,
        levelKey: 'largest_result',
      ),
      HubCard(
        route: '/games/math-sprint?mode=closest-denominator',
        icon: 'calculator',
        nameKey: 'champDenominatorTitle',
        descKey: 'champDenominatorRule',
        type: null,
        levelKey: 'closest_denominator',
      ),
      HubCard(
        route: '/games/math-sprint?mode=fraction-sum',
        icon: 'calculator',
        nameKey: 'champFractionSumTitle',
        descKey: 'champFractionSumRule',
        type: null,
        levelKey: 'fraction_sum',
      ),
      HubCard(
        route: '/games/math-sprint?mode=product-root',
        icon: 'calculator',
        nameKey: 'champProductRootTitle',
        descKey: 'champProductRootRule',
        type: null,
        levelKey: 'product_root',
      ),
      HubCard(
        route: '/games/math-sprint?mode=division-remainder',
        icon: 'calculator',
        nameKey: 'champRemainderTitle',
        descKey: 'champRemainderRule',
        type: null,
        levelKey: 'division_remainder',
      ),
      HubCard(
        route: '/games/math-sprint?mode=product-check',
        icon: 'calculator',
        nameKey: 'champProductCheckTitle',
        descKey: 'champProductCheckRule',
        type: null,
        levelKey: 'product_check',
      ),
      HubCard(
        route: '/games/tomtom',
        icon: 'calculator',
        nameKey: 'worldTomTom',
        descKey: 'worldTomTomRule',
        type: null,
        levelKey: 'tomtom',
      ),
      HubCard(
        route: longDivisionRoute,
        icon: 'calculator',
        nameKey: 'worldLongDivision',
        descKey: 'worldLongDivisionRule',
        type: null,
        levelKey: longDivisionGameId,
      ),
      HubCard(
        route: '/games/dice-poker',
        icon: 'grid',
        nameKey: 'worldDicePoker',
        descKey: 'worldDicePokerRule',
        type: null,
        levelKey: 'dice_poker',
      ),
      HubCard(
        route: pokerDividerRoute,
        icon: 'grid',
        nameKey: 'worldPokerDivider',
        descKey: 'worldPokerDividerRule',
        type: null,
        levelKey: pokerDividerGameId,
      ),
      HubCard(
        route: invisibleMathraxRoute,
        icon: 'grid',
        nameKey: 'worldInvisibleMathrax',
        descKey: 'worldInvisibleMathraxRule',
        type: null,
        levelKey: invisibleMathraxGameId,
      ),
      HubCard(
        route: '/games/number-pyramid',
        icon: 'grid',
        nameKey: 'worldNumberPyramid',
        descKey: 'worldNumberPyramidRule',
        type: null,
        levelKey: 'number_pyramid',
      ),
      HubCard(
        route: '/games/balanced-parity',
        icon: 'grid',
        nameKey: 'worldBalancedParity',
        descKey: 'worldBalancedParityRule',
        type: null,
        levelKey: 'balanced_parity',
      ),
      HubCard(
        route: suguruDiceRoute,
        icon: 'grid',
        nameKey: 'worldSuguruDice',
        descKey: 'worldSuguruDiceRule',
        type: null,
        levelKey: suguruDiceGameId,
      ),
      HubCard(
        route: '/games/arithmetic-square',
        icon: 'calculator',
        nameKey: 'worldArithmeticSquare',
        descKey: 'worldArithmeticSquareRule',
        type: null,
        levelKey: 'arithmetic_square',
      ),
    ],
  ),
  HubModeGroup(
    'matchstickMath',
    ['/games/matchstick-math', matchstickRomanRoute],
    nativeHomes: true,
    extras: [
      HubCard(
        route: matchstickRomanRoute,
        icon: 'flash',
        nameKey: 'matchstickRomanTitle',
        descKey: 'matchstickMathDesc',
        levelKey: 'matchstick_math_roman',
        type: null,
      ),
    ],
  ),
];

// The same modes are discoverable in the hub and the trail roster.
const countingTrailModeGroups = [...countingModeGroups, coloredMinesGroup];

const coloredMinesGroup = HubModeGroup(
  'puzzlesMines',
  [
    '/games/puzzles?mode=Mines',
    '/games/colored-mines',
    mineFieldRoute,
    linesweeperRoute,
    linesweeperPairRoute,
  ],
  nativeHomes: true,
  extras: [
    HubCard(
      route: linesweeperPairRoute,
      icon: 'warning',
      nameKey: 'worldLinesweeperPair',
      descKey: 'worldLinesweeperPairRule',
      type: null,
      levelKey: linesweeperPairGameId,
    ),
    HubCard(
      route: linesweeperRoute,
      icon: 'route',
      nameKey: 'worldLinesweeper',
      descKey: 'worldLinesweeperRule',
      type: null,
      levelKey: linesweeperGameId,
    ),
    HubCard(
      route: mineFieldRoute,
      icon: 'warning',
      nameKey: 'worldMineField',
      descKey: 'worldMineFieldRule',
      type: null,
      levelKey: mineFieldGameId,
    ),
    HubCard(
      route: '/games/colored-mines',
      icon: 'warning',
      nameKey: 'diogenColoredMines',
      descKey: 'diogenColoredMinesRule',
      type: null,
    ),
  ],
);
