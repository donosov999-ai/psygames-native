import '../../shell/hub_screen.dart';
import '../card_layout/model.dart';
import '../pentomino/deshon_screen.dart';
import '../pentomino/garland_screen.dart';
import '../pentomino/model.dart';
import '../pentomino/pento_paint_screen.dart';
import '../pentomino/planet_rings_screen.dart';
import '../pentomino/statue_park_screen.dart';
import '../pentomino/placement_variants.dart';

String _cardRoute(CardLayoutMode mode) => mode == CardLayoutMode.patience
    ? '/games/card-layout'
    : '/games/card-layout?mode=${mode.name}';

String _placementRoute(PlacementGoal goal) => goal == PlacementGoal.maximal
    ? '/games/pentomino'
    : '/games/pentomino?mode=${goal.name}';

const _cardNames = {
  CardLayoutMode.neighbors: 'cardNeighbors',
  CardLayoutMode.poker: 'cardPoker',
  CardLayoutMode.snake: 'layoutSnake',
};
const _placementNames = {
  PlacementGoal.sieve: 'pentoSieve',
  PlacementGoal.snake: 'pentoSnake',
  PlacementGoal.letters: 'pentoLetters',
  PlacementGoal.packing: 'pentoPacking',
  PlacementGoal.sums: 'pentoSums',
  PlacementGoal.diogen: 'pentoDiogen',
  PlacementGoal.rhombi: 'pentoRhombi',
  PlacementGoal.drop: 'pentoDrop',
  PlacementGoal.halves: 'pentoHalves',
  PlacementGoal.alphabet: 'pentoAlphabet',
};

final placementVariantCards = [
  const HubCard(
    route: garlandRoute,
    icon: 'grid',
    nameKey: 'wwGarlandPair',
    descKey: 'wwGarlandPairRule',
    levelKey: garlandGameId,
    type: null,
  ),
  const HubCard(
    route: pentonuriRoute,
    icon: 'grid',
    nameKey: 'wwPentonuri',
    descKey: 'wwPentonuriRule',
    levelKey: pentonuriGameId,
    type: null,
  ),
  for (final mode in StatueParkMode.values)
    HubCard(
      route: mode.route,
      icon: 'grid',
      nameKey: mode.titleKey,
      descKey: mode.ruleKey,
      levelKey: mode.gameId,
      type: null,
    ),
  for (final mode in PlanetMode.values)
    HubCard(
      route: mode.route,
      icon: 'grid',
      nameKey: mode.titleKey,
      descKey: mode.ruleKey,
      levelKey: mode.gameId,
      type: null,
    ),
  const HubCard(
    route: pentoPaintRoute,
    icon: 'grid',
    nameKey: 'wwPentoPaint',
    descKey: 'wwPentoPaintRule',
    levelKey: pentoPaintGameId,
    type: null,
  ),
  const HubCard(
    route: deshonRoute,
    icon: 'grid',
    nameKey: 'wwPentominousDeshon',
    descKey: 'wwPentominousDeshonRule',
    levelKey: deshonGameId,
    type: null,
  ),
  for (final mode in PlacementVariant.values)
    HubCard(
      route: mode.route,
      icon: 'grid',
      nameKey: mode.titleKey,
      descKey: mode.ruleKey,
      levelKey: mode.gameId,
      type: null,
    ),
];

/// The board routes are still the same two family screens. Each mode has its
/// own real ladder; catalogue and playlist producers can enumerate them without
/// duplicating or guessing a level count.
final sortingCourseGroups = [
  HubModeGroup(
    'cardLayout',
    [for (final mode in CardLayoutMode.values) _cardRoute(mode)],
    extras: [
      for (final entry in _cardNames.entries)
        HubCard(
          route: _cardRoute(entry.key),
          icon: 'grid',
          nameKey: entry.value,
          descKey: '',
          type: null,
          levelKey: cardLayoutLevelKey(entry.key),
        ),
    ],
  ),
  HubModeGroup(
    'pentomino',
    [
      for (final goal in PlacementGoal.values) _placementRoute(goal),
      for (final mode in PlacementVariant.values) mode.route,
      deshonRoute,
      pentoPaintRoute,
      for (final mode in PlanetMode.values) mode.route,
      garlandRoute,
      pentonuriRoute,
      for (final mode in StatueParkMode.values) mode.route,
    ],
    extras: [
      ...placementVariantCards,
      for (final entry in _placementNames.entries)
        HubCard(
          route: _placementRoute(entry.key),
          icon: 'grid',
          nameKey: entry.value,
          descKey: '',
          type: null,
          levelKey: pentominoLevelKey(entry.key),
        ),
    ],
  ),
];
