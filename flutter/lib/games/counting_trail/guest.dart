import 'package:flutter/widgets.dart';

import '../../shell/js_compat.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/credit_service.dart';
import '../counter/screen.dart';
import '../pattern/screen.dart';
import '../math_slider/screen.dart';
import '../math_sprint/screen.dart';
import '../number_bonds/screen.dart';
import '../puzzles/screen.dart';
import '../sum_mixed/route.dart';
import '../sum_mixed/screen.dart';
import 'plan.dart';
import 'puzzles.dart';
import 'trail_credit.dart';

/// Use the existing transition so guest games keep their personal ladder.
Future<TransitOutcome> playStep(
  BuildContext context,
  SharedState state,
  LevelLadder host,
  Step step, {
  VoidCallback? skipAction,
}) async {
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
    '/games/math-sprint' => (state) => MathSprintScreen(state: state),
    '/games/number-bonds' => (state) => NumberBondsScreen(state: state),
    sumMixedRoute => (state) => SumMixedScreen(state: state),
    final route when countingPuzzleByRoute.containsKey(route) => (state) {
      final task = countingPuzzleById[step.taskId];
      if (task == null ||
          countingPuzzleRoute(task.mode) != route ||
          task.level != step.gameLevel ||
          countingPuzzleRules(task) != step.rules) {
        throw StateError('Unrecognized Counting puzzle: ${step.taskId}');
      }
      return PuzzlesScreen(state: state, mode: task.mode, fixedTask: task);
    },
    _ => throw ArgumentError.value(step.route, 'route'),
  };
  final rounds = step.rounds;
  final route = step.route == '/games/math-slider' && rounds != null
      ? '/games/math-slider?trials=$rounds'
      : step.route;
  TrailGuestCredit? credit;
  if (countingExactSource(step) != null) {
    try {
      credit = (await countingCreditService(state))
          .guest(countingCreditHub, step.taskId);
    } catch (error) {
      debugPrint('Counting credit not ready: ${error.runtimeType}');
    }
  }
  if (!context.mounted) return TransitOutcome.left;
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
    credit: credit,
    skipAction: skipAction,
  );
}
