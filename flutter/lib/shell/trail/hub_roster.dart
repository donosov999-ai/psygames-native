import '../hub_screen.dart';
import '../l10n.dart';
import '../profiles.dart';
import '../shared_state.dart';
import '../suite_switch.dart';
import 'profile_schedule.dart';

/// Default membership is the hub's game roster, not its current list of
/// implemented guests. The latter is audited against [routes].
class HubTrailRoster {
  /// Resolve the same catalogue as the actual hub, including games inside
  /// its child hubs and its native mode suites. A child hub is not a game.
  static Future<HubTrailRoster> forHub({
    required SharedState state,
    required String hubRoute,
    required String trailRoute,
    Iterable<HubCard> additional = const [],
    Set<String> suiteIds = const {},
    Iterable<HubModeGroup> modeGroups = const [],
    Map<String, TrailSettingsGame> displayGroups = const {},
    Set<String>? only,
  }) async {
    final catalog = await HubCardRoster.loadCatalog();
    final hubs = (catalog['hubs'] as Map).keys.cast<String>().toSet();
    final visitedHubs = <String>{};
    final cards = <String, HubCard>{};
    void collect(String route) {
      if (!visitedHubs.add(route)) return;
      final children = HubCardRoster(state, route)
          .resolve(
            catalog,
            additional: route == hubRoute ? additional.toList() : const [],
          )
          .cards;
      for (final card in children) {
        if (hubs.contains(card.route)) {
          collect(card.route);
        } else {
          cards.putIfAbsent(card.route, () => card);
        }
      }
    }

    collect(hubRoute);
    final modeLabels = <String, String>{
      for (final group in modeGroups)
        for (final MapEntry(key: route, value: label)
            in group.modeLabels.entries)
          route: L.t(label),
    };
    for (final group in modeGroups) {
      final byRoute = {
        for (final card in group.extras) card.route: card,
        ...cards,
      };
      if (!group.routes.every(byRoute.containsKey)) continue;
      for (final route in group.routes) {
        cards.putIfAbsent(route, () => byRoute[route]!);
      }
    }
    // Child modes are in the same bundled catalogue used by the hub. Follow
    // ownership only for parents in this roster; do not expose hidden hubs.
    final nested = (catalog['nestedGameOwners'] as Map?) ?? const {};
    final slots = (catalog['extra'] as Map?) ?? const {};
    final groups = <String, TrailSettingsGame>{};
    var grew = true;
    while (grew) {
      grew = false;
      for (final MapEntry(key: child, value: parent) in nested.entries) {
        if (child is! String || parent is! String || cards.containsKey(child)) continue;
        final owner = cards[parent];
        final raw = slots[child];
        if (owner == null || raw is! Map<String, dynamic>) continue;
        final mode = HubCard.fromJson(raw);
        cards[child] = mode;
        groups[child] = groups[parent] ?? (id: parent, label: owner.name);
        grew = true;
      }
    }
    if (suiteIds.isNotEmpty) {
      final suites = await GameSuites.load();
      for (final suite in suites.where(
        (suite) => suiteIds.contains(suite.id),
      )) {
        final modes = Profiles.allProfilesAllGames
            ? suite.modes
            : GameSuites.openModes(state, suite);
        final representative = modes
            .map((mode) => cards[mode.route])
            .whereType<HubCard>()
            .firstOrNull;
        if (representative == null || modes.length < 2) continue;
        final group = (id: representative.route, label: representative.name);
        for (final mode in modes) {
          groups[mode.route] = group;
          modeLabels[mode.route] = L.t(mode.labelKey);
          cards.putIfAbsent(
            mode.route,
            () => HubCard(
              route: mode.route,
              icon: representative.icon,
              nameKey: mode.labelKey,
              descKey: '',
              type: null,
            ),
          );
        }
      }
    }
    return HubTrailRoster(
      only == null ? cards.values : [for (final route in only) ?cards[route]],
      trailRoute: trailRoute,
      displayGroups: {...groups, ...displayGroups},
      modeLabels: modeLabels,
    );
  }

