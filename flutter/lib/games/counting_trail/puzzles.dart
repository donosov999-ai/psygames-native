import '../puzzles/fixed_task.dart';

// The exact presets from the ordinary native modes, with stable task IDs.
const countingPuzzlePresets = {
  'Mines': ['9x9n10', '12x12n25', '16x16n40', '20x16n60', '24x20n99'],
  'Guess': ['c4p3g8Bm', 'c5p4g10Bm', 'c6p4g10Bm', 'c7p5g12Bm', 'c8p5g12Bm'],
};

String countingPuzzleRoute(String mode) =>
    '/games/puzzles?mode=${Uri.encodeComponent(mode)}';

String countingPuzzleRules(FixedPuzzleTask task) =>
    'counting-tatham-v1|${task.mode}|${task.params}|${task.seed}';

final countingPuzzleByRoute = {
  for (final (modeIndex, entry) in countingPuzzlePresets.entries.indexed)
    countingPuzzleRoute(entry.key): [
      for (final (index, params) in entry.value.indexed)
        FixedPuzzleTask(
          id: 'counting-tatham/${entry.key}/$params#${41001 + 100 * modeIndex + index}',
          mode: entry.key,
          params: params,
          seed: 41001 + 100 * modeIndex + index,
          level: index + 1,
        ),
    ],
};

final countingPuzzleById = {
  for (final tasks in countingPuzzleByRoute.values)
    for (final task in tasks) task.id: task,
};
