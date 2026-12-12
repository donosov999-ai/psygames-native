import 'trail_checkpoint.dart';

/// A trial with an inter-trial boundary, a fixation and a response window.
enum TrailTrialPhase { between, fixation, stimulus }

typedef TrailPrompt<T> = ({T trial, int delayMs});

/// Stores the actual authored stimuli, not a seed whose RNG might change
/// between releases. Guest engines supply the trial codec and apply the answers.
class PhasedTrailAttempt<T> {
  const PhasedTrailAttempt({
    required this.schedule,
    required this.answers,
    required this.phase,
    required this.phaseMs,
    required this.elapsedMs,
    required this.usedLesson,
  });

  final List<TrailPrompt<T>> schedule;
  final List<TimedTrailAnswer> answers;
  final TrailTrialPhase phase;
  final int phaseMs;
  final int elapsedMs;
  final bool usedLesson;

  Map<String, Object?> encode(
    int level,
    Map<String, Object?> Function(T) encodeTrial,
  ) => {
    'level': level,
    'elapsedMs': elapsedMs,
    'phase': phase.name,
    'phaseMs': phaseMs,
    'usedLesson': usedLesson,
    'schedule': [
      for (final prompt in schedule)
        {...encodeTrial(prompt.trial), 'delayMs': prompt.delayMs},
    ],
    'answers': [
      for (final answer in answers)
        {'choice': answer.choice, 'elapsedMs': answer.elapsedMs},
    ],
  };

  static PhasedTrailAttempt<T>? decode<T>(
    Map<String, Object?> data, {
    required int level,
    required int trials,
    required int windowMs,
    required bool Function(int) validDelay,
    required bool Function(String) validChoice,
    required T Function(Map<String, Object?>) decodeTrial,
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
      final phase = TrailTrialPhase.values.byName(data['phase'] as String);
      final schedule = <TrailPrompt<T>>[];
      for (final value in rawSchedule) {
        final row = (value as Map).cast<String, Object?>();
        final delay = row['delayMs'] as int;
        if (!validDelay(delay)) return null;
        schedule.add((trial: decodeTrial(row), delayMs: delay));
      }
      final limit = switch (phase) {
        TrailTrialPhase.between => 0,
        TrailTrialPhase.fixation => schedule[rawAnswers.length].delayMs,
        TrailTrialPhase.stimulus => windowMs,
      };
      if (phaseMs > limit) return null;
      final answers = <TimedTrailAnswer>[];
      for (final value in rawAnswers) {
        final row = value as Map;
        final choice = row['choice'] as String?;
        final rt = row['elapsedMs'] as int;
        if (rt < 0 ||
            rt > windowMs ||
            (choice != null && !validChoice(choice))) {
          return null;
        }
        answers.add((choice: choice, elapsedMs: rt));
      }
      return PhasedTrailAttempt<T>(
        schedule: schedule,
        answers: answers,
        phase: phase,
        phaseMs: phaseMs,
        elapsedMs: elapsed,
        usedLesson: usedLesson,
      );
    } on TypeError {
      return null;
    } on ArgumentError {
      return null;
    }
  }
}
