import 'dart:math';

import '../../shell/delayed_trial_flow.dart';
import 'model.dart';

List<PrlDraw> prlSchedule(PrlLevel params, int seed) {
  final next = Random(seed).nextDouble;
  return List.generate(
    params.trialsTotal,
    (_) => (
      reward: next(),
      threshold:
          params.revMin +
          (next() * (params.revMax - params.revMin + 1)).floor(),
    ),
  );
}

Map<String, Object?> snapshotPrl(
  PrlGame game,
  DelayedTrialStage phase,
  int remainingMs, {
  required bool usedLesson,
}) => {
  'level': game.level,
  ...game.params.condition,
  'phase': phase.name,
  'remainingMs': remainingMs,
  'usedLesson': usedLesson,
  'schedule': [
    for (final draw in game.schedule!)
      {'reward': draw.reward, 'threshold': draw.threshold},
  ],
  'choices': [for (final trial in game.trials) trial.choice.name],
};

({PrlGame game, DelayedTrialStage phase, int remaining, bool usedLesson})?
restorePrl(Map<String, Object?> raw, int level, int visibleMs) {
  final params = PrlLevel.of(level);
  final scheduleRows = raw['schedule'];
  final choices = raw['choices'];
  final remaining = raw['remainingMs'];
  final lesson = raw['usedLesson'];
  if (raw['level'] != level ||
      params.condition.entries.any((e) => raw[e.key] != e.value) ||
      scheduleRows is! List ||
      scheduleRows.length != params.trialsTotal ||
      choices is! List ||
      choices.length > params.trialsTotal ||
      remaining is! int ||
      remaining < 0 ||
      lesson is! bool) {
    return null;
  }
  try {
    final phase = DelayedTrialStage.values.byName(raw['phase'] as String);
    final limit = switch (phase) {
      DelayedTrialStage.ready => 0,
      DelayedTrialStage.waiting => params.feedbackDelayMs,
      DelayedTrialStage.shown => visibleMs,
    };
    final locked = phase != DelayedTrialStage.ready;
    if (remaining > limit ||
        (locked && choices.isEmpty) ||
        (!locked && choices.length == params.trialsTotal)) {
      return null;
    }
    final schedule = <PrlDraw>[];
    for (final value in scheduleRows) {
      final row = value as Map;
      final reward = row['reward'] as num;
      final threshold = row['threshold'] as int;
      if (!reward.isFinite ||
          reward < 0 ||
          reward >= 1 ||
          threshold < params.revMin ||
          threshold > params.revMax) {
        return null;
      }
      schedule.add((reward: reward.toDouble(), threshold: threshold));
    }
    final game = PrlGame(level: level, schedule: schedule)..begin();
    for (var i = 0; i < choices.length; i++) {
      final choice = Choice.values.byName(choices[i] as String);
      if (game.choose(choice) == null) return null;
      final pending = i == choices.length - 1 && locked;
      if (!pending || phase == DelayedTrialStage.shown) game.revealPending();
      if (!pending) game.closeTrial();
    }
    return (game: game, phase: phase, remaining: remaining, usedLesson: lesson);
  } on TypeError {
    return null;
  } on ArgumentError {
    return null;
  }
}
