import 'package:flutter/material.dart';

import 'game_preset.dart';
import 'attention_presentation.dart';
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
    required this.preview,
    this.previewHeight = GameSetupPreview.height,
  });

  final String route;
  final SharedState state;
  final LevelLadder? ladder;
  final ValueChanged<int> onPick;
  final Widget preview;
  final double previewHeight;

  @override
  Widget build(BuildContext context) {
    final slug = Uri.parse(route).pathSegments.last;
    const icon = Icons.psychology_outlined;
    final ranked = ladder;
    final field = Padding(
      key: ValueKey('attention-preview-$slug'),
      padding: const EdgeInsets.all(6),
      child: AttentionPreviewPlate(
        slug: slug,
        example: preview,
        objectArt: slug == 'bart' || slug == 'iowa' || slug == 'roll-and-bank',
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ranked == null)
          GameSetupLead(
            slug: slug, icon: icon, preview: field,
            previewHeight: previewHeight,
          )
        else
          GameSetupLead.ranked(
            slug: slug,
            icon: icon,
            preview: field,
            previewHeight: previewHeight,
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
