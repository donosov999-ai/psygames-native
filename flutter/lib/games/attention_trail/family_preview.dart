import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/attention_presentation.dart';
import '../ant/model.dart';
import '../ant/screen.dart';
import '../bart/model.dart';
import '../bart/screen.dart';
import '../cpt/model.dart';
import '../cpt/screen.dart';
import '../flanker/model.dart';
import '../flanker/screen.dart';
import '../gonogo/model.dart';
import '../gonogo/screen.dart';
import '../inhibition/model.dart';
import '../inhibition/screen.dart';
import '../iowa/model.dart';
import '../iowa/screen.dart';
import '../prl/model.dart';
import '../prl/screen.dart';
import '../simon/model.dart';
import '../simon/screen.dart';
import '../stop_signal/screen.dart';
import '../stroop/model.dart' show stroopExtraLevels;
import '../stroop/screen.dart';
import '../stroop_emotional/screen.dart';
import '../switching_task/model.dart' show switchingExtraLevels;
import '../switching_task/screen.dart';

// Presentation for modes whose progress is owned by the native game. The
// suite inventory still owns membership. 999 is LevelLadder's default cap
// for games with a continued ladder; authored finite games use their own cap.
const attentionFamilyLevels = <String, int>{
  '/games/stroop': 999,
  '/games/stroop-emotional': 999,
  '/games/flanker': 999,
  '/games/simon': 999,
  '/games/choice-rt': 999,
  '/games/ant': antMaxLevel,
  '/games/cpt': cptMaxLevel,
  '/games/switching-task': 999,
  '/games/inhibition': inhibitionMaxLevel,
  '/games/go-no-go': 999,
  '/games/stop-signal': 999,
  '/games/prl': prlMaxLevel,
  '/games/iowa': iowaMaxLevel,
  '/games/bart': bartMaxLevel,
  '/games/stroop-extended': stroopExtraLevels,
  '/games/flanker-extended': flankerExtraLevels,
  '/games/simon-extended': simonExtraLevels,
  '/games/switching-extended': switchingExtraLevels,
};

final attentionFamilyExamples = <String, Widget>{
  for (final route in attentionFamilyLevels.keys)
    route: _AttentionFamilyExample(
      key: ValueKey('attention-family-example-$route'),
      route: route,
    ),
};

class _AttentionFamilyExample extends StatelessWidget {
  const _AttentionFamilyExample({super.key, required this.route});

  final String route;

  @override
  Widget build(BuildContext context) {
    final sample = switch (route) {
      '/games/stroop' || '/games/stroop-extended' => const StroopSetupPreview(),
      '/games/stroop-emotional' => const EmotionalStroopExample(),
      '/games/flanker' || '/games/flanker-extended' => FlankerRow(
        preview: true,
        trial: flankerDemoTrials().firstWhere(
          (trial) => trial.kind == FlankerKind.incongruent,
        ),
        gapPx: FlankerLevel.of(1, extended: route.endsWith('-extended')).gapPx,
        centerColor: GameColors.of(context).onCell,
      ),
      '/games/simon' || '/games/simon-extended' => SizedBox(
        width: 300,
        height: 152,
        child: SimonStimulus(trial: simonDemoTrials().last, preview: true),
      ),
      '/games/choice-rt' => const Icon(Icons.arrow_back, size: 88),
      '/games/ant' => AntField(trial: antDemoTrials().last, preview: true),
      '/games/cpt' => Text(
        'X',
        style: TextStyle(
          color: cptStimulusInk(context, StimColor.ink),
          fontSize: 100,
          fontWeight: FontWeight.w800,
        ),
      ),
      '/games/switching-task' || '/games/switching-extended' => const SwitchingSetupExample(),
      '/games/inhibition' => const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InhibitionStimulus.fixed(gng: GngStim.go, preview: true),
          SizedBox(width: 14),
          InhibitionStimulus.fixed(ss: SsSignal.stop, preview: true),
        ],
      ),
      '/games/go-no-go' => const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GoNoGoStimulus(stim: GoNoGoStim.go, preview: true),
          SizedBox(width: 20),
          GoNoGoStimulus(stim: GoNoGoStim.nogo, preview: true),
        ],
      ),
      '/games/stop-signal' => const StopSignalStimulus(
        stop: true,
        preview: true,
      ),
      '/games/prl' => const SizedBox(width: 248, child: PrlChoices()),
      '/games/iowa' => const SizedBox(width: 278, child: IowaDecks()),
      '/games/bart' => const BartBalloon(pumps: 5, preview: true),
      _ => const SizedBox.shrink(),
    };
    return Padding(
      padding: const EdgeInsets.all(8),
      child: AttentionPreviewPlate(
        slug: Uri.parse(route).pathSegments.last,
        example: FittedBox(fit: BoxFit.scaleDown, child: sample),
        objectArt: route == '/games/bart' || route == '/games/iowa',
      ),
    );
  }
}
