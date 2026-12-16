import 'dart:convert';

import '../../shell/trail/generator.dart';
import '../puzzles/fixed_task.dart';

/// Native sibling games from the chess hub. A new board appends without
/// changing the existing seed, mode, or level of an authored task.
const chessPuzzlePresets = {
  'Signpost': ['4x4c', '4x4', '5x5c', '5x5', '6x6c', '7x7c'],
  'Pegs': [
    '5x5random',
    '5x7cross',
    '7x7cross',
    '5x9cross',
    '7x7octagon',
    '7x9cross',
    '7x7random',
    '9x9cross',
    '9x9random',
  ],
  'Inertia': ['10x8', '15x12', '20x16'],
};

String chessPuzzleRoute(String mode) =>
    '/games/puzzles?mode=${Uri.encodeComponent(mode)}';

final chessPuzzleSources = {
  for (final (i, entry) in chessPuzzlePresets.entries.indexed)
    chessPuzzleRoute(entry.key): [
      for (final (index, params) in entry.value.indexed)
        FixedPuzzleTask(
          id: 'chess-tatham/v1/${entry.key}/$params#${index == 0 ? 20261011 : 51001 + i * 100 + index}',
          mode: entry.key,
          params: params,
          seed: index == 0 ? 20261011 : 51001 + i * 100 + index,
          level: index + 1,
        ),
    ],
};

const chessPuzzleTrailAsset = 'assets/levels/chess-puzzle-trail.json';

Map<String, Object> _row(FixedPuzzleTask task) => {
  'id': task.id,
  'mode': task.mode,
  'params': task.params,
  'seed': task.seed,
  'level': task.level,
};

FixedPuzzleTask _task(Map<String, Object?> row) => FixedPuzzleTask(
  id: row['id'] as String,
  mode: row['mode'] as String,
  params: row['params'] as String,
  seed: row['seed'] as int,
  level: row['level'] as int,
);

String generateChessPuzzleTrail({
  List<Map<String, Object?>> published = const [],
}) {
  final boardOrder =
      TrailGenerator<FixedPuzzleTask>(
        idOf: (task) => task.id,
        identityOf: _row,
        blockSize: 1,
        allocation: TrailAllocation.roundRobin,
      ).generate(
        chessPuzzleSources.values.toList(),
        published: published.map(_task).toList(),
      );
  return '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'steps': boardOrder.map(_row).toList()})}\n';
}

List<FixedPuzzleTask> readChessPuzzleTrail(String raw) {
  final data = jsonDecode(raw);
  if (data is! Map || data['version'] != 1 || data['steps'] is! List) {
    throw const FormatException('Unknown chess puzzle trail version');
  }
  final rows = (data['steps'] as List).cast<Map<String, Object?>>();
  if (generateChessPuzzleTrail(published: rows) != raw) {
    throw const FormatException('Chess puzzle trail manifest is stale');
  }
  return List.unmodifiable(rows.map(_task));
}
