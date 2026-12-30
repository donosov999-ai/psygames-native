import '../../shell/hub_screen.dart';
import '../puzzles/gardens.dart';
import '../world_loops/families.dart';
import '../world_loops/hub_cards.dart';
import '../world_loops/mode.dart';

/// One definition for the catalogue, the profile trail and playlist discovery.
const squareGardensRoute = '/games/square-gardens';
final rectangleModes = HubModeGroup(
  'puzzlesRectangles',
  [
    '/games/puzzles?mode=Rectangles',
    squareGardensRoute,
    for (final mode in worldRectangleFamily) mode.route,
  ],
  nativeHomes: true,
  previewAboveModes: true,
  previewRoutes: {for (final mode in worldRectangleFamily) mode.route},
  modeExamples: worldExamples(worldRectangleFamily),
  setupLevelLimits: worldLimits(worldRectangleFamily),
  extras: [
    const HubCard(
      route: squareGardensRoute,
      icon: 'extension-puzzle',
      nameKey: 'diogenGardens',
      descKey: 'diogenGardensRule',
      levelKey: gardensGameId,
      type: null,
    ),
    ...worldCards(worldRectangleFamily),
  ],
);

HubModeGroup _family(String titleKey, List<WorldMode> modes) => HubModeGroup(
  titleKey,
  [for (final mode in modes) mode.route],
  nativeHomes: true,
  previewAboveModes: true,
  modeExamples: worldExamples(modes),
  setupLevelLimits: worldLimits(modes),
  extras: worldCards(modes),
);

/// Семьи хаба «Судоку», которые идут и в плитки, и в тропу.
final sudokuModeGroups = <HubModeGroup>[
  rectangleModes,
  _family('worldSudokuFamily', worldSudokuFamily),
  _family('worldLogicShadeFamily', worldShadeFamily),
  _family('worldLogicDigitFamily', worldDigitFamily),
];
