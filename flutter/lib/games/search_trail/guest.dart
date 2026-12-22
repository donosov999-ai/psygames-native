import 'package:flutter/widgets.dart';

import '../../shell/js_compat.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_state.dart';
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
  // The runner chose a complete authored task. Replacing the level or seed
  // here would award this task's ID for a different board (and lose intro rounds).
  final Widget Function(SharedState) build = switch (step.route) {
    '/games/visual-search' => (state) => VisualSearchScreen(
      state: state,
      rnd: createRng(step.taskId),
      trials: step.rounds ?? 8,
    ),
    '/games/find-differences' => (state) => FindDifferencesScreen(
      state: state,
      rnd: createRng(step.taskId),
      trailRounds: step.rounds,
    ),
    '/games/set-game' => (state) => SetGameScreen(
      state: state,
      rnd: createRng(step.taskId),
      trailRounds: step.rounds,
    ),
    SchulteTrailTable.route => (state) {
      final table = SchulteTrailTable.byId[step.taskId];
      if (table == null ||
          table.level != step.gameLevel ||
          table.rules != step.rules) {
        throw StateError('Unrecognized Schulte trail table: ${step.taskId}');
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
      final table = searchTathamById[step.taskId];
      if (table == null ||
          searchTathamRoute(table.mode) != route ||
          table.level != step.gameLevel ||
          searchTathamRules(table) != step.rules) {
        throw StateError('Unrecognized Search puzzle: ${step.taskId}');
      }
      return PuzzlesScreen(state: state, mode: table.mode, fixedTask: table);
    },
    _ => throw ArgumentError.value(step.route, 'route'),
  };
  return LevelTransition.play(
    context,
    state: state,
    host: host,
    step: LadderTransit(
      game: step.route,
      taskId: step.taskId,
      gameLevel: step.gameLevel,
    ),
    buildGuest: build,
    skipAction: skipAction,
  );
}
