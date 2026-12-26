import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../../shell/listening_prompt.dart';
import 'hearing_road.dart';
import 'hearing_road_audio.dart';

class HearingRoadHud extends StatelessWidget {
  const HearingRoadHud({
    super.key,
    required this.run,
    required this.audio,
    required this.ink,
    required this.onDraft,
    required this.onTapRhythm,
    required this.onUndoChar,
  });

  final HearingRoad run;
  final HearingRoadAudio audio;
  final Color ink;
  final VoidCallback onDraft, onTapRhythm, onUndoChar;

  Text _label(String text, {String? id, double size = 16}) => Text(
    text,
    key: id == null ? null : ValueKey(id),
    textAlign: TextAlign.center,
    style: TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: size),
  );

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (!run.hasPrompt && run.feedback != null)
        _label(run.feedback!, id: 'runner-hearing-recap'),
      if (run is! ListeningSpanRoad && run.hasPrompt && !run.inputUnlocked)
        _label(
          L.t(switch (run) {
            HearingChoiceRoad(chinese: true) => 'runnerHearTone',
            DictationRoad() => 'runnerHearPhrase',
            RhythmRoad() => 'runnerHearRhythm',
            _ => 'runnerPhonemeListen',
          }),
          id: 'runner-hearing-listen',
        ),
      ListeningPromptStatus(
        controller: audio.controller,
        soundOn: audio.soundOn,
        errorKey: const Key('runner-hearing-error'),
      ),
      if (run case final ListeningSpanRoad span) ...[
        _label(
          '${L.t('round')} ${span.round}/${span.possible}',
          id: 'runner-listening-span-round',
        ),
        _label(switch (span.lastRoundCorrect) {
          true => L.t('runnerListeningSpanMatched'),
          false => L.t('runnerListeningSpanMissed'),
          null when span.inputUnlocked => L.f('runnerListeningSpanRecall', {
            'i': '${span.pickedCount + 1}',
            'n': '${ListeningSpanRoad.settings.span}',
          }),
          _ => L.t('lspanListening'),
        }, id: 'runner-listening-span-state'),
      ],
      if (run is DictationRoad && run.inputUnlocked) ...[
        _label(
          (run as DictationRoad).mask,
          id: 'runner-dictation-mask',
          size: 19,
        ),
        if (run.draft.isNotEmpty) _label(run.draft, id: 'runner-open-draft'),
      ],
      if (run is RhythmRoad && run.inputUnlocked) ...[
        _label(L.t('runnerRhythmRepeat')),
        FilledButton.icon(
          key: const Key('runner-rhythm-tap'),
          onPressed: run.aimedGate == null ? onTapRhythm : null,
          icon: const Icon(Icons.touch_app),
          label: Text(L.t('runnerRhythmTap')),
        ),
        _label(
          L.f('runnerRhythmTaps', {'n': '${(run as RhythmRoad).taps}'}),
          id: 'runner-rhythm-taps',
        ),
      ],
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          if (run is! ListeningSpanRoad || audio.controller.failed)
            TextButton(
              key: const Key('runner-hearing-replay'),
              onPressed: audio.canReplay && run.aimedGate == null
                  ? audio.replay
                  : null,
              style: TextButton.styleFrom(
                foregroundColor: ink,
                disabledForegroundColor: ink.withAlpha(140),
              ),
              child: Text(L.t('runnerPhonemeReplay')),
            ),
          if (run is DictationRoad && run.inputUnlocked) ...[
            TextButton.icon(
              key: const Key('runner-open-editor'),
              onPressed: run.canEdit ? onDraft : null,
              style: TextButton.styleFrom(foregroundColor: ink),
              icon: const Icon(Icons.edit_outlined),
              label: Text(L.t('runnerOpenEditor')),
            ),
            IconButton(
              key: const Key('runner-dictation-undo'),
              tooltip: L.t('btn_undo'),
              onPressed: run.canEdit ? onUndoChar : null,
              icon: const Icon(Icons.undo),
              color: ink,
            ),
          ],
        ],
      ),
    ],
  );
}
