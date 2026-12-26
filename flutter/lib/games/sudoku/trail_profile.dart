import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import '../../shell/shared_state.dart';
import '../../shell/trail/default_settings.dart';
import '../../shell/trail/hub_playlist.dart';
import '../../shell/trail/hub_roster.dart';
import '../../shell/trail/profile_schedule_store.dart';
import '../authored_trails/existing_cards.dart';
import '../fractal/levels.dart';
import '../samurai/rules.dart';
import 'junior.dart';
import 'levels.dart';
import 'modes.dart';
import 'roads.dart';
import 'trail_plan.dart';

String sudokuTrailOrderKey(String profile) =>
    SharedState.gamePreferenceKey('sudoku_trail_order');

class SudokuTrailProfile {
  const SudokuTrailProfile._(
    this.levels,
    this._profile,
    this._previous,
    this._order,
    this.roster,
    this.settings,
  );

  final SudokuLevels levels;
  final String _profile;
  String get profile => _profile;
  final String? _previous;
  final String _order;
  final HubTrailRoster? roster;
  final TrailProfileScheduleState? settings;

  bool get canConfigure => roster != null;

  /// Включённое до первого выбора игрока — и для шестерёнки, и для сборщика.
  Set<String> get defaultGames =>
      TrailDefaultSettings.of(sudokuTrailCard.route).enabledGames ??
      roster?.defaultGames ??
      const {};

  /// Включённое сейчас: выбор игрока, без него — [defaultGames].
  Set<String> get enabledGames {
    final own = settings?.selectedGames?.intersection(roster?.routes ?? const {});
    return own == null || own.isEmpty ? defaultGames : own;
  }

  Future<bool> updateSettings(
    SharedState state,
    TrailProfileScheduleState next,
  ) async {
    if (roster == null || !await remember(state)) return false;
    final store = TrailProfileScheduleStore(state, hub: sudokuTrailCard.route);
    return store.save(_profile, next);
  }

  /// Preview is read-only. Pin the order before a real attempt can advance it.
  Future<bool> remember(SharedState state) async {
    if (state.activeProfile != _profile) return false;
    final key = sudokuTrailOrderKey(_profile);
    final latest = state.get(key);
    if (latest == _order) return true;
    if (latest != _previous) return false;
    await state.set(key, _order);
    return state.activeProfile == _profile;
  }
}

Future<SudokuTrailPlan> loadSudokuTrailPlan({AssetBundle? bundle}) async {
  final published = SudokuTrailPlan.decode(
    await (bundle ?? rootBundle).loadString(SudokuTrailPlan.asset),
  );
  final kids = await KidsBoards.load();
  final modes = await SideModes.load();
  return published.withAdditionalSources({
    '/games/sudoku-samurai': samuraiMaxLevel,
    '/games/sudoku-fractal': fractalMaxLevel,
    '/games/sudoku?mode=free': modes.authoredSteps(SideMode.free),
    '/games/sudoku?mode=junior': kids.steps.length,
  });
}

/// Only the unplayed suffix is allowed to follow a new catalog.
Future<SudokuTrailProfile?> openSudokuTrail(
  SharedState state,
  SudokuLevels legacy, {
  AssetBundle? bundle,
}) async {
  final profile = state.activeProfile;
  final key = sudokuTrailOrderKey(profile);
  final saved = state.get(key);
  var authored = await loadSudokuTrailPlan(bundle: bundle);
  final previous = saved == null
      ? legacy.legacyOrder()
      : (jsonDecode(saved) as List)
            .map(
              (row) => SudokuTrailStep.fromJson(
                (row as Map).cast<String, Object?>(),
              ),
            )
            .toList();
  final earned = await SudokuRoadStore(
    state,
    defaultSudokuRoad,
    profile: profile,
  ).readStars('sudoku');
  final level = [
    for (final road in SudokuRoad.values)
      effectiveRoadLevel(state, profile, road),
  ].reduce(max);
  final reached = [level, ...earned.keys].reduce(max);
  final roster = await HubTrailRoster.forHub(
    state: state,
    hubRoute: '/games/sudoku-hub',
    trailRoute: sudokuTrailCard.route,
    additional: const [classicalSudokuCard],
  );
  Set<String> coveredBy(SudokuTrailPlan plan) => {
    for (final step in plan.steps)
      step.route == SudokuTrailPlan.sudoku
          ? classicalSudokuCard.route
          : step.route,
  };
  authored = authored.withPlaylist([
    // Уровень, который раздел уже рассмотрел и оставил вне тропы, сам не возвращается:
    // у «Палаток» и ещё семи головоломок здесь свои шесть полей вместо ступеней игры.
    for (final step in await HubPlaylist.stepsFor(roster, [
      for (final MapEntry(key: route, value: last)
          in authored.accountedThrough.entries)
        for (var level = 1; level <= last; level++)
          (
            game: route == SudokuTrailPlan.sudoku
                ? classicalSudokuCard.route
                : route,
            route: route,
            level: level,
          ),
    ]))
      SudokuTrailStep(step.route, step.level),
  ]);
  final covered = coveredBy(authored);
  final complete =
      roster.routes.length == covered.length &&
      roster.uncoveredBy(covered).isEmpty;
  final settings = complete
      ? TrailProfileScheduleStore(
          state,
          hub: sudokuTrailCard.route,
        ).read(profile)
      : null;
  final order = authored.orderForProfile(
    previousOrder: previous,
    reached: reached,
    // Ступени ниже личного уровня взяты, даже если звёзд за них ещё не писали.
    completed: {
      for (var position = 1; position < level; position++) position,
      ...earned.keys,
    },
    settings: settings,
    initial: TrailDefaultSettings.of(sudokuTrailCard.route),
  );
  final levels = legacy.withTrailOrder(order);
  final encoded = jsonEncode(order.map((step) => step.toJson()).toList());
  if (state.activeProfile != profile) return null;
  return SudokuTrailProfile._(
    levels,
    profile,
    saved,
    encoded,
    complete ? roster : null,
    settings,
  );
}
