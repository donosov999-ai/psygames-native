import 'dart:math';

import 'model.dart';

enum PosnerStage { fixation, cue, blank, response, feedback }

List<PosnerDraw> posnerSchedule(PosnerLevel params, Random random) =>
    List.unmodifiable(
      List.generate(
        params.trials,
        (_) => (
          trial: makeTrial(random.nextDouble),
          cueDelayMs: 600 + (random.nextDouble() * 400).floor(),
          soaMs:
              params.soaMinMs +
              (random.nextDouble() * (params.soaMaxMs - params.soaMinMs))
                  .floor(),
        ),
      ),
    );

List<int> _condition(PosnerLevel level) => [
  level.trials,
  level.windowMs,
  level.soaMinMs,
  level.soaMaxMs,
];

Map<String, Object?> snapshotPosner(
  PosnerGame game,
  PosnerStage stage,
  int remainingMs, {
  required bool usedLesson,
}) => {
  'level': game.level,
  'rules': _condition(game.params),
  'stage': stage.name,
  'remainingMs': remainingMs,
  'elapsedMs': game.elapsedMs,
  'usedLesson': usedLesson,
  'schedule': [
    for (final draw in game.schedule!)
      [
        draw.trial.validity.index,
        draw.trial.targetSide.index,
        draw.cueDelayMs,
        draw.soaMs,
      ],
  ],
  'taps': [
    for (final tap in game.taps)
      tap == null ? null : [tap.side.index, tap.rtMs],
  ],
};

({
  PosnerGame game,
  PosnerStage stage,
  int remainingMs,
  PosnerOutcome? flash,
  bool usedLesson,
})?
restorePosner(
  Map<String, Object?> raw,
  int level,
  int cueMs,
  int feedbackMs,
  int Function() now,
) {
  final params = PosnerLevel.of(level);
  final expected = _condition(params);
  final rules = raw['rules'];
  final schedule = raw['schedule'];
  final taps = raw['taps'];
  final remaining = raw['remainingMs'];
  final elapsed = raw['elapsedMs'];
  final usedLesson = raw['usedLesson'];
  final stage = PosnerStage.values
      .where((s) => s.name == raw['stage'])
      .firstOrNull;
  if (raw['level'] != level ||
      rules is! List ||
      rules.length != expected.length ||
      expected.asMap().entries.any((e) => rules[e.key] != e.value) ||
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
      (stage == PosnerStage.feedback
          ? taps.isEmpty
          : taps.length == params.trials)) {
    return null;
  }
  final draws = <PosnerDraw>[];
  for (final draw in schedule) {
    if (draw is! List || draw.length != 4 || draw.any((n) => n is! int)) {
      return null;
    }
    final [kind, side, wait, soa] = draw.cast<int>();
    if (kind < 0 ||
        kind >= CueValidity.values.length ||
        side < 0 ||
        side >= PosnerSide.values.length ||
        wait < 600 ||
        wait >= 1000 ||
        soa < params.soaMinMs ||
        soa >= params.soaMaxMs) {
      return null;
    }
    final validity = CueValidity.values[kind];
    final target = PosnerSide.values[side];
    final cue = switch (validity) {
      CueValidity.valid => target,
      CueValidity.invalid => PosnerSide.values[1 - side],
      CueValidity.neutral => null,
    };
    draws.add((
      trial: PosnerTrial(cueDir: cue, targetSide: target, validity: validity),
      cueDelayMs: wait,
      soaMs: soa,
    ));
  }
  final game = PosnerGame(
    level: level,
    nowMs: now,
    schedule: List.unmodifiable(draws),
  )..begin(elapsedMs: elapsed);
  PosnerOutcome? flash;
  for (final tap in taps) {
    game.nextTrial();
    game.showTarget();
    if (tap == null) {
      flash = game.timeout();
    } else {
      if (tap is! List || tap.length != 2 || tap.any((n) => n is! int)) {
        return null;
      }
      final [side, rt] = tap.cast<int>();
      if (side < 0 ||
          side >= PosnerSide.values.length ||
          rt < 0 ||
          rt > params.windowMs) {
        return null;
      }
      flash = game.answer(PosnerSide.values[side], elapsedMs: rt);
    }
  }
  if (stage != PosnerStage.feedback) {
    flash = null;
    game.nextTrial();
  }
  final limit = switch (stage) {
    PosnerStage.fixation => game.cueDelayMs,
    PosnerStage.cue => cueMs,
    PosnerStage.blank => game.soaMs,
    PosnerStage.response => params.windowMs,
    PosnerStage.feedback => feedbackMs,
  };
  if (remaining > limit) return null;
  if (stage == PosnerStage.cue) game.showCue();
  if (stage == PosnerStage.response) {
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
