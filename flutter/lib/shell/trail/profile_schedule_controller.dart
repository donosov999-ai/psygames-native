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
    this.modes = const {},
    this.modeOf,
    this.preferredFirst,
    this.defaultLevelsPerGame = TrailProfileSchedule.defaultLevelsPerGame,
    List<String> Function()? legacyReached,
    this.mastery,
    this.locomotive,
    this.introLevelsPerGame = 1,
    this.locomotiveBatch = 1,
    this.keepDisabledTask,
    this.positionalProgress = false,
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

  /// Режимы внутри игр — строки настроек; [modeOf] говорит, чей это уровень.
  final Map<String, List<TrailSettingsGame>> modes;
  final String Function(T)? modeOf;
  final String? preferredFirst;
  final int? defaultLevelsPerGame;
  final GameMastery Function(String gameId)? mastery;
  final String? locomotive;
  final int introLevelsPerGame;
  final int locomotiveBatch;

  /// True for real progress or an unfinished attempt, not just a skipped
  /// slot before the farthest reached position.
  final bool Function(T task, int index)? keepDisabledTask;
  final bool positionalProgress;
  TrailProfileScheduleState _saved;

  TrailProfileScheduleState get saved => _saved;
  List<T> get route => _project(_saved);
  late final _taskGames = {for (final task in catalog) idOf(task): gameOf(task)};

  /// Игры, из которых сейчас собирается тропа: выбор игрока, без него — начальный список.
  Set<String> get enabledGames => _enabledGames(_saved);
  late final _taskModes = {
    for (final task in catalog) idOf(task): modeOf?.call(task),
  };
  bool isEnabledTask(String id) => _isEnabled(_saved, id);

  bool _isEnabled(TrailProfileScheduleState state, String id) =>
      _enabledGames(state).contains(_taskGames[id]) &&
      !state.offModes.contains(_taskModes[id]);

  Set<String> _enabledGames(TrailProfileScheduleState state) {
    final own = state.selectedGames?.intersection({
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
      isOff: value.offModes.isEmpty
          ? null
          : (task) => value.offModes.contains(modeOf?.call(task)),
      modeOf: modeOf,
      protectedPrefix: value.protectedPrefix,
      levelsPerGame: value.levelsPerGame,
      defaultLevelsPerGame: defaultLevelsPerGame,
      mastery: mastery,
      locomotive: locomotive,
      preferredFirst: preferredFirst,
      introLevelsPerGame:
          (value.levelsPerGame ?? defaultLevelsPerGame) ?? introLevelsPerGame,
      locomotiveBatch: locomotiveBatch,
    );
  }

  /// Old installs may already have disabled games inside a pinned prefix.
  Future<bool> reconcileReached() async {
    final next = _reconcile(_saved);
    if (identical(next, _saved)) return true;
    return _replace(next);
  }

  Future<bool> apply(TrailProfileScheduleState choices) async {
    final next = _saved.withChoices(
      selectedGames: choices.selectedGames,
      offModes: choices.offModes,
      levelsPerGame: choices.levelsPerGame,
    );
    final projected = _reconcile(next);
    return identical(projected, next) ? _commit(next) : _replace(projected);
  }

  TrailProfileScheduleState _reconcile(TrailProfileScheduleState state) {
    final keep = keepDisabledTask;
    if (keep == null ||
        (state.selectedGames == null && state.offModes.isEmpty)) {
      return state;
    }
    final route = _project(state);
    final prefixLength = state.protectedPrefix.length;
    final dropped = {
      for (var i = 0; i < prefixLength; i++)
        if (!_isEnabled(state, idOf(route[i])) && !keep(route[i], i)) i,
    };
    if (dropped.isEmpty) return state;
    final prefix = <String>[];
    if (positionalProgress) {
      // Fill holes without moving a later earned or started slot. If there
      // are too few eligible tasks, a gap before a fixed slot stays locked.
      var replacement = prefixLength;
      var lastKept = -1;
      for (var i = 0; i < prefixLength; i++) {
        if (!dropped.contains(i)) {
          prefix.add(idOf(route[i]));
          lastKept = i;
        } else if (replacement < route.length) {
          prefix.add(idOf(route[replacement++]));
          lastKept = i;
        } else {
          prefix.add(idOf(route[i]));
        }
      }
      prefix.length = lastKept + 1;
    } else {
      for (var i = 0; i < prefixLength; i++) {
        if (!dropped.contains(i)) prefix.add(idOf(route[i]));
      }
    }
    if (prefix.length == prefixLength &&
        Iterable<int>.generate(prefixLength)
            .every((i) => prefix[i] == state.protectedPrefix[i])) {
      return state;
    }
    return state.withChoices(
      selectedGames: state.selectedGames,
      offModes: state.offModes,
      levelsPerGame: state.levelsPerGame,
      protectedPrefix: prefix,
    );
  }

  Future<bool> _replace(TrailProfileScheduleState next) async {
    _project(next);
    if (!await store.reconcile(profile, _saved, next)) return false;
    _saved = next;
    return true;
  }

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
