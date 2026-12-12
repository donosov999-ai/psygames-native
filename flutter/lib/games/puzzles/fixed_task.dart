/// Stable identity and parameters of an authored native Tatham board.
class FixedPuzzleTask {
  const FixedPuzzleTask({
    required this.id,
    required this.mode,
    required this.params,
    required this.seed,
    required this.level,
  });

  final String id;
  final String mode;
  final String params;
  final int seed;
  final int level;
}
