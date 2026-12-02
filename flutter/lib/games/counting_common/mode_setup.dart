import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_rules.dart';
import '../../shell/setup_scroll.dart';

/// A mode home can render a passive example; it never begins a live attempt.
class CountingModeSetup extends StatelessWidget {
  const CountingModeSetup({
    super.key,
    required this.title,
    required this.slug,
    required this.icon,
    required this.ladder,
    required this.rules,
    required this.summary,
    required this.onPick,
    required this.onStart,
    this.onLesson,
    this.art,
    this.preview,
    this.mode,
    this.settings = const [],
    this.startKey = const Key('game-start'),
    this.levelRule,
  });

  final String title, slug, rules, summary;
  final String? mode;
  final IconData icon;
  final LevelLadder ladder;
  final ValueChanged<int> onPick;
  final VoidCallback onStart;
  final VoidCallback? onLesson;
  final String? art;
  final Widget? preview;
  final List<Widget> settings;
  final Key startKey;
  final LevelRuleSpot? levelRule;

  @override
  Widget build(BuildContext context) => GameShell(
    title: title,
    allowPause: false,
    onLesson: onLesson,
    levelRule: levelRule,
    startAction: GameStartAction(key: startKey, onTap: onStart),
    field: (context, height) => ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        GameSetupLead.ranked(
          slug: slug,
          icon: icon,
          art: art,
          preview: preview,
          ladder: ladder,
          onPick: onPick,
        ),
        if (mode case final label?) ...[
          Text(label, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
        ],
        ...settings,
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
