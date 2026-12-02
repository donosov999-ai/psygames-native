import 'package:flutter/material.dart';

import 'l10n.dart';

/// A worked puzzle is a preview, not a result. Only a fresh, playable board
/// can reach the game's win flow.
class PuzzleSolutionPreview extends StatelessWidget {
  const PuzzleSolutionPreview({
    super.key,
    required this.board,
    required this.onRetry,
  });

  final Widget Function(double height) board;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, constraints) =>
              IgnorePointer(child: board(constraints.maxHeight)),
        ),
      ),
      PuzzleSolutionRetry(onRetry: onRetry),
    ],
  );
}

class PuzzleSolutionRetry extends StatelessWidget {
  const PuzzleSolutionRetry({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          L.t('fractalSolutionUsed'),
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
        OutlinedButton.icon(
          key: const Key('puzzle-solution-retry'),
          icon: const Icon(Icons.refresh),
          label: Text(L.t('sdkStartOver')),
          onPressed: onRetry,
        ),
      ],
    ),
  );
}
