import 'dart:math';

import '../../shell/trail_checkpoint.dart';
import 'model.dart';

enum FlankerTrailPhase { between, fixation, stimulus }

typedef FlankerAttempt = ({
  FlankerGame game,
  List<TimedTrailAnswer> answers,
  FlankerTrailPhase phase,
  int phaseMs,
  bool usedLesson,
});

List<FlankerPrompt> flankerSchedule(int level, int trials, int seed) {
  final next = Random(seed).nextDouble;
  final params = FlankerLevel.of(level);
  return List.generate(trials, (_) => FlankerGame.draw(params, next));
}

Map<String, Object?> snapshotFlanker(
  FlankerGame game,
  List<TimedTrailAnswer> answers, {
  required FlankerTrailPhase phase,
  required int phaseMs,
  required bool usedLesson,
}) => {
  'level': game.level,
  'elapsedMs': game.elapsedMs,
  'phase': phase.name,
  'phaseMs': phaseMs,
  'usedLesson': usedLesson,
  'schedule': [
    for (final prompt in game.schedule!)
      {
        'center': prompt.trial.center.name,
        'kind': prompt.trial.kind.name,
        'flankers': prompt.trial.flankers?.map((d) => d.name).toList(),
        'delayMs': prompt.delayMs,
      },
  ],
  'answers': [
    for (final answer in answers)
      {'choice': answer.choice, 'elapsedMs': answer.elapsedMs},
  ],
};

FlankerAttempt? restoreFlanker(
  Map<String, Object?> data, {
  required int level,
  required int trials,
  required int Function() now,
}) {
  final rawSchedule = data['schedule'];
  final rawAnswers = data['answers'];
  final elapsed = data['elapsedMs'];
  final phaseMs = data['phaseMs'];
  final usedLesson = data['usedLesson'];
  if (data['level'] != level ||
      rawSchedule is! List ||
      rawSchedule.length != trials ||
      rawAnswers is! List ||
      rawAnswers.length >= trials ||
      elapsed is! int ||
      elapsed < 0 ||
      phaseMs is! int ||
      phaseMs < 0 ||
      phaseMs > elapsed ||
      usedLesson is! bool) {
    return null;
  }
  try {
    final phase = FlankerTrailPhase.values.byName(data['phase'] as String);
    final schedule = <FlankerPrompt>[];
    for (final value in rawSchedule) {
      final row = value as Map;
      final rawFlanks = row['flankers'] as List?;
      final delay = row['delayMs'] as int;
      final kind = FlankerKind.values.byName(row['kind'] as String);
      if (delay < 500 ||
          delay >= 1100 ||
          (kind == FlankerKind.neutral
              ? rawFlanks != null
              : rawFlanks?.length != 4)) {
        return null;
      }
      schedule.add((
        trial: FlankerTrial(
          center: FlankerDirection.values.byName(row['center'] as String),
          kind: kind,
          flankers: rawFlanks
              ?.map((d) => FlankerDirection.values.byName(d as String))
              .toList(),
        ),
        delayMs: delay,
      ));
    }
    final game = FlankerGame(
      level: level,
      nowMs: now,
      trialsOverride: trials,
      schedule: schedule,
    );
    final phaseLimit = switch (phase) {
      FlankerTrailPhase.between => 0,
      FlankerTrailPhase.fixation => schedule[rawAnswers.length].delayMs,
      FlankerTrailPhase.stimulus => game.params.windowMs,
    };
    if (phaseMs > phaseLimit) return null;
    final answers = <TimedTrailAnswer>[];
    for (final value in rawAnswers) {
      final row = value as Map;
      final choice = row['choice'] as String?;
      final rt = row['elapsedMs'] as int;
      if (rt < 0 || rt > game.params.windowMs) return null;
      game.nextTrial();
      game.showStimulus();
      if (choice == null) {
        game.timeout();
      } else {
        game.answer(FlankerDirection.values.byName(choice), elapsedMs: rt);
      }
      answers.add((choice: choice, elapsedMs: rt));
    }
    game.begin(elapsedMs: elapsed);
    return (
      game: game,
      answers: answers,
      phase: phase,
      phaseMs: phaseMs,
      usedLesson: usedLesson,
    );
  } on TypeError {
    return null;
  } on ArgumentError {
    return null;
  }
}