  HubTrailRoster(
    Iterable<HubCard> cards, {
    required String trailRoute,
    Map<String, TrailSettingsGame> displayGroups = const {},
    this.modeLabels = const {},
    bool includeRunners = false,
  }) {
    final games = <String, TrailSettingsGame>{};
    for (final card in cards) {
      if (card.standaloneOnly) continue;
      if (!_eligible(card.route, trailRoute) &&
          !(includeRunners &&
              runnerPaths.contains(Uri.parse(card.route).path))) {
        continue;
      }
      final game =
          displayGroups[card.route] ?? (id: card.route, label: card.name);
      _byRoute[card.route] = game.id;
      _labels[card.route] = card.name;
      games.putIfAbsent(game.id, () => game);
    }
    this.games = List.unmodifiable(games.values);
  }

  /// Имя режима внутри своей игры, если оно не совпадает с именем карточки.
  final Map<String, String> modeLabels;
  final _byRoute = <String, String>{};
  final _labels = <String, String>{};
  late final List<TrailSettingsGame> games;
  Set<String> get defaultGames => {for (final game in games) game.id};
  Set<String> get routes => _byRoute.keys.toSet();

  String? gameOf(String route) => _byRoute[route];
  String? labelOf(String route) => _labels[route];

  /// Helps catch a game that is visible in the real hub but cannot be
  /// selected in the trail yet. A missing adapter cannot change the default.
  Set<String> uncoveredBy(Iterable<String> playable) =>
      routes.difference(playable.toSet());

  /// A catalogue change can make the editor incomplete before its game gets
  /// a playable task. Never disable an existing schedule, Skip, or its saved
  /// prefix over that mismatch. Do not remove tasks to force coverage to match.
  PlayableTrailRoster<T> forPlayable<T>(
    Iterable<T> tasks, {
    required String Function(T) idOf,
    required String Function(T) routeOf,
    required String Function(T) labelOf,
  }) {
    final addressed = {for (final task in tasks) idOf(task): routeOf(task)};
    final playable = addressed.values.toSet();
    final ids = {
      for (final entry in addressed.entries)
        entry.key: gameOf(entry.value) ?? entry.value,
    };
    final active = ids.values.toSet();
    final shown = <String, TrailSettingsGame>{
      for (final game in games)
        if (active.contains(game.id)) game.id: game,
    };
    for (final task in tasks) {
      final id = ids[idOf(task)]!;
      shown.putIfAbsent(id, () => (id: id, label: labelOf(task)));
    }
    final modes = <String, List<TrailSettingsGame>>{};
    for (final route in {...routes.where(playable.contains), ...playable}) {
      (modes[gameOf(route) ?? route] ??= []).add((
        id: route,
        label: modeLabels[route] ?? _labels[route] ?? route,
      ));
    }
    modes.removeWhere((_, routes) => routes.length < 2);
    return PlayableTrailRoster._(
      idOf,
      games: List.unmodifiable(shown.values),
      modes: Map.unmodifiable(modes),
      routeByTask: Map.unmodifiable(addressed),
      byTask: Map.unmodifiable(ids),
      complete: coveredExactlyBy(playable),
    );
  }

  bool coveredExactlyBy(Set<String> playable) =>
      routes.length == playable.length && routes.containsAll(playable);

  // Hub-specific rosters exclude runner engines. A trail with real guest
  // adapters, such as the unified trail, explicitly includes them.
  static const runnerPaths = {'/games/number-run', '/games/search-runner'};
  static bool _eligible(String route, String trailRoute) {
    final path = Uri.parse(route).path;
    return path.startsWith('/games/') &&
        route != trailRoute &&
        !isRunner(path);
  }

  /// 3D-забеги (`…-runner`) и их списки (`…-3d`) в обычные тропы не попадают.
  static bool isRunner(String path) =>
      path.endsWith('-runner') ||
      path.endsWith('-3d') ||
      runnerPaths.contains(path);
}

class PlayableTrailRoster<T> {
  const PlayableTrailRoster._(
    this._idOf, {
    required this.games,
    required this.modes,
    required this.routeByTask,
    required this.byTask,
    required this.complete,
  });

  final String Function(T) _idOf;
  final List<TrailSettingsGame> games;
  /// Игры, в которых режимов больше одного: у каждого своя строка настроек.
  final Map<String, List<TrailSettingsGame>> modes;
  final Map<String, String> routeByTask;
  final Map<String, String> byTask;
  final bool complete;
  Set<String> get routes => byTask.values.toSet();
  Set<String> get defaultGames => {for (final game in games) game.id};
  String gameOf(T task) => gameOfId(_idOf(task));
  String gameOfId(String id) => byTask[id] ?? 'unavailable-trail-task';
  String modeOf(T task) => routeByTask[_idOf(task)] ?? '';
}
