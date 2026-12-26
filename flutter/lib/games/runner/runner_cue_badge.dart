import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import 'runner_cues.dart';

/// An unobtrusive, non-interactive shared cue above the controls. A static
/// confirmation remains available when the OS requests reduced motion.
class RunnerCueBadge extends StatelessWidget {
  const RunnerCueBadge({super.key, required this.cue});
  final RunnerCue cue;

  static bool isVisible(RunnerCueKind kind) => switch (kind) {
    RunnerCueKind.checkpoint ||
    RunnerCueKind.gateCorrect ||
    RunnerCueKind.gateWrong ||
    RunnerCueKind.pointsPickup ||
    RunnerCueKind.shieldPickup => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    final (icon, text, color) = switch (cue.kind) {
      RunnerCueKind.checkpoint => (
        Icons.flag_rounded,
        L.t('runnerCueCheckpoint'),
        const Color(0xff88deff),
      ),
      RunnerCueKind.gateCorrect => (
        Icons.check_rounded,
        L.t('runnerCueGateCorrect'),
        const Color(0xff67efb9),
      ),
      RunnerCueKind.gateWrong => (
        Icons.close_rounded,
        L.t('runnerCueGateWrong'),
        const Color(0xffff9995),
      ),
      RunnerCueKind.pointsPickup => (
        Icons.star_rounded,
        L.f('runnerCuePoints', {'n': '${cue.value ?? 1}'}),
        const Color(0xffffca75),
      ),
      RunnerCueKind.shieldPickup => (
        Icons.shield_outlined,
        L.t('runnerCueShield'),
        const Color(0xff88deff),
      ),
      _ => (Icons.check_rounded, '', Colors.white),
    };
    final label = IgnorePointer(
      child: Semantics(
        liveRegion: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xee132a39),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: color.withValues(alpha: .78)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 19, color: color),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    text,
                    style: TextStyle(color: color, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return label;
    return TweenAnimationBuilder<double>(
      key: ValueKey(cue.id),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 265),
      curve: Curves.easeOutCubic,
      child: label,
      builder: (context, t, child) => Opacity(
        opacity: (.28 + t * .72).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 12),
          child: child,
        ),
      ),
    );
  }
}
