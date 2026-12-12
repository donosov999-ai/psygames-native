import 'dart:math';

import 'model.dart';

enum InhibitionStage { fixation, beforeStop, response, feedback }

List<InhibitionDraw> inhibitionSchedule(
  InhibitionLevel params,
  SubMode mode,
  Random random,
) => List.unmodifiable(
  List.generate(params.trials, (i) {
    final kind = pickTrialKind(mode, i);
    return switch (kind) {
      TrialKind.gng => (
        gng: pickGngStimulus(random.nextDouble),
        stop: null,
        delayMs: 500 + (random.nextDouble() * 300).floor(),
      ),
      TrialKind.ss => (
        gng: null,
        stop: random.nextDouble() < params.stopProb,
        delayMs: 600 + (random.nextDouble() * 400).floor(),
      ),
    };
  }),
);

Map<String, Object?> snapshotInhibition(
  InhibitionGame game,
  InhibitionStage stage,
  int remainingMs, {
  required bool usedLesson,
}) => {
  'level': game.level,
  'mode': game.mode.name,
  ...game.params.condition,
  'stage': stage.name,
  'remainingMs': remainingMs,
  'elapsedMs': game.elapsedMs,
  'usedLesson': usedLesson,
  'schedule': [
    for (final draw in game.schedule!)
      [draw.gng?.index, draw.stop, draw.delayMs],
  ],
  'taps': List<int?>.of(game.taps),
};

({
  InhibitionGame game,
  InhibitionStage stage,
  int remainingMs,
  InhibitionOutcome? flash,
  bool usedLesson,
})?
restoreInhibition(
  Map<String, Object?> raw,
  int level,
  SubMode mode,
  int feedbackMs,
  int Function() now,
) {
  final params = InhibitionLevel.of(level);
  final schedule = raw['schedule'];
  final taps = raw['taps'];
  final remaining = raw['remainingMs'];
  final elapsed = raw['elapsedMs'];
  final usedLesson = raw['usedLesson'];
  final stage = InhibitionStage.values
      .where((s) => s.name == raw['stage'])
      .firstOrNull;
  if (raw['level'] != level ||
      raw['mode'] != mode.name ||
      params.condition.entries.any((e) => raw[e.key] != e.value) ||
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
      usedLesson is! bool ||
      stage == null ||
      (stage == InhibitionStage.feedback
          ? taps.isEmpty
          : taps.length == params.trials)) {
    return null;
  }
  final draws = <InhibitionDraw>[];
  for (var i = 0; i < schedule.length; i++) {
    final row = schedule[i];
    if (row is! List || row.length != 3 || row[2] is! int) return null;
    final ms = row[2] as int;
    if (pickTrialKind(mode, i) == TrialKind.gng) {
      final stim = row[0];
      if (stim is! int ||
          stim < 0 ||
          stim >= GngStim.values.length ||
          row[1] != null ||
          ms < 500 ||
          ms >= 800) {
        return null;
      }
      draws.add((gng: GngStim.values[stim], stop: null, delayMs: ms));
    } else {
      final stop = row[1];
      if (row[0] != null || stop is! bool || ms < 600 || ms >= 1000) {
        return null;
      }
      draws.add((gng: null, stop: stop, delayMs: ms));
    }
  }
  final game = InhibitionGame(
    level: level,
    mode: mode,
    nowMs: now,
    schedule: List.unmodifiable(draws),
  )..begin(elapsedMs: elapsed);
  InhibitionOutcome? flash;
  for (final tap in taps) {
    game.nextTrial();
    if (game.kind == TrialKind.ss) game.showSsGo();
    flash = tap is int ? game.press(elapsedMs: tap) : game.timeout();
    if (flash == null) return null;
    game.clearStimulus();
  }
  if (stage == InhibitionStage.feedback) {
    final limit = game.kind == TrialKind.gng ? game.gngGapMs() : feedbackMs;
    if (remaining > limit) return null;
  } else {
    flash = null;
    final atGo = stage == InhibitionStage.response;
    game.nextTrial(stimulusElapsedMs: atGo ? params.goWindowMs - remaining : 0);
    switch (stage) {
      case InhibitionStage.fixation:
        if (game.kind != TrialKind.ss || remaining > game.fixationMs()) {
          return null;
        }
      case InhibitionStage.beforeStop:
        if (game.kind != TrialKind.ss ||
            !game.isStopTrial ||
            remaining > params.ssdMs) {
          return null;
        }
        game.showSsGo(stimulusElapsedMs: params.ssdMs - remaining);
      case InhibitionStage.response:
        final stopAlreadyShown = game.kind == TrialKind.ss && game.isStopTrial;
        final visibleMs =
            params.goWindowMs - (stopAlreadyShown ? params.ssdMs : 0);
        if (remaining > visibleMs) return null;
        if (game.kind == TrialKind.ss) {
          game.showSsGo(stimulusElapsedMs: params.goWindowMs - remaining);
          if (stopAlreadyShown) game.showSsStop();
        }
      case InhibitionStage.feedback:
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
