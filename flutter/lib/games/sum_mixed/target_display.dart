import 'package:flutter/material.dart';

import '../../shell/l10n.dart';

/// The objective is the primary number in every «Собери сумму» mode.
class SumTargetDisplay extends StatelessWidget {
  const SumTargetDisplay({
    super.key,
    required this.value,
    required this.status,
    required this.targetKey,
    required this.statusKey,
    this.color,
    this.maxHeight = height,
  });

  static const height = 116.0;
  // Keep the digits easy to scan without competing with the 42–50 pt target.
  static double tileFontSize(double size) => (size * .40).clamp(12, 36);

  final int value;
  final String status;
  final Key targetKey;
  final Key statusKey;
  final Color? color;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final label = L.t('label_find_sum');
    final compact = maxHeight < 103;
    final caption = Text(
      label,
      style: theme.textTheme.labelMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    );
    final objective = DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 14 : 24,
          vertical: 3,
        ),
        child: Text(
          '$value',
          key: targetKey,
          style: TextStyle(
            fontFeatures: const [FontFeature.tabularFigures()],
            fontSize: compact ? 42 : 50,
            height: 1.05,
            fontWeight: FontWeight.w800,
            color: color ?? scheme.onPrimaryContainer,
          ),
        ),
      ),
    );
    return SizedBox(
      height: maxHeight,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (compact)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [caption, const SizedBox(width: 10), objective],
              )
            else ...[
              caption,
              const SizedBox(height: 3),
              objective,
            ],
            const SizedBox(height: 4),
            Text(status, key: statusKey, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
