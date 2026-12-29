import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_map.dart';
import '../../shell/puzzle_cover_art.dart';
import '../../shell/setup_scroll.dart';

class SpatialCourseSetup extends StatelessWidget {
  const SpatialCourseSetup({
    super.key,
    required this.title,
    required this.route,
    required this.ladder,
    required this.level,
    required this.rule,
    required this.ready,
    required this.onPick,
    required this.onStart,
    this.onRules,
    this.onLesson,
    this.preview,
    this.settings,
  });

  final String title, route, rule;
  final LevelLadder ladder;
  final int level;
  final bool ready;
  final ValueChanged<int> onPick;
  final VoidCallback onStart;
  final VoidCallback? onRules, onLesson;
  final Widget? preview;
  final Widget? settings;

  @override
  Widget build(BuildContext context) => GameShell(
    title: title,
    allowPause: false,
    onRules: onRules,
    onLesson: onLesson,
    startAction: ready ? GameStartAction(onTap: onStart) : null,
    field: (_, height) => !ready
        ? const Center(child: CircularProgressIndicator())
        : SetupScroll(
            height: height,
            shellOwnsStart: true,
            onStart: null,
            children: [
              GameSetupLead(
                slug: ladder.gameId,
                icon: Icons.view_in_ar_outlined,
                art: PuzzleCoverArt.forRoute(route),
                preview: preview,
                artFit: BoxFit.cover,
                squareArt: route == '/games/program-robot',
                trail: LadderSetupTrail(
                  ladder: ladder,
                  current: level,
                  onPick: onPick,
                ),
              ),
              if (settings case final controls?) ...[
                controls,
                const SizedBox(height: 12),
              ],
              Text(rule, textAlign: TextAlign.center),
            ],
          ),
  );
}
