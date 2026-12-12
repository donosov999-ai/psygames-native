import 'dart:math';

import 'model.dart';

enum CptStage { gap, visible, response }

// The original game may complete a final trial that started just before time-up.
// The minimum possible gap bounds the whole deck without changing that rule.
int _maxDraws(CptLevel params, int durationSec) =>
    durationSec * 1000 ~/ (params.isiMs + (params.isiMs * .85).round()) + 2;

List<CptDraw> cptSchedule(int level, int durationSec, Random random) {
  final params = CptLevel.of(level);
  var previous = '';
  return List.unmodifiable(
    List.generate(_maxDraws(params, durationSec), (_) {
      final isi = (params.isiMs * (.85 + random.nextDouble() * .30)).round();
      final stimulus = makeTrial(level, previous, random.nextDouble);
      previous = stimulus.letter;
      return (stimulus: stimulus, isiMs: isi);
    }),
  );
}

Map<String, Object?> snapshotCpt(
  CptGame game,
  CptStage stage,
  int remainingMs, {
  required bool usedLesson,
  required bool? flashRight,
  required int flashMs,
}) => {
  'level': game.level,
  ...game.params.condition,
  'durationSec': game.durationSec,
  'stage': stage.name,
  'remainingMs': remainingMs,
  'elapsedMs': game.elapsedMs,
  'usedLesson': usedLesson,
  'flashRight': flashRight,
  'flashMs': flashMs,
  'schedule': [
    for (final draw in game.schedule!)
      [
        draw.stimulus.letter,
        draw.stimulus.color.index,
        draw.stimulus.isTarget,
        draw.isiMs,
      ],
  ],
  'closedTaps': [for (final trial in game.trials) trial.rt],
  'pendingTapMs': game.current?.rt,
};

({
  CptGame game,
  CptStage stage,
  int remainingMs,
  bool usedLesson,
  bool? flashRight,
  int flashMs,
})?
restoreCpt(
  Map<String, Object?> raw,
  int level,
  int durationSec,
  int maxFlashMs,
  int Function() now,
) {
  final params = CptLevel.of(level);
  final schedule = raw['schedule'];
  final closed = raw['closedTaps'];
  final pending = raw['pendingTapMs'];
  final remaining = raw['remainingMs'];
  final elapsed = raw['elapsedMs'];
  final usedLesson = raw['usedLesson'];
  final flash = raw['flashRight'];
  final flashMs = raw['flashMs'];
  final stage = CptStage.values
      .where((s) => s.name == raw['stage'])
      .firstOrNull;
  bool validTap(Object? n) =>
      n == null || n is int && n >= 0 && n <= params.isiMs;
  if (raw['level'] != level ||
      raw['durationSec'] != durationSec ||
      params.condition.entries.any((e) => raw[e.key] != e.value) ||
      schedule is! List ||
      schedule.length != _maxDraws(params, durationSec) ||
      closed is! List ||
      closed.length >= schedule.length ||
      !closed.every(validTap) ||
      !validTap(pending) ||
      remaining is! int ||
      remaining < 0 ||
      elapsed is! int ||
      elapsed < 0 ||
      usedLesson is! bool ||
      (flash != null && flash is! bool) ||
      flashMs is! int ||
      flashMs < 0 ||
      flashMs > maxFlashMs ||
      (flash == null && flashMs != 0) ||
      stage == null ||
      (stage == CptStage.gap && pending != null)) {
    return null;
  }
  final draws = <CptDraw>[];
  var previous = '';
  final asciiLetter = RegExp(r'^[A-Z]$');
  for (final draw in schedule) {
    if (draw is! List || draw.length != 4) return null;
    final letter = draw[0];
    final colorIndex = draw[1];
    final target = draw[2];
    final isi = draw[3];
    if (letter is! String ||
        !asciiLetter.hasMatch(letter) ||
        colorIndex is! int ||
        colorIndex < 0 ||
        colorIndex >= StimColor.values.length ||
        target is! bool ||
        isi is! int ||
        isi < (params.isiMs * .85).round() ||
        isi > (params.isiMs * 1.15).round()) {
      return null;
    }
    final color = StimColor.values[colorIndex];
    final expectedTarget =
        letter == params.target &&
        (params.mode == CptMode.x || previous == 'A') &&
        (!params.colorRule || color == StimColor.red);
    if ((!params.colorRule && color != StimColor.ink) ||
        target != expectedTarget) {
      return null;
    }
    draws.add((
      stimulus: CptStim(letter: letter, color: color, isTarget: target),
      isiMs: isi,
    ));
    previous = letter;
  }
  final game = CptGame(
    level: level,
    durationOverrideSec: durationSec,
    nowMs: now,
    schedule: List.unmodifiable(draws),
  )..begin(elapsedMs: elapsed);
  for (final tap in closed) {
    game.showNext();
    if (tap is int) game.tap(elapsedMs: tap);
    game.closeTrial();
  }
  final limit = switch (stage) {
    CptStage.gap => game.nextIsiMs(),
    CptStage.visible => cptStimDurationMs,
    CptStage.response => game.trialWindowMs - cptStimDurationMs,
  };
  if (remaining > limit) return null;
  if (stage != CptStage.gap) {
    game.showNext(
      elapsedMs:
          (stage == CptStage.visible ? cptStimDurationMs : game.trialWindowMs) -
          remaining,
    );
    if (pending is int) game.tap(elapsedMs: pending);
  }
  return (
    game: game,
    stage: stage,
    remainingMs: remaining,
    usedLesson: usedLesson,
    flashRight: flash as bool?,
    flashMs: flashMs,
  );
}
