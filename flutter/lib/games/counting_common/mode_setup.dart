import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/setup_scroll.dart';

/// A mode home uses only the selected level's rules. It never deals a board.
class CountingModeSetup extends StatelessWidget {
  const CountingModeSetup({
    super.key,
    required this.title,
    required this.mode,
    required this.slug,
    required this.icon,
    required this.ladder,
    required this.rules,
    required this.summary,
    required this.onPick,
    required this.onStart,
    this.onLesson,
    this.art,
  });

  final String title, mode, slug, rules, summary;
  final IconData icon;
  final LevelLadder ladder;
  final ValueChanged<int> onPick;
  final VoidCallback onStart;
  final VoidCallback? onLesson;
  final String? art;

  @override
  Widget build(BuildContext context) => GameShell(
    title: title,
    allowPause: false,
    onLesson: onLesson,
    startAction: GameStartAction(onTap: onStart),
    field: (context, height) => ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        GameSetupLead.ranked(
          slug: slug,
          icon: icon,
          art: art,
          ladder: ladder,
          onPick: onPick,
        ),
        Text(mode, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          summary,
          key: const Key('counting-setup-level-rules'),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 12),
        Text(rules),
      ],
    ),
  );
}

String countingRoundTime(int ms) => '${(ms / 1000).ceil()} ${L.t('secShort')}';
