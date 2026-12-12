import 'dart:math';

import '../../shell/phased_trail_attempt.dart';
import 'model.dart';

List<TrailPrompt<EmoTrial>> emoSchedule(
  int level,
  int trials,
  int seed,
  Map<Valence, List<String>> words,
) {
  final params = EmoLevel.of(level);
  final next = Random(seed).nextDouble;
  return List.generate(trials, (_) => EmoStroopGame.draw(params, words, next));
}

Map<String, Object?> encodeEmoTrial(EmoTrial trial) => {
  'word': trial.word,
  'valence': trial.valence.name,
  'color': trial.color,
};

({EmoStroopGame game, PhasedTrailAttempt<EmoTrial> attempt})? restoreEmo(
  Map<String, Object?> data,
  int level,
  Map<Valence, List<String>> words,
  int Function() now,
) {
  final params = EmoLevel.of(level);
  final attempt = PhasedTrailAttempt.decode<EmoTrial>(
    data,
    level: level,
    trials: params.trials,
    windowMs: params.answerWindowMs,
    validDelay: (delay) =>
        delay >= params.isiBaseMs &&
        delay < params.isiBaseMs + params.isiJitterMs,
    validChoice: emoColors.contains,
    decodeTrial: (row) {
      final word = row['word'] as String;
      final color = row['color'] as String;
      if (word.isEmpty || !emoColors.contains(color)) {
        throw ArgumentError('Invalid Emotional Stroop stimulus');
      }
      return EmoTrial(
        word: word,
        valence: Valence.values.byName(row['valence'] as String),
        color: color,
      );
    },
  );
  if (attempt == null) return null;
  final game = EmoStroopGame(
    level: level,
    words: words,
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
      game.answer(choice, elapsedMs: answer.elapsedMs);
    }
  }
  game.begin(elapsedMs: attempt.elapsedMs);
  return (game: game, attempt: attempt);
}
