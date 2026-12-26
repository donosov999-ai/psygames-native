import 'package:flutter/material.dart';

import 'pilot_run.dart';

/// Итог забега уходит наружу здесь: сам экран не знает, под каким адресом он открыт.
class RunnerResultScope extends InheritedWidget {
  const RunnerResultScope({super.key, required this.onPassed, this.onNext, this.onLevels, required super.child});
  final void Function(int stars) onPassed;

  /// Следующий забег раздела и выбор уровня; пусто — забег открыт сам по себе.
  final VoidCallback? onNext, onLevels;

  static RunnerResultScope? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RunnerResultScope>();

  static void report(BuildContext context, PilotRun run, {int? stars}) {
    if (run.phase != RunnerPhase.passed) return;
    of(context)?.onPassed(stars ?? runnerStars(run));
  }

  @override
  bool updateShouldNotify(RunnerResultScope oldWidget) => false;
}

/// Одна звезда — взял порог, три — без потерь, две — не меньше середины между ними.
int runnerStars(PilotRun run) {
  if (run.score >= run.possible) return 3;
  return run.score * 2 >= run.goal + run.possible ? 2 : 1;
}

class RunnerStars extends StatelessWidget {
  const RunnerStars(this.stars, {super.key, this.size = 20});
  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$stars/3',
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var n = 1; n <= 3; n++)
            Icon(
              n <= stars ? Icons.star_rounded : Icons.star_outline_rounded,
              size: size,
              color: n <= stars ? const Color(0xFFF5A623) : Theme.of(context).colorScheme.outline,
            ),
        ],
      ),
    ),
  );
}
