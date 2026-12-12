import 'dart:math';

import '../../shell/phased_trail_attempt.dart';
import 'model.dart';

List<TrailPrompt<SimonTrial>> simonSchedule(int level, int seed) {
  final next = Random(seed).nextDouble;
  final params = SimonLevel.of(level);
  return List.generate(params.trials, (_) => SimonGame.draw(params, next));
}

Map<String, Object?> encodeSimonTrial(SimonTrial trial) => {
  'color': trial.color.name,
  'position': trial.position.name,
  'kind': trial.kind.name,
};

({SimonGame game, PhasedTrailAttempt<SimonTrial> attempt})? restoreSimon(
  Map<String, Object?> data,
  int level,
  int Function() now,
) {
  final params = SimonLevel.of(level);
  final attempt = PhasedTrailAttempt.decode<SimonTrial>(
    data,
    level: level,
    trials: params.trials,
    windowMs: params.windowMs,
    validDelay: (delay) =>
        delay >= params.preMinMs &&
        delay < params.preMinMs + params.preJitterMs,
    validChoice: (choice) =>
        SimonSide.values.any((side) => side.name == choice),
    decodeTrial: (row) {
      final color = SimonColor.values.byName(row['color'] as String);
      final position = SimonSide.values.byName(row['position'] as String);
      final kind = SimonKind.values.byName(row['kind'] as String);
      if ((position == correctSide(color)) != (kind == SimonKind.congruent)) {
        throw ArgumentError('Mismatched Simon position and trial kind');
      }
      return SimonTrial(color: color, position: position, kind: kind);
    },
  );
  if (attempt == null) return null;
  final game = SimonGame(level: level, nowMs: now, schedule: attempt.schedule);
  for (final answer in attempt.answers) {
    game.nextTrial();
    game.showStimulus();
    final choice = answer.choice;
    if (choice == null) {
      game.timeout();
    } else {
      game.answer(SimonSide.values.byName(choice), elapsedMs: answer.elapsedMs);
    }
  }
  game.begin(elapsedMs: attempt.elapsedMs);
  return (game: game, attempt: attempt);
}
