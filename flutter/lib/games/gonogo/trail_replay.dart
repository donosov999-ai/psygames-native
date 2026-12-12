import 'dart:math';

import 'model.dart';

enum GoNoGoStage { firstDelay, window, gap }

List<GoNoGoDraw> goNoGoSchedule(GoNoGoLevel params, Random random) =>
    List.unmodifiable(
      List.generate(
        params.trials,
        (_) => (
          stimulus: pickStim(random.nextDouble),
          gapMs:
              params.itiMinMs +
              (random.nextDouble() * params.itiJitterMs).floor(),
        ),
      ),
    );

Map<String, Object?> snapshotGoNoGo(
  GoNoGoGame game,
  GoNoGoStage stage,
  int remainingMs, {
  required bool usedLesson,
}) => {
  'level': game.level,
  'rules': [
    game.params.trials,
    game.params.windowMs,
    game.params.itiMinMs,
    game.params.itiJitterMs,
  ],
  'stage': stage.name,
  'remainingMs': remainingMs,
  'elapsedMs': game.elapsedMs,
  'usedLesson': usedLesson,
  'schedule': [
    for (final draw in game.schedule!) [draw.stimulus.index, draw.gapMs],
  ],
  'closedTaps': List<int?>.of(game.closedTaps),
  'pendingTapMs': game.pendingTapMs,
};

({
  GoNoGoGame game,
  GoNoGoStage stage,
  int remainingMs,
  GoNoGoOutcome? flash,
  bool usedLesson,
})?
restoreGoNoGo(
  Map<String, Object?> raw,
  int level,
  int firstDelayMs,
  int Function() now,
) {
  final params = GoNoGoLevel.of(level);
  final schedule = raw['schedule'];
  final closed = raw['closedTaps'];
  final pending = raw['pendingTapMs'];
  final remaining = raw['remainingMs'];
  final elapsed = raw['elapsedMs'];
  final usedLesson = raw['usedLesson'];
  final stage = GoNoGoStage.values
      .where((s) => s.name == raw['stage'])
      .firstOrNull;
  final rules = raw['rules'];
  bool validTap(Object? n) =>
      n == null || n is int && n >= 0 && n <= params.windowMs;
  if (raw['level'] != level ||
      rules is! List ||
      rules.length != 4 ||
      rules[0] != params.trials ||
      rules[1] != params.windowMs ||
      rules[2] != params.itiMinMs ||
      rules[3] != params.itiJitterMs ||
      schedule is! List ||
      schedule.length != params.trials ||
      closed is! List ||
      closed.length > params.trials ||
      !closed.every(validTap) ||
      !validTap(pending) ||
      remaining is! int ||
      remaining < 0 ||
      elapsed is! int ||
      elapsed < 0 ||
      usedLesson is! bool ||
      stage == null ||
      (stage != GoNoGoStage.window && pending != null)) {
    return null;
  }
  final draws = <GoNoGoDraw>[];
  for (final item in schedule) {
    if (item is! List || item.length != 2) return null;
    final stim = item[0];
    final gap = item[1];
    if (stim is! int ||
        stim < 0 ||
        stim >= GoNoGoStim.values.length ||
        gap is! int ||
        gap < params.itiMinMs ||
        gap >= params.itiMinMs + params.itiJitterMs) {
      return null;
    }
    draws.add((stimulus: GoNoGoStim.values[stim], gapMs: gap));
  }
  final phaseValid = switch (stage) {
    GoNoGoStage.firstDelay => closed.isEmpty && remaining <= firstDelayMs,
    GoNoGoStage.window =>
      closed.length < draws.length && remaining <= params.windowMs,
    GoNoGoStage.gap =>
      closed.isNotEmpty && remaining <= draws[closed.length - 1].gapMs,
  };
  if (!phaseValid) return null;
  final game = GoNoGoGame(
    level: level,
    nowMs: now,
    schedule: List.unmodifiable(draws),
  )..begin(elapsedMs: elapsed);
  GoNoGoOutcome? flash;
  for (final tap in closed) {
    game.nextTrial();
    if (tap is int) game.respond(elapsedMs: tap);
    final outcome = game.closeTrial();
    flash = outcome == GoNoGoOutcome.correctRejection ? null : outcome;
  }
  if (stage == GoNoGoStage.window) {
    game.nextTrial(elapsedMs: params.windowMs - remaining);
    flash = pending is int ? game.respond(elapsedMs: pending) : null;
  }
  return (
    game: game,
    stage: stage,
    remainingMs: remaining,
    flash: flash,
    usedLesson: usedLesson,
  );
}
