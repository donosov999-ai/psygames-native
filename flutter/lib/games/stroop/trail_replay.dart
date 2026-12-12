import '../../shell/trail_checkpoint.dart';
import 'model.dart';

/// Store the actual stimulus schedule, not just its seed: a future Dart RNG
/// or generator change must not change the board under a restored attempt.
class StroopTrailReplay {
  const StroopTrailReplay(
    this.game,
    this.answers,
    this.activeMs,
    this.usedLesson,
  );

  final StroopGame game;
  final List<TimedTrailAnswer> answers;
  final int? activeMs;
  final bool usedLesson;

  static Map<String, Object?> snapshot(
    StroopGame game,
    List<TimedTrailAnswer> answers, {
    required bool usedLesson,
  }) => {
    'mode': game.mode,
    'level': game.level,
    'windowMs': game.params.windowMs,
    'schedule': [
      for (final entry in game.schedule!)
        {
          'word': entry.stimulus.word.name,
          'ink': entry.stimulus.ink.name,
          'rule': entry.rule,
          'decoys': entry.stimulus.decoys,
        },
    ],
    'answers': [
      for (final answer in answers)
        {'choice': answer.choice, 'elapsedMs': answer.elapsedMs},
    ],
    if (game.awaitingResponse) 'activeMs': game.stimulusElapsedMs,
    'lesson': usedLesson,
  };

  static StroopTrailReplay? restore(
    Map<String, Object?> saved, {
    required int level,
    required String mode,
    required int Function() now,
  }) {
    final params = StroopLevel.of(level);
    if (saved['mode'] != mode ||
        saved['level'] != level ||
        saved['windowMs'] != params.windowMs) {
      return null;
    }
    try {
      final colors = {
        for (final color in stroopColorsDefault) color.name: color,
      };
      final schedule = <StroopTimedTrial>[];
      for (final raw in saved['schedule'] as List) {
        final row = raw as Map;
        final word = colors[row['word']];
        final ink = colors[row['ink']];
        final rule = row['rule'];
        final decoys = (row['decoys'] as List).cast<String>().toList();
        if (word == null ||
            ink == null ||
            (rule != 'ink' && rule != 'word') ||
            decoys.length != params.decoys) {
          return null;
        }
        schedule.add((
          stimulus: StroopTrial(
            word: word,
            ink: ink,
            congruent: word == ink,
            decoys: decoys,
          ),
          rule: rule as String,
        ));
      }
      if (schedule.length != params.trials) return null;
      final answers = <TimedTrailAnswer>[];
      final game = StroopGame(
        level: level,
        mode: mode,
        nowMs: now,
        schedule: schedule,
      );
      for (final raw in saved['answers'] as List) {
        final row = raw as Map;
        final key = row['choice'] as String?;
        final elapsed = row['elapsedMs'] as int;
        final choice = colors[key];
        if (elapsed < 0 ||
            elapsed > params.windowMs ||
            (key != null && choice == null) ||
            !game.nextTrial()) {
          return null;
        }
        answers.add((choice: key, elapsedMs: elapsed));
        if (choice == null) {
          game.timeout();
        } else {
          game.answer(choice, elapsedMs: elapsed);
        }
      }
      if (game.finished) return null;
      final active = saved['activeMs'] as int?;
      if (active != null && (active < 0 || active > params.windowMs)) {
        return null;
      }
      return StroopTrailReplay(game, answers, active, saved['lesson'] == true);
    } on TypeError {
      return null;
    }
  }
}
