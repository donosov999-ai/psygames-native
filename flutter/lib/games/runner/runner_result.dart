import 'package:flutter/widgets.dart';

import 'pilot_run.dart';

/// Итог забега уходит наружу здесь: сам экран не знает, под каким адресом он открыт.
class RunnerResultScope extends InheritedWidget {
  const RunnerResultScope({super.key, required this.onPassed, required super.child});
  final void Function(int stars) onPassed;

  static void report(BuildContext context, PilotRun run) {
    if (run.phase != RunnerPhase.passed) return;
    context.getInheritedWidgetOfExactType<RunnerResultScope>()?.onPassed(runnerStars(run));
  }

  @override
  bool updateShouldNotify(RunnerResultScope oldWidget) => false;
}

/// Одна звезда — взял порог, три — без потерь, две — не меньше середины между ними.
int runnerStars(PilotRun run) {
  if (run.score >= run.possible) return 3;
  return run.score * 2 >= run.goal + run.possible ? 2 : 1;
}
