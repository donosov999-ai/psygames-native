import 'package:flutter/material.dart';

import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/setup_scroll.dart';

bool get isSudokuFamilyOwned => GamePreset.isWarmup || GamePreset.isTransit;

bool showSudokuFamilyHome(bool ready) =>
    showPersonalGameHome(ready) && !GamePreset.flag('resume');

class SudokuFamilyHome extends StatelessWidget {
  const SudokuFamilyHome({
    super.key,
    required this.title,
    required this.lead,
    required this.controls,
    required this.onStart,
    this.startKey = const Key('game-start'),
    this.startLabel,
  });

  final String title;
  final GameSetupLead lead;
  final List<Widget> controls;
  final VoidCallback? onStart;
  final Key startKey;
  final String? startLabel;

  @override
  Widget build(BuildContext context) => GameShell(
    title: title,
    levelMap: false,
    allowPause: false,
    startAction: GameStartAction(
      key: startKey,
      label: startLabel,
      onTap: onStart,
    ),
    field: (_, height) => SetupScroll(
      height: height,
      onStart: null,
      shellOwnsStart: true,
      children: [lead, ...controls],
    ),
  );
}

/// Inline result for board games whose own [LevelLadder] records progression.
/// A session without a durable unlock never starts the animated walk.
Widget sudokuFamilyResult({
  required LevelLadder ladder,
  required bool won,
  required bool settled,
  required bool counted,
  required bool owned,
  required int? level,
  required VoidCallback next,
  required String nextLabel,
  String? score,
  Widget? details,
}) {
  if (!settled) return const SizedBox.shrink();
  const nextKey = Key('next');
  final ranked = !owned && level != null && (!won || counted);
  return LevelResult.adapt(
    ranked
        ? LevelOutcomeAdapter(
            passed: won,
            playedLevel: level,
            advanceLadder: ladder,
            layout: GameOutcomeLayout.inline,
            playNext: next,
            nextKey: nextKey,
            nextLabel: nextLabel,
            score: score,
            details: details,
            auto: false,
          )
        : ReportOutcomeAdapter(
            title: won ? L.t('done') : L.t('sameLevelRetry'),
            layout: GameOutcomeLayout.inline,
            score: score,
            details: details,
            action: owned
                ? null
                : GameResultAction(
                    key: nextKey,
                    label: nextLabel,
                    icon: won ? Icons.arrow_forward : Icons.refresh,
                    onTap: next,
                  ),
          ),
  );
}
