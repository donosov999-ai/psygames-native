import '../hub_screen.dart';
import 'profile_schedule.dart';

/// Default membership is the hub's game roster, not its current list of
/// implemented guests. The latter is audited against [routes].
class HubTrailRoster {
  HubTrailRoster(
    Iterable<HubCard> cards, {
    required String trailRoute,
    Map<String, TrailSettingsGame> displayGroups = const {},
  }) {
    final games = <String, TrailSettingsGame>{};
    for (final card in cards) {
      if (!_eligible(card.route, trailRoute)) continue;
      final game =
          displayGroups[card.route] ?? (id: card.route, label: card.name);
      _byRoute[card.route] = game.id;
      games.putIfAbsent(game.id, () => game);
    }
    this.games = List.unmodifiable(games.values);
  }

  final _byRoute = <String, String>{};
  late final List<TrailSettingsGame> games;
  Set<String> get defaultGames => {for (final game in games) game.id};
  Set<String> get routes => _byRoute.keys.toSet();

  String? gameOf(String route) => _byRoute[route];

  /// Helps catch a game that is visible in the real hub but cannot be
  /// selected in the trail yet. A missing adapter cannot change the default.
  Set<String> uncoveredBy(Iterable<String> playable) =>
      routes.difference(playable.toSet());

  // These are game types, not label patterns. The URL query may configure
  // the same runner but cannot turn it into a trail guest.
  static const runnerPaths = {'/games/number-run', '/games/search-runner'};
  static bool _eligible(String route, String trailRoute) {
    final path = Uri.parse(route).path;
    return path.startsWith('/games/') &&
        route != trailRoute &&
        !runnerPaths.contains(path);
  }
}
