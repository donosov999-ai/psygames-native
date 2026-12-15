import 'package:flutter/widgets.dart';

import '../../shell/js_compat.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_state.dart';
import '../counter/screen.dart';
import '../pattern/screen.dart';
import '../math_slider/screen.dart';
import 'plan.dart';

/// Use the existing transition so guest games keep their personal ladder.
Future<TransitOutcome> playStep(
  BuildContext context,
  SharedState state,
  LevelLadder host,
  Step step,
) {
  final Widget Function(SharedState) build = switch (step.route) {
    '/games/counter' => (state) => CounterScreen(
      state: state,
      rnd: createRng(step.taskId),
      trailRounds: step.rounds,
    ),
    '/games/pattern' => (state) => PatternScreen(
      state: state,
      rnd: createRng(step.taskId),
      trailRounds: step.rounds,
    ),
    '/games/math-slider' => (state) => MathSliderScreen(state: state),
    _ => throw ArgumentError.value(step.route, 'route'),
  };
  final rounds = step.rounds;
  final route = step.route == '/games/math-slider' && rounds != null
      ? '/games/math-slider?trials=$rounds'
      : step.route;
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
