import '../../shell/l10n.dart';

const classicCubeRoute = '/games/puzzles?mode=Cube';
const markedCubeRoute = '/games/cube-marked-route';
const numberedCubeRoute = '/games/cube-face-route';
const markedCubeLevelKey = 'cube_marked_route';
const numberedCubeLevelKey = 'cube_face_route';

// Consumed by the shared dictionary exporter (the enum selects these keys).
const cubeRouteKeys = <String>[
  'cubeMarkedRoute',
  'cubeMarkedRouteRules',
  'cubeMarkedRouteHint',
  'cubeFaceRoute',
  'cubeFaceRouteRules',
  'cubeFaceRouteHint',
];

/// Shared identities for the board, family picker, trails, and search.
enum CubeRouteMode {
  dots(markedCubeRoute, markedCubeLevelKey, 'cubeMarkedRoute', 'dice'),
  faces(numberedCubeRoute, numberedCubeLevelKey, 'cubeFaceRoute', 'numeric');

  const CubeRouteMode(this.route, this.gameId, this.titleKey, this.icon);

  final String route;
  final String gameId;
  final String titleKey;
  final String icon;

  String get title => L.t(titleKey);
  String get rules => L.t(ruleKey);
  String get ruleKey => '${titleKey}Rules';
  String get hint => L.t('${titleKey}Hint');
}
