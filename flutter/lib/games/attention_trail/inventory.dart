import 'dart:convert';

import '../stroop/model.dart' as stroop;
import '../stroop_emotional/model.dart' as emo;
import '../choice_rt/model.dart' as choice;
import '../flanker/model.dart' as flanker;
import '../simon/model.dart' as simon;
import '../ant/model.dart' as ant;
import '../cpt/model.dart' as cpt;
import '../switching_task/model.dart' as switching;
import '../wcst/model.dart' as wcst;
import '../gonogo/model.dart' as gonogo;
import '../stop_signal/ladder.dart' as stop;
import '../inhibition/model.dart' as inhibition;
import '../posner/model.dart' as posner;
import '../prl/model.dart' as prl;
import '../iowa/model.dart' as iowa;
import '../bart/model.dart' as bart;
import '../roll_and_bank/model.dart' as risk;

const attentionHubModeSuites = {
  'suite_stroop',
  'suite_arrows',
  'suite_stream',
  'suite_inhibition',
  'suite_decisions',
};

/// The stock level comes directly from the game model; no trial is generated.
class AttentionSource {
  const AttentionSource(
    this.route,
    this.labelKey,
    this.fingerprint, {
    this.maxLevel,
  });
  final String route;
  final String labelKey;
  final Object Function(int) fingerprint;

  /// Explicit game limit. Null means use the finite, saturated model formula.
  final int? maxLevel;

  List<int> get levels {
    final limit = maxLevel ?? 128;
    final signatures = [
      for (var i = 1; i <= limit; i++) jsonEncode(fingerprint(i)),
    ];
    if (maxLevel == null &&
        signatures.last != signatures[signatures.length - 2]) {
      throw StateError('$route: level formula has no confirmed finite limit');
    }
    var last = signatures.length - 1;
    if (maxLevel == null) {
      while (last > 0 && signatures[last] == signatures[last - 1]) {
        last--;
      }
    }
    return [
      for (var i = 0; i <= last; i++)
        if (i == 0 || signatures[i] != signatures[i - 1]) i + 1,
    ];
  }
}

/// Order of the first cycle, as requested; targets are intentionally excluded.
final attentionSources = <AttentionSource>[
  AttentionSource('/games/stroop', 'stroop', (n) {
    final p = stroop.StroopLevel.of(n);
    return [p.trials, p.windowMs, p.switchRate, p.decoys];
  }, maxLevel: stroop.stroopRegularMaxLevel),
  AttentionSource('/games/stroop-emotional', 'stroopEmotional', (n) {
    final p = emo.EmoLevel.of(n);
    return [p.trials, p.answerWindowMs, p.isiBaseMs, p.isiJitterMs];
  }, maxLevel: emo.emoRegularMaxLevel),
  AttentionSource('/games/choice-rt', 'choiceRt', (n) {
    final p = choice.ChoiceRtLevel.of(n);
    return [p.trials, p.windowMs, p.glyph.name, p.blocks];
  }, maxLevel: choice.choiceRtLevels),
  AttentionSource('/games/flanker', 'flanker', (n) {
    final p = flanker.FlankerLevel.of(n);
    return [p.trials, p.windowMs, p.pCong, p.pIncong, p.gapPx];
  }, maxLevel: flanker.flankerRegularMaxLevel),
  AttentionSource('/games/simon', 'simon', (n) {
    final p = simon.SimonLevel.of(n);
    return [p.trials, p.windowMs, p.preMinMs, p.preJitterMs];
  }, maxLevel: simon.simonRegularMaxLevel),
  AttentionSource(
    '/games/ant',
    'ant',
    (n) => ant.AntLevel.of(n).condition,
    maxLevel: ant.antMaxLevel,
  ),
  AttentionSource(
    '/games/cpt',
    'cpt',
    (n) => cpt.CptLevel.of(n).condition,
    maxLevel: cpt.cptMaxLevel,
  ),
  AttentionSource('/games/switching-task', 'switchingTask', (n) {
    final p = switching.SwitchLevel.of(n);
    return [p.trials, p.switchProbability, p.windowMs, p.decoys];
  }, maxLevel: switching.switchingMaxLevel),
  AttentionSource(
    '/games/wcst',
    'wcst',
    (n) => wcst.WcstLevel.of(n).condition,
    maxLevel: wcst.wcstMaxLevel,
  ),
  AttentionSource('/games/go-no-go', 'goNoGo', (n) {
    final p = gonogo.GoNoGoLevel.of(n);
    return [p.trials, p.windowMs, p.itiMinMs, p.itiJitterMs];
  }, maxLevel: gonogo.gonogoMaxLevel),
  AttentionSource('/games/stop-signal', 'stopSignal', (n) {
    final p = stop.StopSignalLevel.of(n);
    return [
      p.trials,
      p.stopProbability,
      p.goWindowMs,
      p.fixMinMs,
      p.fixJitterMs,
      p.interTrialMs,
    ];
  }, maxLevel: stop.stopSignalMaxLevel),
  AttentionSource(
    '/games/inhibition?mode=mixed',
    'inhibition',
    (n) => inhibition.InhibitionLevel.of(n).condition,
    maxLevel: inhibition.inhibitionMaxLevel,
  ),
  AttentionSource('/games/posner', 'posner', (n) {
    final p = posner.PosnerLevel.of(n);
    return [p.trials, p.windowMs, p.soaMinMs, p.soaMaxMs];
  }, maxLevel: posner.posnerMaxLevel),
  AttentionSource(
    '/games/prl',
    'prl',
    (n) => prl.PrlLevel.of(n).condition,
    maxLevel: prl.prlMaxLevel,
  ),
  AttentionSource(
    '/games/iowa',
    'iowa',
    (n) => iowa.IowaLevel.of(n).condition,
    maxLevel: iowa.iowaMaxLevel,
  ),
  AttentionSource(
    '/games/bart',
    'bart',
    (n) => bart.BartLevel.of(n).condition,
    maxLevel: bart.bartMaxLevel,
  ),
  AttentionSource('/games/roll-and-bank', 'rollAndBank', (n) {
    final p = risk.rollAndBankStep(n);
    return [p.goal, p.botHold, p.headStart, p.solved];
  }, maxLevel: risk.rollAndBankSteps),
];
