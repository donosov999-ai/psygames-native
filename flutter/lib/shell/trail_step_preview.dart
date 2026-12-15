import 'package:flutter/material.dart';

import 'setup_scroll.dart';

/// Passive preview data for the selected trail task. If its engine can render
/// the real field, the source provides that widget; otherwise use the selected
/// game's bundled preview. Never mount a game route inside a preview.
class TrailStepPreview {
  const TrailStepPreview({
    required this.taskId,
    required this.route,
    this.example,
  });

  final String taskId;
  final String route;
  final Widget? example;

  String get artId {
    final route = Uri.parse(this.route);
    final slug = route.pathSegments.lastOrNull ?? 'puzzles';
    final mode = route.queryParameters['mode'];
    if (slug == 'puzzles' && mode != null) {
      final engine = switch (mode.toLowerCase()) {
        'black box' => 'blackbox',
        'train tracks' => 'tracks',
        final name => name.replaceAll(' ', ''),
      };
      return 'puzzle_$engine';
    }
    return slug == 'solitaire-chess'
        ? 'chess_group'
        : slug.replaceAll('-', '_');
  }

  String get hubArt => switch (Uri.parse(route).path) {
    '/games/traffic-jam' => 'traffic-exit',
    final path => path.split('/').last,
  };
}

class TrailStepPreviewCard extends StatelessWidget {
  const TrailStepPreviewCard({super.key, required this.preview});

  final TrailStepPreview preview;

  @override
  Widget build(BuildContext context) {
    final art = preview.artId;
    final brightness = Theme.of(context).brightness.name;
    return IgnorePointer(
      child: ExcludeFocus(
        child: GameSetupPreview(
          key: ValueKey('hub-trail-preview-task-${preview.taskId}'),
          previewHeight: GameSetupPreview.trailHeight,
          art: preview.example != null ? null : 'assets/game_thumbs/$art.webp',
          fallback:
              preview.example ??
              Image.asset(
                'assets/game_icons/$art.webp',
                width: 100,
                height: 100,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => Image.asset(
                  'assets/hub_art/$brightness/${preview.hubArt}.webp',
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.extension_outlined, size: 54),
                ),
              ),
        ),
      ),
    );
  }
}
