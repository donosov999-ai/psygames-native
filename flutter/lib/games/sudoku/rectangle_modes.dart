import '../../shell/hub_screen.dart';
import '../puzzles/gardens.dart';

/// One definition for the catalogue, the profile trail and playlist discovery.
const squareGardensRoute = '/games/square-gardens';
const rectangleModes = HubModeGroup(
  'puzzlesRectangles',
  ['/games/puzzles?mode=Rectangles', squareGardensRoute],
  nativeHomes: true,
  extras: [
    HubCard(
      route: squareGardensRoute,
      icon: 'extension-puzzle',
      nameKey: 'diogenGardens',
      descKey: 'diogenGardensRule',
      levelKey: gardensGameId,
      type: null,
    ),
  ],
);
