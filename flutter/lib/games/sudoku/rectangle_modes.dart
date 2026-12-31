import '../../shell/hub_screen.dart';
import '../puzzles/gardens.dart';
import '../world_loops/families.dart';
import '../world_loops/hub_cards.dart';
import '../world_loops/mode.dart';
import 'modes.dart';
import 'variant_boards.dart';
import 'variant_modes.dart';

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

/// Новые условия и варианты общей лестницы: в лестнице они остаются, здесь — каждый сам по себе.
final _sudokuWithRules = HubModeGroup(
  'worldSudokuFamily',
  [
    for (final mode in worldSudokuFamily) mode.route,
    for (final mode in sudokuVariantModes) sudokuVariantRoute(mode),
  ],
  nativeHomes: true,
  previewAboveModes: true,
  modeExamples: {...worldExamples(worldSudokuFamily), ...sudokuVariantExamples},
  setupLevelLimits: {
    ...worldLimits(worldSudokuFamily),
    for (final mode in sudokuVariantModes)
      sudokuVariantRoute(mode): sudokuVariantLevels,
  },
  extras: [...worldCards(worldSudokuFamily), ...sudokuVariantCards],
);

/// Семьи хаба «Судоку», которые идут и в плитки, и в тропу.
final sudokuModeGroups = <HubModeGroup>[
  rectangleModes,
  _sudokuWithRules,
  _family('worldFieldFamily', worldFieldFamily),
  _family('worldLogicShadeFamily', worldShadeFamily),
  _family('worldLogicDigitFamily', worldDigitFamily),
  _family('worldRegionLogicFamily', worldRegionLogicFamily),
  _family('worldLineLogicFamily', worldLineLogicFamily),
];
