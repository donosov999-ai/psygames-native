import '../../shell/hub_screen.dart';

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
    ],
    nativeHomeRoutes: {
      '/games/spatial-lab?mode=net',
      '/games/spatial-lab?mode=netslide',
    },
    extras: [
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
      '/games/spatial-lab?mode=sixteen', // 02Б
      '/games/puzzles?mode=Sixteen', // 20
      '/games/puzzles?mode=Fifteen', // 21
    ],
    nativeHomeRoutes: {
      '/games/spatial-lab?mode=twiddle',
      '/games/spatial-lab?mode=sixteen',
    },
    extras: [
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
  HubModeGroup('spatialGroupLoops', [
    '/games/puzzles?mode=Loopy', // 11
    '/games/puzzles?mode=Pearl', // 12
  ]),
  HubModeGroup('spatialGroupExit', [
    '/games/puzzles?mode=Slide', // 04
    '/games/traffic-jam', // 25
  ], nativeHomeRoutes: {'/games/traffic-jam'}),
];
