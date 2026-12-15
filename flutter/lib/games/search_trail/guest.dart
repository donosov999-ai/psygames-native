import 'package:flutter/widgets.dart';

import '../../shell/js_compat.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_state.dart';
import '../visual_search/screen.dart';
import '../find_differences/screen.dart';
import '../schulte/screen.dart';
import '../schulte/trail_table.dart';
import '../set_game/screen.dart';
import 'plan.dart';

/// Use the existing transition so guest games keep their personal ladder.
Future<TransitOutcome> playStep(
  BuildContext context,
  SharedState state,
  LevelLadder host,
  Step step,
) {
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
    _ => throw ArgumentError.value(step.route, 'route'),
  };
  final route = step.route;
  return LevelTransition.play(
    context,
    state: state,
    host: host,
    step: LadderTransit(
      game: route,
      taskId: step.taskId,
      gameLevel: step.gameLevel,
    ),
    buildGuest: build,
  );
}
