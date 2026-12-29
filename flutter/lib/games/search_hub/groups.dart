import '../../shell/hub_screen.dart';
import '../submarines/duel_model.dart';

/// Two modes of the same Monster Traits game, grouped only at the hub door.
/// Each mode retains its canonical URL, level key and native screen.
final searchModeGroups = [
  HubModeGroup('searchGroupMonsters', [
    '/games/monster-traits',
    '/games/monster-traits?mode=missing',
  ], nativeHomes: true),
  HubModeGroup(
    'submarines',
    ['/games/submarines', for (final mode in SeaDuelOpponent.values) mode.route],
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
