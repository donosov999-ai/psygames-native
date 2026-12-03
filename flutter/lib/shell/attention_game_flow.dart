import 'package:flutter/material.dart';

import 'game_preset.dart';
import 'l10n.dart';
import 'level_ladder.dart';
import 'level_result.dart';
import 'setup_scroll.dart';
import 'shared_state.dart';
import 'suite_switch.dart';

/// The real setup for the selected game, independent of how its route was
/// found. Cards may be grouped, but a mode always displays its own data.
class AttentionHomeLead extends StatelessWidget {
  const AttentionHomeLead({
    super.key,
    required this.route,
    required this.state,
    required this.ladder,
    required this.onPick,
    this.iconArt,
    this.preview,
  });

  final String route;
  final SharedState state;
  final LevelLadder? ladder;
  final ValueChanged<int> onPick;
  final String? iconArt;
  final Widget? preview;

  @override
  Widget build(BuildContext context) {
    final slug = Uri.parse(route).pathSegments.last;
    final art = iconArt == null ? null : 'assets/game_icons/$iconArt.webp';
    const icon = Icons.psychology_outlined;
    final ranked = ladder;
    final stimulus = preview;
    final field = stimulus == null
        ? null
        : RepaintBoundary(
            key: ValueKey('attention-preview-$slug'),
            child: Padding(padding: const EdgeInsets.all(6), child: stimulus),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ranked == null)
          GameSetupLead(slug: slug, icon: icon, art: art, preview: field)
        else
          GameSetupLead.ranked(
            slug: slug,
            icon: icon,
            art: art,
            preview: field,
            ladder: ranked,
            onPick: onPick,
          ),
        if (!GamePreset.flag('hubModePicked'))
          SuiteSwitch(route: route, state: state),
      ],
    );
  }
}

Widget attentionRoundResult({
  required LevelLadder ladder,
  required int played,
  required bool passed,
  required bool counted,
  required VoidCallback retry,
  required VoidCallback playOn,
  required Key nextLevelKey,
  required Widget details,
  Key? titleKey,
  String? score,
}) {
  final opens = counted && ladder.lastUnlock?.from == played
      ? ladder.lastUnlock!.to
      : null;
  return LevelResult.rankedRound(
    passed: passed,
    countedWin: counted,
    playedLevel: played,
    ladder: ladder,
    titleKey: titleKey,
    nextKey: opens == null ? null : nextLevelKey,
    nextLabel: opens == null ? null : L.f('nextLevelBtn', {'n': '$opens'}),
    next: opens == null ? retry : playOn,
    score: score,
    details: details,
  );
}
