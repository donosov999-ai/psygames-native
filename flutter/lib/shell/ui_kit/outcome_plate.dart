import 'package:flutter/material.dart';

import '../aurora_glass.dart';
import '../game_colors.dart';
import '../l10n.dart';

/// The same surface for a round and a short victory.
/// Tone is a presentation decision, not a source of rewards or progression.
class OutcomePlate extends StatelessWidget {
  const OutcomePlate({
    super.key,
    required this.child,
    this.success = false,
    this.padding = const EdgeInsets.all(16),
    this.profileGlass = false,
  });

  final Widget child;
  final bool success;
  final EdgeInsetsGeometry padding;
  final bool profileGlass;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final gold = dark
        ? ChromePilot.resultNightReward
        : ChromePilot.resultDayReward;
    final edge = success ? gold : scheme.outlineVariant;
    final surface = dark ? scheme.surface : ChromePilot.resultDaySurface;
    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: profileGlass
            ? AuroraGlass.resultPanel(context)
            : BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(
                      edge.withValues(alpha: success ? .16 : .06),
                      surface,
                    ),
                    surface,
                    Color.alphaBlend(edge.withValues(alpha: .08), surface),
                  ],
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: edge.withValues(alpha: .76)),
              ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// An explicitly supplied result, never parsed out of localized score copy.
class OutcomeMetric {
  const OutcomeMetric({required this.value, required this.label});
  factory OutcomeMetric.correctAnswers(int correct, int total) => OutcomeMetric(
    value: L.f('outcomeCorrectOf', {'n': '$correct', 'total': '$total'}),
    label: L.t('outcomeCorrectAnswers'),
  );

  final String value;
  final String label;
}

class OutcomeFigure extends StatelessWidget {
  const OutcomeFigure({super.key, required this.metric, this.success = false});
  final OutcomeMetric metric;
  final bool success;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = success
        ? (theme.brightness == Brightness.dark
              ? ChromePilot.resultNightReward
              : ChromePilot.resultDayReward)
        : theme.colorScheme.onSurface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          metric.value,
          key: const Key('outcome-metric-value'),
          textAlign: TextAlign.center,
          style: theme.textTheme.displaySmall?.copyWith(
            fontWeight: FontWeight.w900,
            color: ink,
          ),
        ),
        Text(metric.label, textAlign: TextAlign.center),
      ],
    );
  }
}
