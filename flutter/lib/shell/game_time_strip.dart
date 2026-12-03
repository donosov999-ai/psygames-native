import 'package:flutter/material.dart';

import 'game_colors.dart';
import 'l10n.dart';

/// Time within the current attempt, not level or workout completion.
/// The game supplies its existing clock; the strip cannot start or alter it.
class GameTimeProgress {
  const GameTimeProgress({required this.elapsedMs, required this.totalMs});

  const GameTimeProgress.fromRemaining({
    required int remainingMs,
    required this.totalMs,
  }) : elapsedMs = totalMs - remainingMs;

  final int elapsedMs;
  final int totalMs;

  double get fraction =>
      totalMs > 0 ? (elapsedMs / totalMs).clamp(0.0, 1.0) : 0;
  int get remainingSeconds =>
      totalMs <= 0 ? 0 : (totalMs - elapsedMs.clamp(0, totalMs) + 999) ~/ 1000;
}

class GameTimeStrip extends StatelessWidget {
  const GameTimeStrip({super.key, required this.progress});

  final GameTimeProgress progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    final color = GameColors.of(context).highlight;
    return Semantics(
      label: L.t('timeLeftLabel'),
      value: '${progress.remainingSeconds} ${L.t('secShort')}',
      excludeSemantics: true,
      child: GameProgressRail(
        track: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: theme.onSurface.withValues(alpha: 0.18)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    key: const Key('game-time-fill'),
                    widthFactor: progress.fraction,
                    heightFactor: 1,
                    child: ColoredBox(color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared geometry for time and exercise-count tracks; callers own semantics.
class GameProgressRail extends StatelessWidget {
  const GameProgressRail({super.key, required this.track});

  final Widget track;
  static const double height = 22;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          textDirection: TextDirection.ltr,
          children: [
            Icon(Icons.play_arrow_rounded, size: 16, color: theme.onSurface),
            const SizedBox(width: 6),
            Expanded(child: track),
            const SizedBox(width: 6),
            Icon(Icons.sports_score, size: 17, color: theme.onSurface),
          ],
        ),
      ),
    );
  }
}
