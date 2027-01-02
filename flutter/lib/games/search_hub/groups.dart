import '../../shell/hub_screen.dart';
import '../submarines/duel_model.dart';
import '../rectangle_count/screen.dart' show rectangleCountRoute;
import '../open_pairs/screen.dart' show openPairsRoute;
import '../domino_hitori/screen.dart'
    show dominoHitoriGameId, dominoHitoriRoute;
import '../domino_square/screen.dart'
    show
        dominoSquareGameId,
        dominoSquareRoute,
        dominoConstructionGameId,
        dominoConstructionRoute;
import '../pyramid_climbers/screen.dart'
    show pyramidClimbersGameId, pyramidClimbersRoute;
import '../pointing_crowd/screen.dart'
    show pointingCrowdGameId, pointingCrowdRoute;
import '../logical_fleet/garland.dart';
import '../fish_ships/screen.dart' show fishShipsGameId, fishShipsRoute;
import '../logical_fleet/model.dart' show fleetShapesRoute;
import '../logical_fleet/retrograde.dart' show fleetRetrogradeRoute;
import '../logical_fleet/quad_screen.dart' show quadFleetGameId, quadFleetRoute;

/// Two modes of the same Monster Traits game, grouped only at the hub door.
/// Each mode retains its canonical URL, level key and native screen.
final searchModeGroups = [
  HubModeGroup(
    'visualSearch',
    [
      '/games/visual-search',
      '/games/visual-search?mode=hidden-scenes',
      '/games/visual-search?mode=pose-match',
      '/games/visual-search?mode=prime-addresses',
      rectangleCountRoute,
      openPairsRoute,
      pointingCrowdRoute,
      pyramidClimbersRoute,
    ],
    nativeHomes: true,
    extras: const [
      HubCard(route: '/games/visual-search?mode=hidden-scenes', icon: 'locate', nameKey: 'champScenesTitle',
        descKey: 'champScenesRule', type: null, levelKey: 'hidden_scenes'),
      HubCard(route: '/games/visual-search?mode=pose-match', icon: 'body', nameKey: 'champPoseTitle',
        descKey: 'champPoseRule', type: null, levelKey: 'pose_match'),
      HubCard(
        route: '/games/visual-search?mode=prime-addresses',
        icon: 'home',
        nameKey: 'champPrimeAddressesTitle',
        descKey: 'champPrimeAddressesRule',
        type: null,
        levelKey: 'prime_addresses',
      ),
      HubCard(
        route: pointingCrowdRoute,
        icon: 'navigate',
        nameKey: 'worldPointingCrowd',
        descKey: 'worldPointingCrowdRule',
        type: null,
        levelKey: pointingCrowdGameId,
      ),
      HubCard(
        route: pyramidClimbersRoute,
        icon: 'navigate',
        nameKey: 'worldPyramidClimbers',
        descKey: 'worldPyramidClimbersRule',
        type: null,
        levelKey: pyramidClimbersGameId,
      ),
      HubCard(
        route: openPairsRoute,
        icon: 'copy',
        nameKey: 'worldOpenPairs',
        descKey: 'worldOpenPairsRule',
        type: null,
        levelKey: 'open_pairs',
      ),
      HubCard(
        route: rectangleCountRoute,
        icon: 'grid',
        nameKey: 'worldRectangleCount',
        descKey: 'worldRectangleCountRule',
        type: null,
        levelKey: 'rectangle_count',
      ),
    ],
  ),
  HubModeGroup(
    'puzzlesDominosa',
    [
      '/games/puzzles?mode=Dominosa',
      dominoHitoriRoute,
      dominoSquareRoute,
      dominoConstructionRoute,
    ],
    nativeHomeRoutes: {
      dominoHitoriRoute,
      dominoSquareRoute,
      dominoConstructionRoute,
    },
    extras: const [
      HubCard(
        route: dominoHitoriRoute,
        icon: 'grid',
        nameKey: 'worldDominoHitori',
        descKey: 'worldDominoHitoriRule',
        type: null,
        levelKey: dominoHitoriGameId,
      ),
      HubCard(
        route: dominoSquareRoute,
        icon: 'grid',
        nameKey: 'worldDominoSquare',
        descKey: 'worldDominoSquareRule',
        type: null,
        levelKey: dominoSquareGameId,
      ),
      HubCard(
        route: dominoConstructionRoute,
        icon: 'grid',
        nameKey: 'worldDominoConstruction',
        descKey: 'worldDominoConstructionRule',
        type: null,
        levelKey: dominoConstructionGameId,
      ),
    ],
  ),
  HubModeGroup('searchGroupMonsters', [
    '/games/monster-traits',
    '/games/monster-traits?mode=missing',
  ], nativeHomes: true),
  HubModeGroup(
    'logicalFleet',
    [
      '/games/logical-fleet',
      '/games/logical-fleet?mode=lighthouse',
      '/games/logical-fleet?mode=minesweeper',
      fleetGarlandRoute,
      fleetShapesRoute,
      fleetRetrogradeRoute,
      quadFleetRoute,
      fishShipsRoute,
    ],
    nativeHomes: true,
    extras: const [
      HubCard(
        route: quadFleetRoute,
        icon: 'grid',
        nameKey: 'worldQuadFleet',
        descKey: 'worldQuadFleetRule',
        type: null,
        levelKey: quadFleetGameId,
      ),
      HubCard(
        route: fishShipsRoute,
        icon: 'boat',
        nameKey: 'worldFishShips',
        descKey: 'worldFishShipsRule',
        type: null,
        levelKey: fishShipsGameId,
      ),
      HubCard(
        route: fleetRetrogradeRoute,
        icon: 'boat',
        nameKey: 'worldFleetRetrograde',
        descKey: 'worldFleetRetrogradeRule',
        type: null,
        levelKey: 'logical_fleet_WW-234',
      ),
      HubCard(
        route: fleetShapesRoute,
        icon: 'grid',
        nameKey: 'worldFleetShapes',
        descKey: 'worldFleetShapesRule',
        type: null,
        levelKey: 'logical_fleet_WW-246',
      ),
      HubCard(
        route: '/games/logical-fleet?mode=lighthouse',
        icon: 'radio',
        nameKey: 'figLighthouse',
        descKey: 'worldFleetLighthouseRule',
        type: null,
        levelKey: 'logical_fleet_WW-047',
      ),
      HubCard(
        route: fleetGarlandRoute,
        icon: 'git-network',
        nameKey: 'worldFleetGarland',
        descKey: 'worldFleetGarlandRule',
        type: null,
        levelKey: 'logical_fleet_WW-049',
      ),
      HubCard(
        route: '/games/logical-fleet?mode=minesweeper',
        icon: 'scan',
        nameKey: 'worldFleetMinesweeper',
        descKey: 'worldFleetMinesweeperRule',
        type: null,
        levelKey: 'logical_fleet_WW-048',
      ),
    ],
  ),
  HubModeGroup(
    'submarines',
    [
      '/games/submarines',
      for (final mode in SeaDuelOpponent.values) mode.route,
    ],
    modeLabels: const {'/games/submarines': 'seaDuelHunt'},
    previewAboveModes: true,
    setupOnPlay: true,
    extras: [
      for (final mode in SeaDuelOpponent.values)
        HubCard(
          route: mode.route,
          icon: 'boat',
          nameKey: mode == SeaDuelOpponent.bot ? 'seaDuelBot' : 'seaDuelFriend',
          descKey: 'seaDuelRules',
          type: null,
          levelKey: mode.gameId,
        ),
    ],
  ),
];
