import 'dart:math';

import '../../shell/phased_trail_attempt.dart';
import 'model.dart';

List<TrailPrompt<SwitchTrial>> switchingSchedule(
  int level,
  int trials,
  StimMode mode,
  int seed,
) {
  final next = Random(seed).nextDouble;
  int? last;
  return List.generate(trials, (_) {
    final trial = makeTrial(mode, level, last, next);
    last = trial.taskIdx;
    return (trial: trial, delayMs: switchingPreDelayMs);
  });
}

Map<String, Object?> encodeSwitchTrial(SwitchTrial trial, StimMode mode) => {
  'mode': mode.name,
  'task': trial.taskIdx,
  'num': trial.num,
  'letter': trial.letter,
  'full': trial.full,
  'correctLeft': trial.correctLeft,
  'isSwitch': trial.isSwitch,
  'decoys': trial.decoys.toList(),
};

({SwitchingGame game, PhasedTrailAttempt<SwitchTrial> attempt})?
restoreSwitching(
  Map<String, Object?> data,
  int level,
  StimMode mode,
  int Function() now,
) {
  final params = SwitchLevel.of(level);
  int? last;
  final attempt = PhasedTrailAttempt.decode<SwitchTrial>(
    data,
    level: level,
    trials: params.trials,
    windowMs: params.windowMs,
    validDelay: (delay) => delay == switchingPreDelayMs,
    validChoice: (choice) => choice == 'left' || choice == 'right',
    decodeTrial: (row) {
      final task = row['task'] as int;
      final num = row['num'] as int;
      final letter = row['letter'] as String;
      final full = row['full'] as String;
      final isSwitch = row['isSwitch'] as bool;
      final correct = row['correctLeft'] as bool;
      final decoys = (row['decoys'] as List).cast<String>().toList();
      if (row['mode'] != mode.name ||
          task < 0 ||
          task > 1 ||
          full.isEmpty ||
          decoys.length != params.decoys ||
          isSwitch != (last != null && last != task) ||
          correct != judgeLeft(mode, task, num, letter)) {
        throw ArgumentError('Invalid Switching stimulus sequence');
      }
      last = task;
      return SwitchTrial(
        taskIdx: task,
        num: num,
        letter: letter,
        full: full,
        correctLeft: correct,
        isSwitch: isSwitch,
        decoys: decoys,
      );
    },
  );
  if (attempt == null) return null;
  final game = SwitchingGame(
    level: level,
    mode: mode,
    nowMs: now,
    schedule: attempt.schedule,
  );
  for (final answer in attempt.answers) {
    game.nextTrial();
    game.showStimulus();
    if (answer.choice == null) {
      game.timeout();
    } else {
      game.answer(answer.choice == 'left', elapsedMs: answer.elapsedMs);
    }
  }
  game.begin(elapsedMs: attempt.elapsedMs);
  return (game: game, attempt: attempt);
}
