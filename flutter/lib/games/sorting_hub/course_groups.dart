import '../../shell/hub_screen.dart';
import '../card_layout/model.dart';
import '../pentomino/model.dart';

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
    [for (final goal in PlacementGoal.values) _placementRoute(goal)],
    extras: [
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
