import 'dart:math';

import 'model.dart';

enum StopSignalStage { fixation, beforeStop, response, feedback }

List<StopSignalDraw> stopSignalSchedule(
  StopSignalLevel params,
  Random random,
) => List.unmodifiable(
  List.generate(
    params.trials,
    (_) => (
      isStop: random.nextDouble() < params.stopProbability,
      fixationMs:
          params.fixMinMs + (random.nextDouble() * params.fixJitterMs).floor(),
    ),
  ),
);

List<num> _condition(StopSignalLevel params) => [
  params.trials,
  params.stopProbability,
  params.goWindowMs,
  params.fixMinMs,
  params.fixJitterMs,
  params.interTrialMs,
];

Map<String, Object?> snapshotStopSignal(
  StopSignalGame game,
  StopSignalStage stage,
  int remainingMs, {
  required bool usedLesson,
}) => {
  'level': game.level,
  'rules': _condition(game.params),
  'stage': stage.name,
  'remainingMs': remainingMs,
  'elapsedMs': game.elapsedMs,
  'usedLesson': usedLesson,
  'startSsd': game.initialSsd,
  'stopVisible': game.stopShown,
  'schedule': [
    for (final draw in game.schedule!) [draw.isStop, draw.fixationMs],
  ],
  'taps': [for (final trial in game.runTrials) trial.rtMs],
};

({
  StopSignalGame game,
  StopSignalStage stage,
  int remainingMs,
  StopOutcome? flash,
  bool usedLesson,
})?
restoreStopSignal(
  Map<String, Object?> raw,
  int level,
  int feedbackMs,
  int Function() now,
) {
  final params = StopSignalLevel.of(level);
  final schedule = raw['schedule'];
  final taps = raw['taps'];
  final remaining = raw['remainingMs'];
  final elapsed = raw['elapsedMs'];
  final startSsd = raw['startSsd'];
  final stopVisible = raw['stopVisible'];
  final usedLesson = raw['usedLesson'];
  final stage = StopSignalStage.values
      .where((s) => s.name == raw['stage'])
      .firstOrNull;
  final expected = _condition(params);
  final rules = raw['rules'];
  if (raw['level'] != level ||
      rules is! List ||
      rules.length != expected.length ||
      expected.asMap().entries.any((e) => rules[e.key] != e.value) ||
      schedule is! List ||
      schedule.length != params.trials ||
      taps is! List ||
      taps.length > params.trials ||
      taps.any(
        (n) => n != null && (n is! int || n < 0 || n > params.goWindowMs),
      ) ||
      remaining is! int ||
      remaining < 0 ||
      elapsed is! int ||
      elapsed < 0 ||
      startSsd is! int ||
      startSsd != clampSsd(startSsd) ||
      stopVisible is! bool ||
      usedLesson is! bool ||
      stage == null ||
      (stage == StopSignalStage.feedback
          ? taps.isEmpty || remaining > feedbackMs + params.interTrialMs
          : taps.length == params.trials)) {
    return null;
  }
  final draws = <StopSignalDraw>[];
  for (final item in schedule) {
    if (item is! List || item.length != 2) return null;
    final isStop = item[0];
    final fixation = item[1];
    if (isStop is! bool ||
        fixation is! int ||
        fixation < params.fixMinMs ||
        fixation >= params.fixMinMs + params.fixJitterMs) {
      return null;
    }
    draws.add((isStop: isStop, fixationMs: fixation));
  }
  final game = StopSignalGame(
    level: level,
    startSsd: startSsd,
    nowMs: now,
    schedule: List.unmodifiable(draws),
  )..begin(elapsedMs: elapsed);
  StopOutcome? flash;
  for (var i = 0; i < taps.length; i++) {
    final tap = taps[i];
    game.nextTrial();
    game.showGo();
    if (stage == StopSignalStage.feedback && i == taps.length - 1) {
      if (stopVisible && !game.isStopTrial) return null;
      if (stopVisible) game.showStop();
    }
    flash = tap is int ? game.press(elapsedMs: tap) : game.closeTrial();
  }
  if (stage != StopSignalStage.feedback) {
    flash = null;
    game.nextTrial();
    switch (stage) {
      case StopSignalStage.fixation:
        if (stopVisible || remaining > game.fixationMs) return null;
      case StopSignalStage.beforeStop:
        if (stopVisible || !game.isStopTrial || remaining > game.trialSsd) {
          return null;
        }
        game.showGo(elapsedMs: game.trialSsd - remaining);
      case StopSignalStage.response:
        if (stopVisible != game.isStopTrial ||
            remaining >
                params.goWindowMs - (game.isStopTrial ? game.trialSsd : 0)) {
          return null;
        }
        game.showGo(elapsedMs: params.goWindowMs - remaining);
        if (game.isStopTrial) game.showStop();
      case StopSignalStage.feedback:
        break;
    }
  }
  return (
    game: game,
    stage: stage,
    remainingMs: remaining,
    flash: flash,
    usedLesson: usedLesson,
  );
}
