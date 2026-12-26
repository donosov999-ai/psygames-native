import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../wcst/model.dart';
import '../wcst/screen.dart' show wcstColorHex;
import 'attention_choice_runner.dart';
import 'attention_stream_runner.dart';
import 'pilot_run.dart';
import 'reading_runner.dart';
import 'scenic_practice_runner.dart';

class FollowupRunnerHud extends StatelessWidget {
  const FollowupRunnerHud({
    super.key,
    required this.run,
    required this.ink,
    this.onClear,
    this.onSkip,
  });
  final LanePilotRun run;
  final Color ink;
  final VoidCallback? onClear, onSkip;

  Text _label(String text, {String? key, double size = 16}) => Text(
    text,
    key: key == null ? null : ValueKey(key),
    style: TextStyle(color: ink, fontSize: size, fontWeight: FontWeight.w700),
    textAlign: TextAlign.center,
  );

  @override
  Widget build(BuildContext context) => switch (run) {
    final AnagramRunner word => Column(
      children: [
        _label(
          word.assembled.padRight(word.word.letters.length, '·'),
          key: 'runner-anagram-letters',
          size: 25,
        ),
        if (!word.inputUnlocked)
          if (word.lastCorrect case final correct?)
            _label(
              '${correct ? '✓' : '×'} ${word.lastWord}',
              key: 'runner-anagram-feedback',
            ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          children: [
            TextButton(
              key: const Key('runner-anagram-clear'),
              style: TextButton.styleFrom(foregroundColor: ink),
              onPressed: word.inputUnlocked && word.assembled.isNotEmpty
                  ? onClear
                  : null,
              child: Text(L.t('runnerAnagramClear')),
            ),
            TextButton(
              key: const Key('runner-anagram-skip'),
              style: TextButton.styleFrom(foregroundColor: ink),
              onPressed: word.inputUnlocked ? onSkip : null,
              child: Text(L.t('runnerAnagramSkip')),
            ),
          ],
        ),
      ],
    ),
    final EmotionRunner emotion => _emotion(emotion),
    final EyePracticeRunner eye => Column(
      children: [
        _label(L.t(eye.step.instrKey), key: 'runner-eye-step'),
        if (eye.farFocus) _label(L.t('eyeFocusSub')),
        if (eye.palming) _label(L.t('eyePalmBlink')),
        _label('${eye.secondsLeft} ${L.t('secShort')}', size: 14),
      ],
    ),
    final PausePracticeRunner pause => Column(
      children: [
        _label(pause.cue['title'] as String? ?? '', key: 'runner-pause-step'),
        _label(pause.cue['cue'] as String? ?? '', size: 14),
        _label('${pause.secondsLeft} ${L.t('secShort')}', size: 14),
      ],
    ),
    final CptRunner cpt => Column(
      children: [
        SizedBox(
          height: 43,
          child: cpt.visible
              ? _label(cpt.trial!.letter, key: 'runner-cpt-visible', size: 32)
              : _label('·', key: 'runner-cpt-blank', size: 32),
        ),
        _label(
          '${cpt.secondsLeft} ${L.t('secShort')} · ${L.t('hud_errors')}: ${cpt.commissionCount}',
          size: 14,
        ),
      ],
    ),
    final InhibitionRunner stop => Column(
      children: [
        SizedBox(
          height: 49,
          child: stop.inputUnlocked
              ? Icon(
                  stop.signStop
                      ? Icons.pan_tool_rounded
                      : Icons.arrow_forward_rounded,
                  size: 36,
                  color: stop.signStop
                      ? const Color(0xffff9f9b)
                      : const Color(0xff88f8bd),
                  key: ValueKey(
                    stop.signStop
                        ? 'runner-inhibition-stop'
                        : 'runner-inhibition-go',
                  ),
                  semanticLabel: stop.signStop
                      ? L.t('runnerInhibitionBrake')
                      : L.t('runnerInhibitionMove'),
                )
              : _label('·', size: 28, key: 'runner-inhibition-wait'),
        ),
        _label('${stop.round}/${stop.possible}', size: 14),
      ],
    ),
    final WcstRunner wcst => Column(
      children: [
        _WcstTile(
          card: wcst.card,
          large: true,
          key: const Key('runner-wcst-card'),
        ),
        const SizedBox(height: 6),
        Row(
          textDirection: TextDirection.ltr,
          children: [
            for (final (i, card) in wcstRefCards.indexed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    children: [
                      _WcstTile(
                        card: card,
                        key: ValueKey('runner-wcst-ref-$i'),
                      ),
                      _label(String.fromCharCode(65 + i), size: 13),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
    final PrlRunner prl => Column(
      children: [
        _label('${L.t('score')}: ${prl.bank}', key: 'runner-prl-bank'),
        _label(
          switch (prl.payout) {
            true => '+10',
            false => '−5',
            null => '·',
          },
          key: 'runner-prl-payout',
          size: 28,
        ),
        _label('${prl.round}/${prl.possible}', size: 14),
      ],
    ),
    final RollBankRunner dice => Column(
      children: [
        _label(
          '${L.t('runnerRollBankYou')}: ${dice.playerBank} · +${dice.playerPosition - dice.playerBank}',
          key: 'runner-roll-player',
        ),
        _label(
          '${L.t('runnerRollBankRival')}: ${dice.opponentBank} · +${dice.opponentPosition - dice.opponentBank}',
          key: 'runner-roll-rival',
        ),
        _label(
          dice.face == null
              ? L.t(
                  dice.botTurn
                      ? 'runnerRollBankRivalTurn'
                      : 'runnerRollBankYourTurn',
                )
              : '${dice.lastMover == 0 ? L.t('runnerRollBankYou') : L.t('runnerRollBankRival')}: '
                    '${const ['⚀', '⚁', '⚂', '⚃', '⚄', '⚅'][dice.face! - 1]}',
          key: 'runner-roll-face',
        ),
      ],
    ),
    _ => const SizedBox.shrink(),
  };

  Widget _emotion(EmotionRunner run) {
    final answer = run.inputUnlocked ? null : run.feedback;
    final file = answer == null ? run.session.currentFile : answer.file;
    return Column(
      children: [
        if (file != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.asset(
              'assets/rmet/$file',
              key: const Key('runner-emotion-image'),
              semanticLabel: L.t('runnerEmotionImage'),
              height: 62,
              width: 174,
              fit: BoxFit.contain,
            ),
          ),
        SizedBox(
          height: 24,
          child: answer == null
              ? null
              : _label(
                  '${answer.correct ? '✓' : '×'} ${answer.chosen}',
                  key: 'runner-emotion-feedback',
                ),
        ),
      ],
    );
  }
}

class _WcstTile extends StatelessWidget {
  const _WcstTile({super.key, required this.card, this.large = false});
  final WcstCard card;
  final bool large;

  @override
  Widget build(BuildContext context) => Container(
    alignment: Alignment.center,
    height: large ? 51 : 39,
    constraints: BoxConstraints(minWidth: large ? 105 : 44),
    padding: const EdgeInsets.symmetric(horizontal: 5),
    decoration: BoxDecoration(
      color: const Color(0xfff4f1e7),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xff91a6ae)),
    ),
    child: Wrap(
      alignment: WrapAlignment.center,
      spacing: 1,
      children: [
        for (var i = 0; i < card.count; i++)
          Icon(
            switch (card.shape) {
              CardShape.circle => Icons.circle,
              CardShape.triangle => Icons.change_history_rounded,
              CardShape.square => Icons.square_rounded,
              CardShape.star => Icons.star,
            },
            color: wcstColorHex[card.color],
            size: large ? 21 : 12,
            key: ValueKey(
              'runner-wcst-${card.shape.name}-${card.color.name}-$i',
            ),
          ),
      ],
    ),
  );
}
