import '../puzzles/fixed_task.dart';

/// The smaller Map openings use the native engine's own parameter grammar;
/// later Map boards and Dominosa use its stock presets. Each fixed deal is
/// checked against the pinned engine, not inferred from a displayed level.
const searchTathamPresets = {
  'Map': [
    '6x6n5de',
    '8x6n9de',
    '12x10n14de',
    '20x15n30de',
    '20x15n30dn',
    '20x15n30dh',
    '30x25n75dn',
    '30x25n75dh',
  ],
  'Dominosa': [
    '3dt',
    '4dt',
    '4db',
    '5dt',
    '5db',
    '6dt',
    '6db',
    '7db',
    '8db',
    '9db',
    '6dh',
    '6de',
  ],
};

FixedPuzzleTask _task(String mode, int at, String params) {
  final seed = (mode == 'Map' ? 31001 : 31101) + at;
  return FixedPuzzleTask(
    id: 'search-tatham/$mode/$params#$seed',
    mode: mode,
    params: params,
    seed: seed,
    level: at + 1,
  );
}

String searchTathamRoute(String mode) => '/games/puzzles?mode=$mode';
String searchTathamRules(FixedPuzzleTask task) =>
    'tatham-search-v1|${task.mode}|${task.params}|${task.seed}';

final searchTathamByRoute = Map<String, List<FixedPuzzleTask>>.unmodifiable({
  for (final entry in searchTathamPresets.entries)
    searchTathamRoute(entry.key): List<FixedPuzzleTask>.unmodifiable([
      for (final (at, params) in entry.value.indexed)
        _task(entry.key, at, params),
    ]),
});

final searchTathamById = {
  for (final tables in searchTathamByRoute.values)
    for (final table in tables) table.id: table,
};
