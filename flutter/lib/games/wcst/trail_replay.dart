import 'dart:math';

import '../../shell/delayed_trial_flow.dart';
import 'model.dart';

WcstDeal wcstDeal(WcstLevel params, Random random) => (
  initialRule: SortRule.values[random.nextInt(SortRule.values.length)],
  cards: List.unmodifiable(
    List.generate(
      params.trials,
      (_) => makeTarget(params.discriminatingShare, random.nextDouble),
    ),
  ),
  switches: List.unmodifiable(
    List.generate(
      params.trials ~/ params.ruleChangeStreak,
      (_) => random.nextInt(SortRule.values.length - 1),
    ),
  ),
);

Map<String, Object?> snapshotWcst(
  WcstGame game,
  DelayedTrialStage stage,
  int remainingMs, {
  required bool usedLesson,
}) => {
  'level': game.level,
  ...game.params.condition,
  'phase': stage.name,
  'remainingMs': remainingMs,
  'usedLesson': usedLesson,
  'initialRule': game.deal!.initialRule.index,
  'cards': [
    for (final card in game.deal!.cards)
      [card.color.index, card.shape.index, card.count],
  ],
  'switches': game.deal!.switches,
  'choices': game.choices.toList(),
};

({
  WcstGame game,
  DelayedTrialStage stage,
  int remaining,
  bool usedLesson,
  int? flashIdx,
  bool flashOk,
  bool ruleShiftNote,
})?
restoreWcst(Map<String, Object?> raw, int level, int feedbackMs) {
  final params = WcstLevel.of(level);
  final initialRule = raw['initialRule'];
  final cards = raw['cards'];
  final switches = raw['switches'];
  final choices = raw['choices'];
  final remaining = raw['remainingMs'];
  final usedLesson = raw['usedLesson'];
  final shown = raw['phase'] == DelayedTrialStage.shown.name;
  if (raw['level'] != level ||
      params.condition.entries.any((e) => raw[e.key] != e.value) ||
      initialRule is! int ||
      initialRule < 0 ||
      initialRule >= SortRule.values.length ||
      cards is! List ||
      cards.length != params.trials ||
      switches is! List ||
      switches.length != params.trials ~/ params.ruleChangeStreak ||
      switches.any(
        (i) => i is! int || i < 0 || i >= SortRule.values.length - 1,
      ) ||
      choices is! List ||
      choices.length > params.trials ||
      choices.any((i) => i is! int || i < 0 || i >= wcstRefCards.length) ||
      remaining is! int ||
      remaining < 0 ||
      usedLesson is! bool ||
      (shown && (choices.isEmpty || remaining > feedbackMs)) ||
      (!shown &&
          (raw['phase'] != DelayedTrialStage.ready.name ||
              remaining != 0 ||
              choices.length == params.trials))) {
    return null;
  }
  final targets = <WcstCard>[];
  for (final card in cards) {
    if (card is! List || card.length != 3 || card.any((n) => n is! int)) {
      return null;
    }
    final [color, shape, count] = card.cast<int>();
    if (color < 0 ||
        color >= CardColor.values.length ||
        shape < 0 ||
        shape >= CardShape.values.length ||
        count < 1 ||
        count > 4) {
      return null;
    }
    targets.add(
      WcstCard(
        color: CardColor.values[color],
        shape: CardShape.values[shape],
        count: count,
      ),
    );
  }
  final game = WcstGame(
    level: level,
    deal: (
      initialRule: SortRule.values[initialRule],
      cards: List.unmodifiable(targets),
      switches: List<int>.unmodifiable(switches.cast<int>()),
    ),
  )..begin();
  int? flashIdx;
  var flashOk = false;
  var ruleShiftNote = false;
  for (var i = 0; i < choices.length; i++) {
    final wasJustChanged = game.awaitingCatch;
    final choice = choices[i] as int;
    final outcome = game.pick(choice);
    if (outcome == null) return null;
    if (shown && i == choices.length - 1) {
      flashIdx = choice;
      flashOk = outcome == WcstOutcome.hit;
      ruleShiftNote = !flashOk && wasJustChanged;
    } else {
      game.closeTrial();
      game.nextTrial();
    }
  }
  return (
    game: game,
    stage: shown ? DelayedTrialStage.shown : DelayedTrialStage.ready,
    remaining: remaining,
    usedLesson: usedLesson,
    flashIdx: flashIdx,
    flashOk: flashOk,
    ruleShiftNote: ruleShiftNote,
  );
}
