/// Feedback defaults are shared by the hub, not reimplemented by its levels.
/// Listening keeps the voice channel clear; calm practices are visual-only.
enum RunnerFeedbackProfile { standard, listening, quiet }

enum RunnerHub {
  languages('languages-hub'),
  words('words-hub'),
  hearing('hearing-hub', RunnerFeedbackProfile.listening),
  sudoku('sudoku-hub'),
  spatial('spatial-hub'),
  sorting('sorting-hub'),
  search('search-hub'),
  counting('counting-hub'),
  memorySpan('span'),
  mnemonics('mnemonics-hub'),
  attention('attention-conflict'),
  chess('chess-hub'),
  relaxation('relaxation-hub', RunnerFeedbackProfile.quiet);

  const RunnerHub(this.id, [this.feedback = RunnerFeedbackProfile.standard]);
  final String id;
  final RunnerFeedbackProfile feedback;
}
