import 'dart:math';

import '../../shell/delayed_trial_flow.dart';
import 'model.dart';

List<int> bartSchedule(BartLevel params, Random random) => List.unmodifiable(
  List.generate(params.balloons, (_) {
    final cap = burstCapForBalloon(
      params.maxBurst,
      params.burstSpread,
      random.nextDouble,
    );
    return 1 + (random.nextDouble() * cap).floor();
  }),
);

Map<String, Object?> snapshotBart(
  BartGame game,
  DelayedTrialStage stage,
  int remainingMs, {
  required bool usedLesson,
}) => {
  'level': game.level,
  ...game.params.condition,
  'phase': stage.name,
  'remainingMs': remainingMs,
  'usedLesson': usedLesson,
  'schedule': game.burstSchedule!,
  'activePumps': game.closed ? 0 : game.pumps,
  'history': [
    for (final item in game.history)
      {'pumps': item.pumps, 'popped': item.popped},
  ],
};

({BartGame game, DelayedTrialStage stage, int remaining, bool usedLesson})?
restoreBart(Map<String, Object?> raw, int level, int cashMs, int popMs) {
  final params = BartLevel.of(level);
  final schedule = raw['schedule'];
  final history = raw['history'];
  final activePumps = raw['activePumps'];
  final remaining = raw['remainingMs'];
  final usedLesson = raw['usedLesson'];
  final shown = raw['phase'] == DelayedTrialStage.shown.name;
  if (raw['level'] != level ||
      params.condition.entries.any((e) => raw[e.key] != e.value) ||
      schedule is! List ||
      schedule.length != params.balloons ||
      history is! List ||
      history.length > params.balloons ||
      activePumps is! int ||
      activePumps < 0 ||
      remaining is! int ||
      remaining < 0 ||
      usedLesson is! bool ||
      (shown && (history.isEmpty || activePumps != 0)) ||
      (!shown &&
          (raw['phase'] != DelayedTrialStage.ready.name ||
              remaining != 0 ||
              history.length == params.balloons))) {
    return null;
  }
  final maximum = (params.maxBurst * (1 + params.burstSpread)).round();
  if (schedule.any((point) => point is! int || point < 1 || point > maximum)) {
    return null;
  }
  final game = BartGame(
    level: level,
    burstSchedule: List<int>.unmodifiable(schedule.cast<int>()),
  )..begin();
  for (var i = 0; i < history.length; i++) {
    final item = history[i];
    if (item is! Map || item['pumps'] is! int || item['popped'] is! bool) {
      return null;
    }
    final pumps = item['pumps'] as int;
    final popped = item['popped'] as bool;
    if (pumps < 1 || (popped ? pumps != game.burstAt : pumps >= game.burstAt)) {
      return null;
    }
    for (var p = 0; p < pumps; p++) {
      game.pump();
    }
    if (!popped && !game.cashOut()) return null;
    if (!shown || i < history.length - 1) game.newBalloon();
  }
  if (shown) {
    if (remaining > (game.popped ? popMs : cashMs)) return null;
  } else {
    if (activePumps >= game.burstAt) return null;
    for (var p = 0; p < activePumps; p++) {
      game.pump();
    }
  }
  return (
    game: game,
    stage: shown ? DelayedTrialStage.shown : DelayedTrialStage.ready,
    remaining: remaining,
    usedLesson: usedLesson,
  );
}
