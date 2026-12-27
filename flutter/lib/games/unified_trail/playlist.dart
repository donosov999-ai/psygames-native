import '../../shell/hub_screen.dart' show HubCard, HubCardRoster;
import '../../shell/standalone_game_homes.dart';
import '../diogen/game.dart';
import '../diogen/logic_game.dart';

/// A published legacy entry selects the current level of one game address.
/// It is not a curated list of all levels, and must keep its old task ID.
typedef UnifiedPlaylistEntry = ({
  String id,
  String route,
  String nameKey,
  String levelKey,
});

/// Catalog stage. This never consults a profile or decides what goes next.
Future<List<UnifiedPlaylistEntry>> loadUnifiedPlaylist() async =>
    buildUnifiedPlaylist(await HubCardRoster.loadCatalog());

List<UnifiedPlaylistEntry> buildUnifiedPlaylist(Map<String, dynamic> bundle) {
  const excluded = {
    '/games/relaxation-hub',
    '/games/relaxation-trail',
    '/games/pause',
    '/games/breathing',
    '/games/eye-gym',
    '/games/square-gardens',
  };
  final cards = <String, HubCard>{};
  void add(Object? raw) {
    final card = HubCard.fromJson(raw as Map<String, dynamic>);
    if (card.route.startsWith('/games/') && !excluded.contains(card.route) &&
        !DiogenGame.values.any((game) => game.route == card.route) &&
        !diogenLogicGames.any((game) => game.route == card.route)) {
      cards[card.route] = card;
    }
  }

  for (final list in (bundle['hubs'] as Map).values) {
    for (final raw in list as List) {
      add(raw);
    }
  }
  for (final raw in (bundle['extra'] as Map).values) {
    add(raw);
  }
  return List.unmodifiable([
    for (final card in cards.values)
      (
        id: 'unified/${card.route}',
        route: card.route,
        nameKey: card.nameKey,
        levelKey: card.levelKey ?? StandaloneGameHomes.levelKey(card.route),
      ),
  ]);
}
