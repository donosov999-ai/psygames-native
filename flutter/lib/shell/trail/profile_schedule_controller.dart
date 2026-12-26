import 'adaptive_trail_controller.dart' show GameMastery;
import 'profile_schedule.dart';
import 'profile_schedule_store.dart';

/// The authored catalog stays immutable. Every entry screen and guest
/// transition reads the same projected route for this profile.
class TrailProfileScheduleController<T> {
  TrailProfileScheduleController({
    required this.store,
    required this.profile,
    required List<T> catalog,
    required this.idOf,
    required this.gameOf,
    required Iterable<TrailSettingsGame> games,
    required Iterable<String> defaultGames,
    this.preferredFirst,
    this.defaultLevelsPerGame = TrailProfileSchedule.defaultLevelsPerGame,
    List<String> Function()? legacyReached,
    this.mastery,
    this.locomotive,
    this.introLevelsPerGame = 1,
    this.locomotiveBatch = 1,
  }) : catalog = List.unmodifiable(catalog),
       games = List.unmodifiable(games),
       defaultGames = Set.unmodifiable(defaultGames),
       _saved =
           store.read(profile) ??
           TrailProfileScheduleState(
             protectedPrefix: legacyReached?.call() ?? const [],
           ) {
    final eligible = this.games.map((game) => game.id).toSet();
    if (eligible.length != this.games.length ||
        !eligible.containsAll(this.defaultGames) ||
        !eligible.containsAll(catalog.map(gameOf))) {
      throw StateError('Trail settings do not describe the playable catalog');
    }
  }

  final TrailProfileScheduleStore store;
  final String profile;
  final List<T> catalog;
  final String Function(T) idOf;
  final String Function(T) gameOf;
  final List<TrailSettingsGame> games;
  final Set<String> defaultGames;
  final String? preferredFirst;
  final int? defaultLevelsPerGame;
  final GameMastery Function(String gameId)? mastery;
  final String? locomotive;
  final int introLevelsPerGame;
  final int locomotiveBatch;
  TrailProfileScheduleState _saved;

  TrailProfileScheduleState get saved => _saved;
  List<T> get route => _project(_saved);

  /// Игры, из которых сейчас собирается тропа: выбор игрока, без него — начальный список.
  Set<String> get enabledGames {
    final own = _saved.selectedGames?.intersection({
      for (final game in games) game.id,
    });
    return own == null || own.isEmpty ? defaultGames : own;
  }

  List<T> _project(TrailProfileScheduleState value) {
    return TrailProfileSchedule.build(
      catalog: catalog,
      idOf: idOf,
      gameOf: gameOf,
      // Hub cards can move when recommendations change. Default rotation
      // keeps the authored order of first appearances, not card sort order.
      eligibleGames: {
        ?preferredFirst,
        for (final task in catalog) gameOf(task),
      },
      defaultGames: defaultGames,
      selectedGames: value.selectedGames,
      protectedPrefix: value.protectedPrefix,
      levelsPerGame: value.levelsPerGame,
      defaultLevelsPerGame: defaultLevelsPerGame,
      mastery: mastery,
      locomotive: locomotive,
      preferredFirst: preferredFirst,
      introLevelsPerGame: (value.levelsPerGame ?? defaultLevelsPerGame) ?? introLevelsPerGame,
      locomotiveBatch: locomotiveBatch,
    );
  }

  Future<bool> apply(TrailProfileScheduleState choices) => _commit(
    _saved.withChoices(
      selectedGames: choices.selectedGames,
      levelsPerGame: choices.levelsPerGame,
    ),
  );

  /// Await before sending a guest to its task, even on automatic continuation.
  Future<bool> reach(List<T> currentRoute, int position) =>
      _commit(_saved.protectThrough(currentRoute.map(idOf).toList(), position));

  Future<bool> _commit(TrailProfileScheduleState next) async {
    _project(next);
    if (!await store.save(profile, next)) return false;
    _saved = next;
    return true;
  }
}
