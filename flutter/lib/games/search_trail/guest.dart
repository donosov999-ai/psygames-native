import 'package:flutter/widgets.dart';

import '../../shell/js_compat.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/adaptive_trail_scope.dart';
import '../visual_search/screen.dart';
import '../find_differences/screen.dart';
import '../hidden_character/screen.dart';
import '../kids_find/screen.dart';
import '../mahjong/screen.dart';
import '../monster_traits/missing_screen.dart';
import '../monster_traits/screen.dart';
import '../object_tracker/screen.dart';
import '../proofreading/screen.dart';
import '../puzzles/screen.dart';
import '../schulte/screen.dart';
import '../schulte/trail_table.dart';
import '../sdmt/screen.dart';
import '../set_game/screen.dart';
import '../submarines/screen.dart';
import 'plan.dart';
import 'tatham_tasks.dart';

/// Use the existing transition so guest games keep their personal ladder.
Future<TransitOutcome> playStep(
  BuildContext context,
  SharedState state,
  LevelLadder host,
  Step step, {
  VoidCallback? skipAction,
}) {
  final effective = _resolveStep(context, step);
  final Widget Function(SharedState) build = switch (effective.route) {
    '/games/visual-search' => (state) => VisualSearchScreen(
      state: state,
      rnd: createRng(effective.taskId),
      trials: effective.rounds ?? 8,
    ),
    '/games/find-differences' => (state) => FindDifferencesScreen(
      state: state,
      rnd: createRng(effective.taskId),
      trailRounds: effective.rounds,
    ),
    '/games/set-game' => (state) => SetGameScreen(
      state: state,
      rnd: createRng(effective.taskId),
      trailRounds: effective.rounds,
    ),
    SchulteTrailTable.route => (state) {
      final table = SchulteTrailTable.byId[effective.taskId];
      if (table == null ||
          table.level != effective.gameLevel ||
          table.rules != effective.rules) {
        throw StateError('Unrecognized Schulte trail table: ${effective.taskId}');
      }
      return SchulteScreen(state: state, trailTable: table);
    },
    '/games/submarines' => (state) => SubmarinesScreen(state: state),
    '/games/monster-traits' => (state) => MonsterTraitsScreen(state: state),
    '/games/monster-traits?mode=missing' => (state) => MonsterMissingScreen(
      state: state,
    ),
    '/games/hidden-character' => (state) => HiddenCharacterScreen(state: state),
    '/games/kids-find' => (state) => KidsFindScreen(state: state),
    '/games/sdmt' => (state) => SdmtScreen(state: state),
    '/games/mahjong' => (state) => MahjongScreen(state: state),
    '/games/proofreading' => (state) => ProofreadingScreen(
      state: state,
      script: 'latin',
    ),
    '/games/object-tracker' => (state) => ObjectTrackerScreen(state: state),
    final route when searchTathamByRoute.containsKey(route) => (state) {
      final table = searchTathamById[effective.taskId];
      if (table == null ||
          searchTathamRoute(table.mode) != route ||
          table.level != effective.gameLevel ||
          searchTathamRules(table) != effective.rules) {
        throw StateError('Unrecognized Search puzzle: ${effective.taskId}');
      }
      return PuzzlesScreen(state: state, mode: table.mode, fixedTask: table);
    },
    _ => throw ArgumentError.value(effective.route, 'route'),
  };
  return LevelTransition.play(
    context,
    state: state,
    host: host,
    step: LadderTransit(
      game: effective.route,
      taskId: step.taskId,
      gameLevel: effective.gameLevel,
    ),
    buildGuest: build,
    skipAction: skipAction,
  );
}

/// Выбирает реальный уровень по освоенности, сохраняя исходный taskId
/// для зачёта в тропе.
Step _resolveStep(BuildContext context, Step published) {
  final adaptive = AdaptiveTrailScope.maybeOf(context);
  if (adaptive == null) return published;
  final catalog = sources[published.route];
  if (catalog == null || catalog.isEmpty) return published;
  final gameId = adaptive.gameOf(published.taskId);
  final target = adaptive.pickLevel(
    gameId,
    published.gameLevel,
    minLevel: catalog.first.gameLevel,
    maxLevel: catalog.last.gameLevel,
  );
  final resolved = catalog.lastWhere(
    (s) => s.gameLevel <= target,
    orElse: () => catalog.first,
  );
  return resolved;
}
