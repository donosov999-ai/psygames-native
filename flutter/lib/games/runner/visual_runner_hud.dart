import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../search_runner/level.dart';
import '../visual_search/screen.dart' show VsGlyph;
import 'visual_runner.dart';

class VisualRunnerHud extends StatelessWidget {
  const VisualRunnerHud({super.key, required this.row});
  final WindowsRow row;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('runner-visual-hud'),
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            L.t('runnerVisualFind'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          VsGlyph(shape: row.target.shape, color: row.target.color, size: 23),
        ],
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          for (final (lane, group) in row.arches.indexed)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: DecoratedBox(
                  key: ValueKey('runner-visual-window-$lane'),
                  decoration: BoxDecoration(
                    color: const Color(0xff253952),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: const Color(0xff7894b2)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 69,
                        child: LayoutBuilder(
                          builder: (_, bounds) {
                            final size = (bounds.maxWidth / 4.2).clamp(
                              8.0,
                              21.0,
                            );
                            return Stack(
                              children: [
                                for (final item in group)
                                  Positioned(
                                    left:
                                        item.x.clamp(0, 1) *
                                        (bounds.maxWidth - size),
                                    top:
                                        (item.y / .75).clamp(0, 1) *
                                        (bounds.maxHeight - size),
                                    child: Transform.rotate(
                                      angle: math.pi * item.rot / 180,
                                      child: VsGlyph(
                                        shape: item.shape,
                                        color: item.color,
                                        size: size,
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                      Text(
                        VisualRunner.labels[lane],
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}
