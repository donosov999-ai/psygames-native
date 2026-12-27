import '../../shell/hub_screen.dart';
import '../cube_route/screen.dart';
import '../flip/switch_panel.dart';
import '../navigator/cardinal_routes.dart';
import '../navigator/dice_route.dart';
import '../navigator/hex_routes.dart';
import '../navigator/jump_sums.dart';
import '../spatial_lab/hex_arrows.dart';
import '../spatial_cuts/screen.dart';
import '../spatial_cuts/hex_reassembly.dart';
import '../spatial_cuts/digit_reassembly.dart';
import '../spatial_cuts/triangular_screen.dart';
import '../spatial_lab/tile_variants.dart';
import '../spatial_snakes/screen.dart';
import '../spatial_hex_loops/screen.dart';
import '../spatial_loop_editor/screen.dart';
import '../spatial_symmetry/screen.dart';
import '../spatial_prime_snakes/screen.dart';
import '../spatial_arrow_loop/screen.dart';
import '../spatial_cuboid_snakes/screen.dart';
import '../spatial_unique_route/screen.dart';

/// Presentation only. The original routes still own their boards and saves.
/// Order follows the numbered review sheet approved for «Пространство».
const spatialModeGroups = [
  HubModeGroup(
    'puzzlesNet',
    [
      '/games/spatial-lab?mode=net', // 03
      '/games/puzzles?mode=Net', // 17
      '/games/spatial-lab?mode=netslide', // 03Б
      '/games/puzzles?mode=Netslide', // 18
      slidePipeRoute,
    ],
    nativeHomeRoutes: {
      '/games/spatial-lab?mode=net',
      '/games/spatial-lab?mode=netslide',
      slidePipeRoute,
    },
    extras: [
      HubCard(
        route: slidePipeRoute,
        icon: 'git-network',
        nameKey: 'spatialSlidePipe',
        descKey: 'spatialSlidePipeRules',
        type: null,
        levelKey: slidePipeLevelKey,
      ),
      HubCard(
        route: '/games/spatial-lab?mode=netslide',
        icon: 'git-network',
        nameKey: 'spatialNetslide',
        descKey: 'spatialLabRulesNetslide',
        type: null,
        levelKey: 'spatial_lab_netslide',
      ),
    ],
  ),
  HubModeGroup(
    'spatialGroupNumbers',
    [
      '/games/spatial-lab?mode=twiddle', // 02
      '/games/puzzles?mode=Twiddle', // 19
      hexArrowsRoute,
      '/games/spatial-lab?mode=sixteen', // 02Б
      '/games/puzzles?mode=Sixteen', // 20
      '/games/puzzles?mode=Fifteen', // 21
      keypadRoute,
    ],
    nativeHomeRoutes: {
      '/games/spatial-lab?mode=twiddle',
      '/games/spatial-lab?mode=sixteen',
      keypadRoute,
      hexArrowsRoute,
    },
    extras: [
      HubCard(
        route: hexArrowsRoute,
        icon: 'refresh',
        nameKey: 'spatialHexArrows',
        descKey: 'spatialHexArrowsRules',
        type: null,
        levelKey: hexArrowsLevelKey,
      ),
      HubCard(
        route: keypadRoute,
        icon: 'apps',
        nameKey: 'spatialKeypadSwap',
        descKey: 'spatialKeypadSwapRules',
        type: null,
        levelKey: keypadLevelKey,
      ),
      HubCard(
        route: '/games/spatial-lab?mode=sixteen',
        icon: 'swap-horizontal',
        nameKey: 'spatialSixteen',
        descKey: 'spatialLabRulesSixteen',
        type: null,
        levelKey: 'spatial_lab_sixteen',
      ),
    ],
  ),
  HubModeGroup(
    'puzzlesFlip',
    ['/games/puzzles?mode=Flip', switchPanelRoute],
    nativeHomeRoutes: {switchPanelRoute},
    extras: [
      HubCard(
        route: switchPanelRoute,
        icon: 'contrast',
        nameKey: 'flipSwitchPanel',
        descKey: 'flipSwitchPanelRules',
        type: null,
        levelKey: switchPanelLevelKey,
      ),
    ],
  ),
  HubModeGroup(
    'puzzlesCube',
    ['/games/puzzles?mode=Cube', markedCubeRoute, numberedCubeRoute],
    nativeHomeRoutes: {markedCubeRoute, numberedCubeRoute},
    extras: [
      HubCard(
        route: markedCubeRoute,
        icon: 'cube',
        nameKey: 'cubeMarkedRoute',
        descKey: 'cubeMarkedRouteRules',
        type: null,
        levelKey: markedCubeLevelKey,
      ),
      HubCard(
        route: numberedCubeRoute,
        icon: 'cube',
        nameKey: 'cubeFaceRoute',
        descKey: 'cubeFaceRouteRules',
        type: null,
        levelKey: numberedCubeLevelKey,
      ),
    ],
  ),
  HubModeGroup(
    'navigator',
    [
      '/games/navigator',
      hexCycleRoute,
      jumpSumsRoute,
      hexRallyRoute,
      stoneRoute,
      columnMazeRoute,
      diceRoute,
    ],
    nativeHomeRoutes: {
      '/games/navigator',
      hexCycleRoute,
      jumpSumsRoute,
      hexRallyRoute,
      stoneRoute,
      columnMazeRoute,
      diceRoute,
    },
    extras: [
      HubCard(
        route: stoneRoute,
        icon: 'map',
        nameKey: 'navigatorStoneRoute',
        descKey: 'navigatorStoneRouteRules',
        type: null,
        levelKey: stoneLevelKey,
      ),
      HubCard(
        route: columnMazeRoute,
        icon: 'map',
        nameKey: 'navigatorColumnMaze',
        descKey: 'navigatorColumnMazeRules',
        type: null,
        levelKey: columnMazeLevelKey,
      ),
      HubCard(
        route: diceRoute,
        icon: 'map',
        nameKey: 'navigatorDiceRoute',
        descKey: 'navigatorDiceRouteRules',
        type: null,
        levelKey: diceRouteLevelKey,
      ),
      HubCard(
        route: hexCycleRoute,
        icon: 'map',
        nameKey: 'navigatorHexCycle',
        descKey: 'navigatorHexCycleRules',
        type: null,
        levelKey: hexCycleLevelKey,
      ),
      HubCard(
        route: hexRallyRoute,
        icon: 'map',
        nameKey: 'navigatorHexRally',
        descKey: 'navigatorHexRallyRules',
        type: null,
        levelKey: hexRallyLevelKey,
      ),
      HubCard(
        route: jumpSumsRoute,
        icon: 'map',
        nameKey: 'navigatorJumpSums',
        descKey: 'navigatorJumpSumsRules',
        type: null,
        levelKey: jumpSumsLevelKey,
      ),
    ],
  ),
  HubModeGroup(
    'spatialCutFamily',
    [
      fewestCutsRoute,
      tenCutsRoute,
      cornerCutsRoute,
      arithmeticCutsRoute,
      similarCutsRoute,
      hexReassemblyRoute,
      digitReassemblyRoute,
    ],
    nativeHomeRoutes: {
      fewestCutsRoute,
      tenCutsRoute,
      cornerCutsRoute,
      arithmeticCutsRoute,
      similarCutsRoute,
      hexReassemblyRoute,
      digitReassemblyRoute,
    },
    extras: [
      HubCard(
        route: arithmeticCutsRoute,
        icon: 'cut',
        nameKey: 'spatialArithmeticCuts',
        descKey: 'spatialArithmeticCutsRules',
        type: null,
        levelKey: arithmeticCutsLevelKey,
      ),
      HubCard(
        route: digitReassemblyRoute,
        icon: 'cut',
        nameKey: 'spatialDigitReassembly',
        descKey: 'spatialDigitReassemblyRules',
        type: null,
        levelKey: digitReassemblyKey,
      ),
      HubCard(
        route: hexReassemblyRoute,
        icon: 'cut',
        nameKey: 'spatialHexReassembly',
        descKey: 'spatialHexReassemblyRules',
        type: null,
        levelKey: hexReassemblyKey,
      ),
      HubCard(
        route: similarCutsRoute,
        icon: 'cut',
        nameKey: 'spatialSimilarCuts',
        descKey: 'spatialSimilarCutsRules',
        type: null,
        levelKey: similarCutsLevelKey,
      ),
      HubCard(
        route: fewestCutsRoute,
        icon: 'cut',
        nameKey: 'spatialFewestCuts',
        descKey: 'spatialFewestCutsRules',
        type: null,
        levelKey: fewestCutsLevelKey,
      ),
      HubCard(
        route: tenCutsRoute,
        icon: 'cut',
        nameKey: 'spatialTenCuts',
        descKey: 'spatialTenCutsRules',
        type: null,
        levelKey: tenCutsLevelKey,
      ),
      HubCard(
        route: cornerCutsRoute,
        icon: 'cut',
        nameKey: 'spatialCornerCuts',
        descKey: 'spatialCornerCutsRules',
        type: null,
        levelKey: cornerCutsLevelKey,
      ),
    ],
  ),
  HubModeGroup(
    'spatialGroupLoops',
    [
      '/games/puzzles?mode=Loopy', // 11
      '/games/puzzles?mode=Pearl', // 12
      hiddenSnakeRoute,
      primeSnakesRoute,
      cuboidSnakesRoute,
      arrowLoopRoute,
      stripedSnakeRoute,
      countedLoopRoute,
      honeycombLoopsRoute,
      markedHexLoopRoute,
      cityWallRoute,
      robotLoopRoute,
      sectionSnakeRoute,
      symmetricLineRoute,
      cubeNumberLoopRoute,
    ],
    nativeHomeRoutes: {
      hiddenSnakeRoute,
      primeSnakesRoute,
      cuboidSnakesRoute,
      arrowLoopRoute,
      stripedSnakeRoute,
      countedLoopRoute,
      honeycombLoopsRoute,
      markedHexLoopRoute,
      cityWallRoute,
      robotLoopRoute,
      sectionSnakeRoute,
      symmetricLineRoute,
      cubeNumberLoopRoute,
    },
    extras: [
      HubCard(
        route: symmetricLineRoute,
        icon: 'git-network',
        nameKey: 'spatialSymmetricLine',
        descKey: 'spatialSymmetricRules',
        type: null,
        levelKey: symmetricLineKey,
      ),
      HubCard(
        route: sectionSnakeRoute,
        icon: 'git-network',
        nameKey: 'spatialSectionSnake',
        descKey: 'spatialSectionSnakeRules',
        type: null,
        levelKey: sectionSnakeKey,
      ),
      HubCard(
        route: cubeNumberLoopRoute,
        icon: 'git-network',
        nameKey: 'spatialCubeNumberLoop',
        descKey: 'spatialCubeNumberLoopRules',
        type: null,
        levelKey: cubeNumberLoopKey,
      ),
      HubCard(
        route: robotLoopRoute,
        icon: 'git-network',
        nameKey: 'spatialRobotLoop',
        descKey: 'spatialRobotLoopRules',
        type: null,
        levelKey: robotLoopKey,
      ),
      HubCard(
        route: cityWallRoute,
        icon: 'git-network',
        nameKey: 'spatialCityWall',
        descKey: 'spatialCityWallRules',
        type: null,
        levelKey: cityWallKey,
      ),
      HubCard(
        route: markedHexLoopRoute,
        icon: 'git-network',
        nameKey: 'spatialMarkedHexLoop',
        descKey: 'spatialMarkedHexLoopRules',
        type: null,
        levelKey: markedHexLoopKey,
      ),
      HubCard(
        route: honeycombLoopsRoute,
        icon: 'git-network',
        nameKey: 'spatialHoneycombLoops',
        descKey: 'spatialHoneycombLoopsRules',
        type: null,
        levelKey: honeycombLoopsKey,
      ),
      HubCard(
        route: arrowLoopRoute,
        icon: 'arrow-forward',
        nameKey: 'spatialArrowLoop',
        descKey: 'spatialArrowLoopRules',
        type: null,
        levelKey: arrowLoopKey,
      ),
      HubCard(
        route: cuboidSnakesRoute,
        icon: 'cube',
        nameKey: 'spatialCuboidSnakes',
        descKey: 'spatialCuboidSnakesRules',
        type: null,
        levelKey: cuboidSnakesKey,
      ),
      HubCard(
        route: primeSnakesRoute,
        icon: 'git-network',
        nameKey: 'spatialPrimeSnakes',
        descKey: 'spatialPrimeSnakesRules',
        type: null,
        levelKey: primeSnakesKey,
      ),
      HubCard(
        route: hiddenSnakeRoute,
        icon: 'git-network',
        nameKey: 'spatialHiddenSnake',
        descKey: 'spatialHiddenSnakeRules',
        type: null,
        levelKey: hiddenSnakeKey,
      ),
      HubCard(
        route: stripedSnakeRoute,
        icon: 'git-network',
        nameKey: 'spatialStripedSnake',
        descKey: 'spatialStripedSnakeRules',
        type: null,
        levelKey: stripedSnakeKey,
      ),
      HubCard(
        route: countedLoopRoute,
        icon: 'git-network',
        nameKey: 'spatialCountedLoop',
        descKey: 'spatialCountedLoopRules',
        type: null,
        levelKey: countedLoopKey,
      ),
    ],
  ),
  HubModeGroup(
    'oneLine',
    ['/games/one-line', uniqueRoute],
    nativeHomeRoutes: {'/games/one-line', uniqueRoute},
    extras: [
      HubCard(
        route: uniqueRoute,
        icon: 'git-network',
        nameKey: 'spatialUniqueRoute',
        descKey: 'spatialUniqueRules',
        type: null,
        levelKey: uniqueRouteLevelKey,
      ),
    ],
  ),
  HubModeGroup(
    'spatialGroupExit',
    [
      '/games/puzzles?mode=Slide', // 04
      '/games/traffic-jam', // 25
    ],
    nativeHomeRoutes: {'/games/traffic-jam'},
  ),
];
