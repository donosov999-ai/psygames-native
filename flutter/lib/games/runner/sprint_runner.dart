import '../math_sprint/model.dart';
import 'pilot_run.dart';
import 'road_theme.dart';

/// First native route for the source Sprint. Keep the real first-school-band
/// generator, one-minute length, pass threshold, streak and miss penalty.
/// Answer input alone is adapted from typing to passing a gate.
GateLesson makeSprintRunner({int seed = 1981}) {
  final rng = createRng('runner-sprint.$seed');
  final seen = <String>{};
  final cards = <RunnerQuestion>[];
  const stations = 16;
  const speed = 8.0;
  const first = 24.0;
  var attempts = 0;
  while (cards.length < stations) {
    final problem = generateSprintProblem(1, rng);
    if (!seen.add(problem.display) && attempts++ < 80) continue;
    final offset = 2 + (rng() * 4).floor();
    final alternative = problem.answer < offset
        ? problem.answer + offset + 2
        : problem.answer - offset;
    final choices = [problem.answer, problem.answer + offset, alternative];
    for (var i = choices.length - 1; i > 0; i--) {
      final j = (rng() * (i + 1)).floor();
      final held = choices[i];
      choices[i] = choices[j];
      choices[j] = held;
    }
    cards.add(
      RunnerQuestion(
        problem.display,
        choices.map((n) => '$n').toList(),
        choices.indexOf(problem.answer),
      ),
    );
  }
  return GateLesson(
    id: 2,
    goal: sprintCorrectToPass,
    questions: cards,
    speed: speed,
    firstGate: first,
    gap: (sprintSeconds * speed - first) / (stations - 1),
    streak: const RunnerStreakRules(
      award: pointsForStreak,
      penalty: sprintPenalty,
    ),
  );
}

const sprintRoadTheme = RunnerRoadTheme(
  track: 0x335c6a,
  trackAlternate: 0x31515e,
  gate: 0xcc893a,
  gateSign: 0x3d2b38,
  horizon: 0xf4c697,
  zenith: 0x6eb5c6,
  haze: 0xccd6cb,
  trail: 0x79e3d0,
);
