import 'dart:math';

import '../../shell/phased_trail_attempt.dart';
import 'model.dart';

List<TrailPrompt<ChoicePrompt>> choiceRtSchedule(int level, int seed) {
  final params = ChoiceRtLevel.of(level);
  final next = Random(seed).nextDouble;
  return List.generate(
    params.trials,
    (i) => ChoiceRtGame.draw(params, params.trials, i, next),
  );
}

Map<String, Object?> encodeChoiceRtPrompt(ChoicePrompt trial) => {
  'dirs': trial.dirs.map((direction) => direction.name).toList(),
  'stimulus': trial.stimulus?.name,
};

({ChoiceRtGame game, PhasedTrailAttempt<ChoicePrompt> attempt})?
restoreChoiceRt(Map<String, Object?> data, int level, int Function() now) {
  final params = ChoiceRtLevel.of(level);
  final attempt = PhasedTrailAttempt.decode<ChoicePrompt>(
    data,
    level: level,
    trials: params.trials,
    windowMs: params.windowMs,
    validDelay: (delay) => delay >= 600 && delay < 1800,
    validChoice: (choice) =>
        ChoiceDirection.values.any((d) => d.name == choice),
    decodeTrial: (row) {
      final dirs = (row['dirs'] as List)
          .map((d) => ChoiceDirection.values.byName(d as String))
          .toList();
      final raw = row['stimulus'] as String?;
      final stimulus = raw == null ? null : ChoiceDirection.values.byName(raw);
      if (dirs.length < 2 ||
          dirs.length > 4 ||
          dirs.toSet().length != dirs.length ||
          (stimulus != null && !dirs.contains(stimulus))) {
        throw ArgumentError('Invalid Choice RT stimulus');
      }
      return (dirs: dirs, stimulus: stimulus);
    },
  );
  if (attempt == null) return null;
  final game = ChoiceRtGame(
    level: level,
    nowMs: now,
    schedule: attempt.schedule,
  );
  for (final answer in attempt.answers) {
    game.nextTrial();
    game.showStimulus();
    final choice = answer.choice;
    if (choice == null) {
      game.timeout();
    } else {
      final direction = ChoiceDirection.values.byName(choice);
      if (!game.activeDirs.contains(direction)) return null;
      game.answer(direction, elapsedMs: answer.elapsedMs);
    }
  }
  game.begin(elapsedMs: attempt.elapsedMs);
  return (game: game, attempt: attempt);
}
