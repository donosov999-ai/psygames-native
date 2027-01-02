import '../../shell/hub_screen.dart';
import '../cube_route/mode.dart';
import '../cube_route/screen.dart' show markedCubeBoards, numberedCubeBoards;
import '../dots_connect/level_bank.dart';
import '../flip/switch_panel.dart';
import '../navigator/cardinal_routes.dart';
import '../navigator/route_challenges/model.dart';
import '../navigator/route_challenges/screen.dart';
import '../navigator/route_programs/model.dart';
import '../navigator/route_programs/screen.dart';
import '../navigator/route_networks/model.dart';
import '../navigator/route_networks/screen.dart';
import '../navigator/spatial_workshop/model.dart';
import '../navigator/spatial_workshop/screen.dart';
import '../navigator/dice_route.dart';
import '../navigator/hex_routes.dart';
import '../navigator/jump_sums.dart';
import '../spatial_lab/hex_arrows.dart';
import '../spatial_cuts/screen.dart';
import '../spatial_cuts/grid_cuts.dart';
import '../spatial_cuts/hex_reassembly.dart';
import '../spatial_cuts/digit_reassembly.dart';
import '../spatial_cuts/triangular_screen.dart';
import '../spatial_cuts/triangular_cuts.dart';
import '../spatial_lab/tile_variants.dart';
import '../spatial_snakes/screen.dart';
import '../spatial_hex_loops/screen.dart';
import '../spatial_loop_editor/screen.dart';
import '../spatial_symmetry/screen.dart';
import '../spatial_prime_snakes/screen.dart';
import '../spatial_arrow_loop/screen.dart';
import '../spatial_cuboid_snakes/screen.dart';
import '../spatial_unique_route/screen.dart';
import '../world_loops/families.dart';
import '../world_loops/hub_cards.dart';
import 'loop_family_previews.dart';

const _cubePickerRoutes = [
  classicCubeRoute,
  markedCubeRoute,
  numberedCubeRoute,
];

// Keep the existing card anchor so saved hub entry points still resolve.
const spatialSnakeFamilyRoute = '/games/dots-connect';

// Titles and rule keys read through mode metadata must survive dictionary
// regeneration just like direct L.t calls.
const spatialModeCatalogKeys = <String>[
  'navigatorColumnMaze',
  'navigatorColumnMazeRules',
  'navigationLeft',
  'navigationLeftRules',
  'navigationSafe',
  'navigationSafeRules',
  'programBoardArrows',
  'programBoardArrowsRules',
  'programShared',
  'programSharedRules',
  'programGates',
  'programGatesRules',
  'programForks',
  'programForksRules',
  'networkRailFlow',
  'networkRailFlowRules',
  'networkRegionBorders',
  'networkRegionBordersRules',
  'networkLayerCrossing',
  'networkLayerCrossingRules',
  'networkBurningBridges',
  'networkBurningBridgesRules',
  'networkPipeBudget',
  'networkPipeBudgetRules',
  'networkReverse',
  'networkReverseRules',
  'networkCheckpoint',
  'networkCheckpointRules',
  'networkDrawings',
  'networkDrawingsRules',
  'networkComplement',
  'networkComplementRules',
  'workshopBeacons',
  'workshopBeaconsRules',
  'workshopMasks',
  'workshopMasksRules',
  'workshopGravity',
  'workshopGravityRules',
  'workshopRollers',
  'workshopRollersRules',
  'workshopPaint',
  'workshopPaintRules',
  'workshopSeeker',
  'workshopSeekerRules',
  'workshopPairs',
  'workshopPairsRules',
  'workshopStrokes',
  'workshopStrokesRules',
  'workshopAssembly',
  'workshopAssemblyRules',
  'workshopCounts',
  'workshopCountsRules',
  'workshopPixels',
  'workshopPixelsRules',
  'archiveTree',
  'archiveTreeRules',
  'archiveTraces',
  'archiveTracesRules',
  'archiveRouteRead',
  'archiveRouteReadRules',
  'archiveParts',
  'archivePartsRules',
  'archivePyramid',
  'archivePyramidRules',
  'archiveKeys',
  'archiveKeysRules',
  'archiveFlowers',
  'archiveFlowersRules',
  'archiveBuilding',
  'archiveBuildingRules',
  'archiveSeparator',
  'archiveSeparatorRules',
  'archiveTokens',
  'archiveTokensRules',
  'archiveLamps',
  'archiveLampsRules',
  'archiveSupplies',
  'archiveSuppliesRules',
  'archiveZones',
  'archiveZonesRules',
  'archiveBricks',
  'archiveBricksRules',
  'archiveBalloons',
  'archiveBalloonsRules',
  'archiveTileLanguage',
  'archiveTileLanguageRules',
  'navigatorHexCycle',
  'navigatorHexCycleRules',
  'navigatorHexRally',
  'navigatorHexRallyRules',
  'navigatorStoneRoute',
  'navigatorStoneRouteRules',
  'spatialArithmeticCuts',
  'spatialArithmeticCutsRules',
  'spatialCornerCutsRules',
  'spatialCountedLoopRules',
  'spatialFewestCutsRules',
  'spatialHiddenSnakeRules',
  'spatialHoneycombLoops',
  'spatialHoneycombLoopsRules',
  'spatialMarkedHexLoop',
  'spatialMarkedHexLoopRules',
  'spatialSimilarCuts',
  'spatialSimilarCutsRules',
  'spatialStripedSnakeRules',
  'spatialTenCutsRules',
];

