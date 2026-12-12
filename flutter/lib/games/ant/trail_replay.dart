import 'dart:math';

import 'model.dart';

enum AntStage { fixation, cue, blank, response, feedback }

List<AntDraw> antSchedule(AntLevel params, Random random) => List.unmodifiable(
  List.generate(params.trials, (_) {
    final trial = makeTrial(random.nextDouble);
    return (
      trial: trial,
      preMs: 400 + (random.nextDouble() * params.preJitterMs).floor(),
      blankMs:
          (trial.cue == CueType.none ? 400 : 300) +
          (random.nextDouble() * params.ctoaVarMs).floor(),
    );
  }),
);

Map<String, Object?> snapshotAnt(
  AntGame game,
  AntStage stage,
  int remainingMs, {
  required bool usedLesson,
}) => {
  'level': game.level,
  ...game.params.condition,
  'stage': stage.name,
  'remainingMs': remainingMs,
  'elapsedMs': game.elapsedMs,
  'usedLesson': usedLesson,
  'schedule': [
    for (final draw in game.schedule!)
      [
        draw.trial.cue.index,
        draw.trial.pos.index,
        draw.trial.dir.index,
        draw.trial.cong.index,
        draw.preMs,
        draw.blankMs,
      ],
  ],
  'taps': [
    for (final tap in game.taps)
      tap == null ? null : [tap.direction.index, tap.rtMs],
  ],
};

({
  AntGame game,
  AntStage stage,
  int remainingMs,
  AntOutcome? flash,
  bool usedLesson,
})?
restoreAnt(
  Map<String, Object?> raw,
  int level,
  int feedbackMs,
  int Function() now,
) {
  final params = AntLevel.of(level);
  final schedule = raw['schedule'];
  final taps = raw['taps'];
  final remaining = raw['remainingMs'];
  final elapsed = raw['elapsedMs'];
  final usedLesson = raw['usedLesson'];
  final stage = AntStage.values
      .where((s) => s.name == raw['stage'])
      .firstOrNull;
  if (raw['level'] != level ||
      params.condition.entries.any((e) => raw[e.key] != e.value) ||
      schedule is! List ||
      schedule.length != params.trials ||
      taps is! List ||
      taps.length > params.trials ||
      remaining is! int ||
      remaining < 0 ||
      elapsed is! int ||
      elapsed < 0 ||
      usedLesson is! bool ||
      stage == null ||
      (stage == AntStage.feedback
          ? taps.isEmpty
          : taps.length == params.trials)) {
    return null;
  }
  bool validIndex(int i, List<Object?> values) => i >= 0 && i < values.length;
  final draws = <AntDraw>[];
  for (final draw in schedule) {
    if (draw is! List || draw.length != 6 || draw.any((n) => n is! int)) {
      return null;
    }
    final [cue, pos, direction, cong, pre, blank] = draw.cast<int>();
    if (!validIndex(cue, CueType.values) ||
        !validIndex(pos, Position.values) ||
        !validIndex(direction, Direction.values) ||
        !validIndex(cong, Congruence.values) ||
        pre < 400 ||
        pre >= 400 + params.preJitterMs) {
      return null;
    }
    final cueType = CueType.values[cue];
    final minBlank = cueType == CueType.none ? 400 : 300;
    if (blank < minBlank || blank >= minBlank + params.ctoaVarMs) return null;
    draws.add((
      trial: antTrialFrom(
        cueType,
        Position.values[pos],
        Direction.values[direction],
        Congruence.values[cong],
      ),
      preMs: pre,
      blankMs: blank,
    ));
  }
  final game = AntGame(
    level: level,
    nowMs: now,
    schedule: List.unmodifiable(draws),
  )..begin(elapsedMs: elapsed);
  AntOutcome? flash;
  for (final tap in taps) {
    game.nextTrial();
    game.showTarget();
    if (tap == null) {
      flash = game.timeout();
    } else {
      if (tap is! List || tap.length != 2 || tap.any((n) => n is! int)) {
        return null;
      }
      final [direction, rt] = tap.cast<int>();
      if (!validIndex(direction, Direction.values) ||
          rt < 0 ||
          rt > params.windowMs) {
        return null;
      }
      flash = game.answer(Direction.values[direction], elapsedMs: rt);
    }
  }
  if (stage != AntStage.feedback) {
    flash = null;
    game.nextTrial();
  }
  if (stage == AntStage.cue && game.trial!.cue == CueType.none) return null;
  final limit = switch (stage) {
    AntStage.fixation => game.preDelayMs(),
    AntStage.cue => AntGame.cueMs,
    AntStage.blank => game.blankMs(game.trial!.cue),
    AntStage.response => params.windowMs,
    AntStage.feedback => feedbackMs,
  };
  if (remaining > limit) return null;
  if (stage == AntStage.response) {
    game.showTarget(elapsedMs: limit - remaining);
  }
  return (
    game: game,
    stage: stage,
    remainingMs: remaining,
    flash: flash,
    usedLesson: usedLesson,
  );
}