const _snakeRoutes = [
  hiddenSnakeRoute,
  stripedSnakeRoute,
  primeSnakesRoute,
  cuboidSnakesRoute,
  sectionSnakeRoute,
  countedLoopRoute,
];
final spatialSnakeFamilyOrder = List<String>.unmodifiable([
  ..._snakeRoutes,
  for (final mode in DotsMode.progression) mode.route,
]);

/// Presentation only. The original routes still own their boards and saves.
/// Order follows the numbered review sheet approved for «Пространство».
final spatialModeGroups = <HubModeGroup>[
  _workshopGroup('familyOtherLines', [WorkshopMode.layers]),
  _workshopGroup('puzzlesFlip', [WorkshopMode.logicLamps, WorkshopMode.tokens]),
  _workshopGroup('familyHidden', [WorkshopMode.zones, WorkshopMode.supplies]),
  _workshopGroup('familyParts', [WorkshopMode.balloons, WorkshopMode.bricks, WorkshopMode.separator, WorkshopMode.building, WorkshopMode.parts]),
  _workshopGroup('navigator', [WorkshopMode.tileLanguage, WorkshopMode.flowers, WorkshopMode.keys, WorkshopMode.pyramid, WorkshopMode.routeRead, WorkshopMode.tree]),
  _workshopGroup('familyHidden', [WorkshopMode.beacons, WorkshopMode.seeker]),
  _workshopGroup('familyParts', [WorkshopMode.masks, WorkshopMode.assembly]),
  _workshopGroup('familyOtherLines', [WorkshopMode.strokes]),
  _workshopGroup('puzzlesFlip', [WorkshopMode.counts, WorkshopMode.pixels]),
  _workshopGroup('mentalRotation', [WorkshopMode.pairs]),
  _workshopGroup('familyMove', [WorkshopMode.gravity, WorkshopMode.rollers, WorkshopMode.paint]),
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
        icon: 'repeat',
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
    _cubePickerRoutes,
    pickerProgression: _cubePickerRoutes,
    previewAboveModes: true,
    modeExamples: cubeModeExamples,
    setupLevelLimits: {
      classicCubeRoute: 20, // The picker resolves the authored Tatham ladder.
      markedCubeRoute: markedCubeBoards.length,
      numberedCubeRoute: numberedCubeBoards.length,
    },
    art: const {
      markedCubeRoute: 'assets/game_icons/cube-route-dots.png',
      numberedCubeRoute: 'assets/game_icons/cube-route-numbers.png',
    },
    nativeHomeRoutes: {markedCubeRoute, numberedCubeRoute},
    extras: [
      for (final mode in CubeRouteMode.values)
        HubCard(
          route: mode.route,
          icon: mode.icon,
          nameKey: mode.titleKey,
          descKey: mode.ruleKey,
          type: null,
          levelKey: mode.gameId,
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
      for (final mode in RouteChallenge.values) mode.route,
      for (final mode in ProgramMode.values) mode.route,
      for (final mode in NetworkMode.values) mode.route,
      for (final mode in worldNumberFamily) mode.route,
    ],
    nativeHomeRoutes: {
      for (final mode in worldNumberFamily) mode.route,

      '/games/navigator',
      hexCycleRoute,
      jumpSumsRoute,
      hexRallyRoute,
      stoneRoute,
      columnMazeRoute,
      diceRoute,
      for (final mode in RouteChallenge.values) mode.route,
      for (final mode in ProgramMode.values) mode.route,
      for (final mode in NetworkMode.values) mode.route,
    },
    modeExamples: {
      for (final mode in RouteChallenge.values)
        mode.route: RouteChallengePreview(mode: mode),
      for (final mode in ProgramMode.values)
        mode.route: RouteProgramPreview(mode: mode),
      for (final mode in NetworkMode.values)
        mode.route: RouteNetworkPreview(mode: mode),
    },
    setupLevelLimits: {
      for (final mode in RouteChallenge.values)
        mode.route: routeChallengeBoards[mode]!.length,
      for (final mode in ProgramMode.values)
        mode.route: programBoards[mode]!.length,
      for (final mode in NetworkMode.values)
        mode.route: networkBoards[mode]!.length,
    },
    extras: [
      ...worldCards(worldNumberFamily),
      for (final mode in NetworkMode.values)
        HubCard(
          route: mode.route,
          icon: 'git-network',
          nameKey: mode.key,
          descKey: mode.rulesKey,
          type: null,
          levelKey: mode.gameId,
        ),
      for (final mode in ProgramMode.values)
        HubCard(
          route: mode.route,
          icon: 'navigate',
          nameKey: mode.key,
          descKey: mode.rulesKey,
          type: null,
          levelKey: mode.gameId,
        ),
      for (final mode in RouteChallenge.values)
        HubCard(
          route: mode.route,
          icon: mode == RouteChallenge.leftOnly ? 'navigate' : 'git-network',
          nameKey: mode.textKey,
          descKey: mode.rulesKey,
          type: null,
          levelKey: mode.gameId,
        ),
      HubCard(
        route: stoneRoute,
        icon: 'diamond',
        nameKey: 'navigatorStoneRoute',
        descKey: 'navigatorStoneRouteRules',
        type: null,
        levelKey: stoneLevelKey,
      ),
      HubCard(
        route: columnMazeRoute,
        icon: 'maze',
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
        icon: 'numeric',
        nameKey: 'navigatorHexCycle',
        descKey: 'navigatorHexCycleRules',
        type: null,
        levelKey: hexCycleLevelKey,
      ),
      HubCard(
        route: hexRallyRoute,
        icon: 'flag',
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
      for (final mode in worldCutFamily) mode.route,
    ],
    previewAboveModes: true,
    modeExamples: {...cutModeExamples, ...worldExamples(worldCutFamily)},
    setupLevelLimits: {
      ...worldLimits(worldCutFamily),
      fewestCutsRoute: fewestCutBoards.length,
      tenCutsRoute: tenCutBoards.length,
      cornerCutsRoute: cornerCutBoards.length,
      arithmeticCutsRoute: arithmeticTriangleBoards.length,
      similarCutsRoute: similarTriangleBoards.length,
      hexReassemblyRoute: hexReassemblyBoards.length,
      digitReassemblyRoute: digitReassemblyBoards.length,
    },
    nativeHomeRoutes: {
      for (final mode in worldCutFamily) mode.route,

      fewestCutsRoute,
      tenCutsRoute,
      cornerCutsRoute,
      arithmeticCutsRoute,
      similarCutsRoute,
      hexReassemblyRoute,
      digitReassemblyRoute,
    },
    extras: [
      ...worldCards(worldCutFamily),
      HubCard(
        route: arithmeticCutsRoute,
        icon: 'triangle',
        nameKey: 'spatialArithmeticCuts',
        descKey: 'spatialArithmeticCutsRules',
        type: null,
        levelKey: arithmeticCutsLevelKey,
      ),
      HubCard(
        route: digitReassemblyRoute,
        icon: 'numeric',
        nameKey: 'spatialDigitReassembly',
        descKey: 'spatialDigitReassemblyRules',
        type: null,
        levelKey: digitReassemblyKey,
      ),
      HubCard(
        route: hexReassemblyRoute,
        icon: 'hexagon',
        nameKey: 'spatialHexReassembly',
        descKey: 'spatialHexReassemblyRules',
        type: null,
        levelKey: hexReassemblyKey,
      ),
      HubCard(
        route: similarCutsRoute,
        icon: 'layers',
        nameKey: 'spatialSimilarCuts',
        descKey: 'spatialSimilarCutsRules',
        type: null,
        levelKey: similarCutsLevelKey,
      ),
      HubCard(
        route: fewestCutsRoute,
        icon: 'git-compare',
        nameKey: 'spatialFewestCuts',
        descKey: 'spatialFewestCutsRules',
        type: null,
        levelKey: fewestCutsLevelKey,
      ),
      HubCard(
        route: tenCutsRoute,
        icon: 'grid',
        nameKey: 'spatialTenCuts',
        descKey: 'spatialTenCutsRules',
        type: null,
        levelKey: tenCutsLevelKey,
      ),
      HubCard(
        route: cornerCutsRoute,
        icon: 'polygon',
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
      arrowLoopRoute,
      honeycombLoopsRoute,
      markedHexLoopRoute,
      cityWallRoute,
      robotLoopRoute,
      symmetricLineRoute,
      cubeNumberLoopRoute,
      for (final mode in worldLoopFamily) mode.route,
    ],
    previewAboveModes: true,
    modeExamples: {...loopModeExamples, ...worldExamples(worldLoopFamily)},
    setupLevelLimits: {
      ...worldLimits(worldLoopFamily),
      '/games/puzzles?mode=Loopy': 20,
      '/games/puzzles?mode=Pearl': 20,
      arrowLoopRoute: arrowLoopBoards.length,
      honeycombLoopsRoute: honeycombLoopBoards.length,
      markedHexLoopRoute: markedLoopBoards.length,
      cityWallRoute: cityWallBoards.length,
      robotLoopRoute: robotLoopBoards.length,
      symmetricLineRoute: symmetryBoards.length,
      cubeNumberLoopRoute: numberCubeBoards.length,
    },
    nativeHomeRoutes: {
      for (final mode in worldLoopFamily) mode.route,

      arrowLoopRoute,
      honeycombLoopsRoute,
      markedHexLoopRoute,
      cityWallRoute,
      robotLoopRoute,
      symmetricLineRoute,
      cubeNumberLoopRoute,
    },
    extras: [
      ...worldCards(worldLoopFamily),
      HubCard(
        route: symmetricLineRoute,
        icon: 'git-network',
        nameKey: 'spatialSymmetricLine',
        descKey: 'spatialSymmetricRules',
        type: null,
        levelKey: symmetricLineKey,
      ),
      HubCard(
        route: cubeNumberLoopRoute,
        icon: 'layers',
        nameKey: 'spatialCubeNumberLoop',
        descKey: 'spatialCubeNumberLoopRules',
        type: null,
        levelKey: cubeNumberLoopKey,
      ),
      HubCard(
        route: robotLoopRoute,
        icon: 'robot',
        nameKey: 'spatialRobotLoop',
        descKey: 'spatialRobotLoopRules',
        type: null,
        levelKey: robotLoopKey,
      ),
      HubCard(
        route: cityWallRoute,
        icon: 'shield',
        nameKey: 'spatialCityWall',
        descKey: 'spatialCityWallRules',
        type: null,
        levelKey: cityWallKey,
      ),
      HubCard(
        route: markedHexLoopRoute,
        icon: 'hexagon',
        nameKey: 'spatialMarkedHexLoop',
        descKey: 'spatialMarkedHexLoopRules',
        type: null,
        levelKey: markedHexLoopKey,
      ),
      HubCard(
        route: honeycombLoopsRoute,
        icon: 'ellipse-outline',
        nameKey: 'spatialHoneycombLoops',
        descKey: 'spatialHoneycombLoopsRules',
        type: null,
        levelKey: honeycombLoopsKey,
      ),
      HubCard(
        route: arrowLoopRoute,
        icon: 'arrow-loop',
        nameKey: 'spatialArrowLoop',
        descKey: 'spatialArrowLoopRules',
        type: null,
        levelKey: arrowLoopKey,
      ),
    ],
  ),
  HubModeGroup(
    'spatialSnakeLinesFamily',
    [
      spatialSnakeFamilyRoute,
      ...spatialSnakeFamilyOrder.where(
        (route) => route != spatialSnakeFamilyRoute,
      ),
      for (final mode in worldLineFamily) mode.route,
    ],
    pickerProgression: [
      ...spatialSnakeFamilyOrder,
      for (final mode in worldLineFamily) mode.route,
    ],
    nativeHomeRoutes: {
      for (final mode in worldLineFamily) mode.route,
      ..._snakeRoutes,
    },
    modeDetails: {
      for (final mode in DotsMode.progression) mode.route: mode.difficultyKey,
    },
    previewAboveModes: true,
    modeExamples: {...snakeModeExamples, ...worldExamples(worldLineFamily)},
    setupOnPlayRoutes: {for (final mode in DotsMode.values) mode.route},
    showSetupShortcut: true,
    setupLevelLimits: {
      ...worldLimits(worldLineFamily),
      hiddenSnakeRoute: hiddenSnakeBoards.length,
      stripedSnakeRoute: stripedSnakeBoards.length,
      primeSnakesRoute: primeSnakeBoards.length,
      cuboidSnakesRoute: cuboidSnakeBoards.length,
      sectionSnakeRoute: sectionSnakeBoards.length,
      countedLoopRoute: countedLoopBoards.length,
      DotsMode.classic.route: 40,
      DotsMode.blockFill.route: 50,
      DotsMode.multiFill.route: 50,
    },
    extras: [
      ...worldCards(worldLineFamily),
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
        icon: 'numeric',
        nameKey: 'spatialPrimeSnakes',
        descKey: 'spatialPrimeSnakesRules',
        type: null,
        levelKey: primeSnakesKey,
      ),
      HubCard(
        route: hiddenSnakeRoute,
        icon: 'eye-off',
        nameKey: 'spatialHiddenSnake',
        descKey: 'spatialHiddenSnakeRules',
        type: null,
        levelKey: hiddenSnakeKey,
      ),
      HubCard(
        route: stripedSnakeRoute,
        icon: 'reorder-four',
        nameKey: 'spatialStripedSnake',
        descKey: 'spatialStripedSnakeRules',
        type: null,
        levelKey: stripedSnakeKey,
      ),
      HubCard(
        route: countedLoopRoute,
        icon: 'ellipse-outline',
        nameKey: 'spatialCountedLoop',
        descKey: 'spatialCountedLoopRules',
        type: null,
        levelKey: countedLoopKey,
      ),
      HubCard(
        route: sectionSnakeRoute,
        icon: 'git-branch',
        nameKey: 'spatialSectionSnake',
        descKey: 'spatialSectionSnakeRules',
        type: null,
        levelKey: sectionSnakeKey,
      ),
      for (final mode in [DotsMode.blockFill, DotsMode.multiFill])
        HubCard(
          route: mode.route,
          icon: 'ellipse',
          nameKey: mode.titleKey,
          descKey: mode.rulesKey,
          type: null,
          levelKey: mode.levelKey,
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
        icon: 'arrow-forward',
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

HubModeGroup _workshopGroup(String title, List<WorkshopMode> modes) => HubModeGroup(
  title,
  [for (final mode in modes) mode.route],
  nativeHomeRoutes: {for (final mode in modes) mode.route},
  modeExamples: {
    for (final mode in modes) mode.route: WorkshopPreview(mode: mode),
  },
  setupLevelLimits: {
    for (final mode in modes) mode.route: workshopBoards[mode]!.length,
  },
  extras: [
    for (final mode in modes)
      HubCard(
        route: mode.route,
        icon: 'shapes',
        nameKey: mode.key,
        descKey: mode.rulesKey,
        type: null,
        levelKey: mode.gameId,
      ),
  ],
);
